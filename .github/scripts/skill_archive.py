#!/usr/bin/env python3
"""Claude 스킬 아카이브 — `.claude/skills/<name>/` 변경을 Discord 포럼 글(스레드)로 기록한다.

스킬 1개 = Discord 포럼 글 1개(정본 기록·논의 스레드). 읽기용 문서는 위키(wiki_sync.py)가 따로 만든다.
스킬 ↔ 스레드 연결은 위키 저장소의 `skill-archive-threads.json`(THREADS_FILE)이 기억한다 → 수정·삭제·재추가 시
같은 스레드에 이어 붙인다(#347 — 전엔 `skill-archive` 라벨 GitHub 이슈 본문 마커가 이 역할을 했다).
웹훅은 포럼 글 목록을 조회할 수 없어서, 이 파일이 없으면 수정마다 글이 새로 생긴다.

실행 모드 (.github/workflows/skill-archive.yml이 env로 넘긴다):
  - push        : BEFORE..AFTER diff에서 신규/수정/삭제 스킬을 골라 처리
  - dispatch    : INPUT_SKILLS(`all` 또는 쉼표 목록)를 백필 — 이미 스레드가 있는 스킬은 건너뜀
  - --dry-run   : 웹훅 호출·연결 파일 저장 없이 만들어질 payload만 출력(로컬 검증용, THREADS_FILE은 선택)

외부 의존성 없음 원칙에 따라 표준 라이브러리만 쓴다(PyYAML 등 ❌ — frontmatter는 한 줄 key: value 형식 전제).
"""

import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request

SKILLS_DIR = ".claude/skills"
ZERO_SHA = "0" * 40
TRUNC_NOTE = "…(전체는 SKILL.md 참조)"

DRY_RUN = "--dry-run" in sys.argv
WEBHOOK = os.environ.get("DISCORD_SKILL_WEBHOOK_URL", "").strip()
THREADS_FILE = os.environ.get("THREADS_FILE", "").strip()
SERVER = os.environ.get("GITHUB_SERVER_URL", "https://github.com")

# 분류 목록(순서·이모지·Discord 포럼 태그 ID — wiki_sync.py와 공유). 없거나 깨져도 아카이브는 계속한다 — 태그만 빠진다.
CONFIG_PATH = ".github/skill-archive.json"
try:
    with open(CONFIG_PATH, encoding="utf-8") as f:
        CONFIG = json.load(f)
except (OSError, json.JSONDecodeError) as e:
    print(f"::warning::{CONFIG_PATH}를 읽지 못해 Discord 태그 없이 진행: {e}", flush=True)
    CONFIG = {}


def log(msg):
    print(msg, flush=True)


def run(cmd, check=True):
    res = subprocess.run(cmd, capture_output=True, text=True)
    if check and res.returncode != 0:
        raise RuntimeError(f"{' '.join(cmd)} 실패:\n{res.stderr.strip()}")
    return res.stdout


def truncate(text, limit):
    text = text.strip()
    if len(text) <= limit:
        return text
    return text[: limit - len(TRUNC_NOTE)].rstrip() + TRUNC_NOTE


def resolve_repo():
    repo = os.environ.get("GITHUB_REPOSITORY")
    if repo:
        return repo
    return run(["gh", "repo", "view", "--json", "nameWithOwner", "-q", ".nameWithOwner"]).strip()


# ── 스킬 메타 ────────────────────────────────────────────────────────────────


def read_frontmatter(name, rev):
    """rev 시점의 SKILL.md frontmatter를 {name, description, short, category} 으로. 없으면 None."""
    res = subprocess.run(
        ["git", "show", f"{rev}:{SKILLS_DIR}/{name}/SKILL.md"], capture_output=True, text=True
    )
    if res.returncode != 0:
        return None
    lines = res.stdout.splitlines()
    if not lines or lines[0].strip() != "---":
        return {"name": name, "description": "", "short": "", "category": ""}
    meta = {}
    for line in lines[1:]:
        if line.strip() == "---":
            break
        m = re.match(r"^\s*([\w-]+):\s*(.*)$", line)
        if m:
            meta[m.group(1)] = m.group(2).strip().strip("\"'")
    return {
        "name": meta.get("name") or name,
        "description": meta.get("description", ""),
        "short": meta.get("short-description", ""),
        "category": meta.get("category", ""),
    }


def collect_changes(before, after):
    """BEFORE..AFTER diff → {skill: 'added'|'modified'|'deleted'}. 루트 파일(commit-types.md 등)은 제외."""
    if not before or before == ZERO_SHA:
        before = f"{after}^"
    out = run(["git", "diff", "--no-renames", "--name-status", before, after, "--", SKILLS_DIR])
    changes = {}
    for line in out.splitlines():
        status, path = line.split("\t", 1)
        parts = path.split("/")
        if len(parts) < 4:  # .claude/skills/<file> — 스킬 디렉터리가 아님
            continue
        skill, rest = parts[2], "/".join(parts[3:])
        if rest == "SKILL.md" and status == "A":
            changes[skill] = "added"
        elif rest == "SKILL.md" and status == "D":
            changes[skill] = "deleted"
        else:
            changes.setdefault(skill, "modified")
    # 보조 파일만 바뀌었는데 SKILL.md가 이미 사라진 경우 등은 삭제로 본다
    for skill, action in list(changes.items()):
        if action == "modified" and read_frontmatter(skill, after) is None:
            changes[skill] = "deleted"
    return changes


# ── PR 정보 ──────────────────────────────────────────────────────────────────


def extract_summary(body):
    """PR 템플릿의 `## 💭 Summary` 절 본문만 뽑는다(HTML 주석·<br> 제거)."""
    if not body:
        return ""
    body = body.replace("\r\n", "\n")  # GitHub 웹에서 쓴 PR 본문은 CRLF
    m = re.search(r"^##\s*💭\s*Summary\s*$(.*?)(?=^##\s|\Z)", body, re.S | re.M)
    if not m:
        return ""
    text = re.sub(r"<!--.*?-->", "", m.group(1), flags=re.S)
    text = re.sub(r"<br\s*/?>", "", text)
    return re.sub(r"\n{3,}", "\n\n", text).strip()


def find_pr(repo, sha, attempts=3):
    """sha를 포함한 PR(머지 커밋이면 그 PR). 못 찾으면 None.

    머지 직후엔 커밋↔PR 연관 색인이 늦어 `[]`가 올 수 있어 짧게 재시도한다 — 여기서 놓치면 신규 스킬의
    '추가 이유'가 영구히 비고, 이후 재시도는 도입 커밋 제목(intro_info)으로 가서 PR Summary를 못 되살린다.
    """
    prs = []
    for i in range(attempts):
        try:
            prs = json.loads(run(["gh", "api", f"repos/{repo}/commits/{sha}/pulls"]))
        except (RuntimeError, json.JSONDecodeError) as e:
            log(f"  ⚠️ PR 조회 실패({sha[:8]}): {e}")
        if prs or DRY_RUN:
            break
        if i < attempts - 1:
            time.sleep(5)
    if not prs:
        return None
    merged = [p for p in prs if p.get("merged_at")] or prs
    p = merged[0]
    return {
        "number": p["number"],
        "title": p["title"],
        "url": p["html_url"],
        "author": (p.get("user") or {}).get("login", ""),
        "summary": extract_summary(p.get("body") or ""),
    }


def intro_info(repo, name):
    """이번 머지가 '도입'이 아닌 스킬(백필, 아카이브 없이 수정된 스킬)의 소개용 정보.

    초기 스킬들은 기능 PR 스택에 섞여 머지돼 `commits/{sha}/pulls`가 무관한 PR(예: #144 작품 평가)이나
    이후의 릴리스 PR을 돌려준다 → 그 PR은 Summary도 링크도 쓰지 않고, 도입 커밋 제목·링크만 남긴다.
    """
    out = run(
        ["git", "log", "--diff-filter=A", "--format=%H%x00%s", "-1", "--", f"{SKILLS_DIR}/{name}/SKILL.md"],
        check=False,
    ).strip()
    if not out:
        return None
    sha, subject = out.split("\x00", 1)
    return {
        "number": None, "title": "", "url": "", "author": "",
        "summary": f"아카이브 도입 전부터 있던 스킬이에요 — 도입 커밋 `{subject}` ({SERVER}/{repo}/commit/{sha[:8]})",
    }


def skill_url(repo, name):
    return f"{SERVER}/{repo}/blob/develop/{SKILLS_DIR}/{name}/SKILL.md"


def wiki_url(repo, name):
    return f"{SERVER}/{repo}/wiki/Skill-{name}"  # wiki_sync.py가 만드는 페이지명과 맞춘다


# ── 스킬 ↔ 스레드 연결 파일 (위키 저장소) ──────────────────────────────────────


def load_threads(repo):
    """THREADS_FILE → {"guild": "<서버 ID>", "skills": {"<스킬>": {"thread": "<ID>", "deleted": bool}}}.

    파일이 없으면(처음 실행) 예전 `skill-archive` 라벨 이슈 본문의 스레드 링크로 한 번 채운다 — #347 이전에 만든
    스레드를 이어 쓰기 위한 1회성 이전이다(이후엔 파일이 있어 이 분기를 안 탄다). 깨진 파일이면 실행을 멈춘다 —
    빈 걸로 간주하면 모든 스킬의 글이 중복 생성된다.
    """
    empty = {"guild": "", "skills": {}}
    if THREADS_FILE and os.path.exists(THREADS_FILE):
        with open(THREADS_FILE, encoding="utf-8") as f:
            return {**empty, **json.load(f)}
    pages = json.loads(run(["gh", "api", "--paginate", "--slurp",
                            f"repos/{repo}/issues?labels=skill-archive&state=all&per_page=100"]))
    for issue in (i for page in pages for i in page):
        m = re.search(r"discord\.com/channels/(\d+)/(\d+)", issue.get("body") or "")
        if issue["title"].startswith("[Skill] ") and m:
            empty["guild"] = empty["guild"] or m.group(1)
            empty["skills"][issue["title"][len("[Skill] "):]] = {"thread": m.group(2), "deleted": False}
    log(f"연결 파일이 없어 예전 아카이브 이슈에서 스레드 {len(empty['skills'])}개를 이어받음")
    save_threads(empty)
    return empty


def save_threads(threads):
    """글을 만들거나 상태가 바뀔 때마다 바로 저장한다 — 뒤에서 실패해도 그때까지의 연결은 남게(push는 워크플로가)."""
    if DRY_RUN or not THREADS_FILE:
        return
    with open(THREADS_FILE, "w", encoding="utf-8") as f:
        json.dump(threads, f, ensure_ascii=False, indent=2, sort_keys=True)
        f.write("\n")


# ── Discord 웹훅 ─────────────────────────────────────────────────────────────


def post_webhook(payload, thread_id=None):
    """메시지를 보내고 응답 메시지 객체를 돌려준다. thread_id 없으면 포럼에 새 글(payload에 thread_name 필요)."""
    if DRY_RUN or not WEBHOOK:
        log(f"  [dry-run] webhook{' → thread ' + thread_id if thread_id else ' → 새 포럼 글'}:\n"
            + json.dumps(payload, ensure_ascii=False, indent=2))
        return {"channel_id": "DRY_RUN_THREAD"}
    query = "?wait=true" + (f"&thread_id={thread_id}" if thread_id else "")
    # PR Summary 원문이 실리므로 @everyone·@here·역할 멘션이 서버 전체를 핑하지 않게 막는다
    data = json.dumps({**payload, "allowed_mentions": {"parse": []}}).encode()
    for _ in range(5):
        req = urllib.request.Request(
            WEBHOOK + query, data=data, method="POST",
            # 기본 Python-urllib UA는 Discord(Cloudflare)가 403으로 막는다
            headers={"Content-Type": "application/json", "User-Agent": "WSS-skill-archive (github-actions, 1.0)"},
        )
        try:
            with urllib.request.urlopen(req, timeout=30) as res:
                return json.loads(res.read() or b"{}")
        except urllib.error.HTTPError as e:
            if e.code == 429:
                try:
                    wait = float(json.loads(e.read() or b"{}").get("retry_after", 2))
                except (json.JSONDecodeError, ValueError):  # Cloudflare HTML 429 등
                    wait = 5.0
                log(f"  ⏳ Discord rate limit — {wait}s 대기")
                time.sleep(wait + 0.5)
                continue
            raise RuntimeError(f"Discord 웹훅 {e.code}: {e.read().decode(errors='replace')}")
    raise RuntimeError("Discord 웹훅 rate limit 재시도 초과")


_GUILD = []


def thread_url(thread_id):
    """스레드 링크엔 서버(guild) ID가 필요한데 웹훅 메시지 응답엔 없어, 웹훅 정보(GET)에서 한 번 가져온다."""
    if not _GUILD:
        guild = "GUILD"
        if WEBHOOK and not DRY_RUN:
            try:
                req = urllib.request.Request(WEBHOOK, headers={"User-Agent": "WSS-skill-archive (github-actions, 1.0)"})
                with urllib.request.urlopen(req, timeout=30) as res:
                    guild = json.loads(res.read()).get("guild_id") or ""
            except Exception as e:  # 읽기 타임아웃(TimeoutError)·연결 끊김 등도 — 여기서 터지면 연결 파일 저장까지 못 간다
                log(f"  ⚠️ 웹훅 guild 조회 실패 — 스레드 링크 생략: {e}")
                guild = ""
        _GUILD.append(guild)
    return f"https://discord.com/channels/{_GUILD[0]}/{thread_id}" if _GUILD[0] else None


def intro_embed(repo, meta, pr):
    fields = [
        {"name": "설명 · 활용", "value": truncate(meta["description"] or "(description 없음)", 1024)},
        {"name": "추가 이유", "value": truncate((pr or {}).get("summary") or "(PR Summary 없음)", 1024)},
    ]
    links = [f"[SKILL.md]({skill_url(repo, meta['name'])})", f"[위키]({wiki_url(repo, meta['name'])})"]
    if pr and pr["number"]:
        links.insert(1, f"[도입 PR #{pr['number']}]({pr['url']})")
    fields.append({"name": "링크", "value": " · ".join(links)})
    embed = {
        "title": f"🧩 /{meta['name']}",
        "url": skill_url(repo, meta["name"]),
        "color": 0x5865F2,
        "fields": fields,
        "footer": {"text": "보완 아이디어·피드백은 이 스레드에 남겨주세요"
                   + (f" · by @{pr['author']}" if pr and pr.get("author") else "")},
    }
    if meta["short"]:
        embed["description"] = truncate(meta["short"], 4096)
    return embed


def change_text(kind, pr, compare_url):
    head = {"modified": "🔧 스킬이 업데이트됐어요", "deleted": "🗑 스킬이 삭제됐어요", "readded": "♻️ 스킬이 다시 추가됐어요"}[kind]
    lines = [f"**{head}**"]
    if pr and pr["number"]:
        lines.append(f"PR [#{pr['number']} {pr['title']}]({pr['url']})" + (f" by @{pr['author']}" if pr["author"] else ""))
        if pr["summary"]:
            lines.append("\n" + pr["summary"])
    if compare_url:
        lines.append(f"\n[변경 diff]({compare_url})")
    return "\n".join(lines)


# ── 처리 ─────────────────────────────────────────────────────────────────────


def open_thread(repo, meta, pr, threads):
    """포럼 글을 만들고 스킬 ↔ 스레드 연결을 연결 파일에 바로 저장한다. 만든 스레드 ID를 돌려준다."""
    payload = {"thread_name": truncate(f"/{meta['name']}", 100), "embeds": [intro_embed(repo, meta, pr)]}
    # 포럼 태그는 글을 만들 때만 붙일 수 있다(웹훅은 이후 태그 수정 불가) — 분류 매핑이 없으면 태그 없이 올린다
    tag_id = next((c.get("discordTag") for c in CONFIG.get("categories", []) if c.get("name") == meta.get("category")), None)
    if tag_id:
        payload["applied_tags"] = [tag_id]
    else:
        print(f"::warning::/{meta['name']}의 분류('{meta.get('category', '')}')에 맞는 Discord 태그가 없어 태그 없이 올림 "
              f"— SKILL.md의 category와 {CONFIG_PATH}의 categories를 확인하세요", flush=True)
    thread_id = str(post_webhook(payload).get("channel_id", ""))
    if not thread_id:
        raise RuntimeError("Discord 응답에 스레드 ID가 없음")
    url = thread_url(thread_id)
    if url and not threads.get("guild"):
        threads["guild"] = url.split("/")[-2]  # wiki_sync.py가 스킬 페이지에 글 링크를 만들 때 쓴다
    threads["skills"][meta["name"]] = {"thread": thread_id, "deleted": False}
    save_threads(threads)
    return thread_id


def process(repo, threads, name, action, pr, compare_url):
    entry = threads["skills"].get(name)
    meta = read_frontmatter(name, os.environ.get("AFTER") or "HEAD")

    # 삭제 처리가 실패했던 스킬을 dispatch(skills=<이름>)로 다시 돌리면 삭제로 이어서 처리한다
    if action == "backfill" and meta is None and entry and not entry["deleted"]:
        action = "deleted"

    if action == "deleted":
        if not entry or entry["deleted"]:
            log("  연결된 스레드 없음(또는 이미 삭제 처리됨) — 건너뜀")
            return
        post_webhook({"content": truncate(change_text("deleted", pr, compare_url), 2000)}, entry["thread"])
        entry["deleted"] = True  # 연결은 지우지 않는다 — 다시 추가되면 같은 스레드를 이어 쓴다
        save_threads(threads)
        log(f"  🗑 삭제 기록 → 스레드 {entry['thread']}")
        return

    if meta is None:
        log("  SKILL.md 없음 — 건너뜀")
        return

    if not entry:
        # 이번 머지가 스킬을 '도입'한 게 아니면(백필·기록 없는 스킬의 수정) 이번 PR Summary는 추가 이유가 아니다
        intro = pr if action == "added" else intro_info(repo, name)
        log(f"  💬 Discord 스레드 생성 {open_thread(repo, meta, intro, threads)}")
        return

    if action == "backfill" and not entry["deleted"]:
        log("  이미 스레드 있음 — 건너뜀")
        return

    readded = entry["deleted"]
    post_webhook({"content": truncate(change_text("readded" if readded else "modified", pr, compare_url), 2000)},
                 entry["thread"])
    if readded:
        entry["deleted"] = False
        save_threads(threads)
    log(f"  {'♻️ 재추가' if readded else '🔧 업데이트'} 기록 → 스레드 {entry['thread']}")


def main():
    if not WEBHOOK and not DRY_RUN:
        # fail-soft: 시크릿 미설정이 develop 빌드를 빨갛게 만들지 않게
        print("::warning::DISCORD_SKILL_WEBHOOK_URL 시크릿이 없어 스킬 아카이브를 건너뜀")
        return 0

    repo = resolve_repo()
    after = os.environ.get("AFTER") or run(["git", "rev-parse", "HEAD"]).strip()
    os.environ["AFTER"] = after
    before = os.environ.get("BEFORE", "")
    input_skills = os.environ.get("INPUT_SKILLS", "").strip()

    if input_skills:
        if input_skills == "all":
            names = sorted(d for d in os.listdir(SKILLS_DIR) if os.path.isfile(f"{SKILLS_DIR}/{d}/SKILL.md"))
        else:
            names = [s.strip() for s in input_skills.split(",") if s.strip()]
        targets = {n: "backfill" for n in names}
        pr_of = lambda _: None  # 백필은 process()가 intro_info()로 도입 커밋 기준 정보를 만든다
        compare_url = None
    else:
        try:
            targets = collect_changes(before, after)
        except RuntimeError as e:  # force push 등으로 BEFORE가 클론에 없을 때
            print(f"::error::변경 스킬 계산 실패 — 해당 스킬을 workflow_dispatch(skills=…)로 처리하세요: {e}")
            return 1
        pr = find_pr(repo, after) if targets else None
        pr_of = lambda _: pr
        compare_url = f"{SERVER}/{repo}/compare/{before}...{after}" if before and before != ZERO_SHA else None

    if not targets:
        log("변경된 스킬 없음")
        return 0

    if not THREADS_FILE and not DRY_RUN:
        # 연결 파일 없이 돌면 수정·삭제가 전부 새 글로 올라간다 — 워크플로가 위키 클론에 실패한 경우
        print("::error::THREADS_FILE(위키의 skill-archive-threads.json 경로)이 없어 스킬 아카이브를 멈춤")
        return 1
    threads = load_threads(repo)

    failed = []
    for name, action in targets.items():
        log(f"▶ {name} ({action})")
        try:
            process(repo, threads, name, action, pr_of(name), compare_url)
        except Exception as e:  # 한 스킬 실패가 나머지를 막지 않게 모아서 마지막에 실패 처리
            log(f"  ❌ {e}")
            failed.append(name)
        time.sleep(0 if DRY_RUN else 1)

    if failed:
        print(f"::error::스킬 아카이브 실패: {', '.join(failed)} — 스레드 생성이나 삭제 실패는 "
              "workflow_dispatch(skills=<이름>)로 복구돼요. 업데이트 기록 실패는 dispatch로 다시 안 올라가니 "
              "스레드에 직접 남겨주세요(Re-run은 성공한 스킬까지 중복 기록해요).")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
