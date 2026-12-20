#!/usr/bin/env python3
"""Claude 커스텀 스킬(.claude/skills)·서브 에이전트(.claude/agents)를 GitHub 위키 페이지로 동기화한다.

사용: python3 .github/scripts/wiki_sync.py <위키_클론_디렉터리>
  - 매번 전체를 다시 생성한다(멱등) → 커밋·push는 워크플로가 diff가 있을 때만 한다.
  - 이 스크립트가 관리하는 페이지만 쓴다: `Claude-Skills`, `Claude-Agents`, `Skill-*`, `Agent-*`
    (+ `_Sidebar.md`의 자동 블록). 그 밖의 위키 페이지(Home 등 사람이 쓴 것)는 건드리지 않는다.
  - 원본에서 사라진 `Skill-*`/`Agent-*` 페이지는 삭제한다(폴더 위치가 바뀐 옛 파일 포함).

GitHub 위키는 폴더를 지원하지 않는다 — 저장소의 `Skills/`·`Agents/` 하위 폴더는 클론해서 볼 때의 정리일 뿐,
페이지 URL은 파일명만으로 정해지고(`/wiki/Skill-learn`) 기본 "Pages" 목록도 평평하다. 그래서 파일명은
위키 전체에서 유일해야 하고(접두어 유지), 화면상의 폴더링은 `_Sidebar.md`의 접이식 목록이 대신한다.

정본은 레포의 SKILL.md / agents/*.md 다. 위키는 읽기용 사본이라 위키에서 직접 고치면 다음 동기화 때 덮어쓴다.
외부 의존성 없음 원칙에 따라 표준 라이브러리만 쓴다.
"""

import glob
import json
import os
import posixpath
import re
import sys

SKILLS_DIR = ".claude/skills"
AGENTS_DIR = ".claude/agents"
SERVER = os.environ.get("GITHUB_SERVER_URL", "https://github.com")
REPO = os.environ.get("GITHUB_REPOSITORY", "Team-WSS/WSS-iOS-V2")
# 분류 목록(순서·이모지 — skill_archive.py와 공유). 목록에 없거나 category가 빠진 스킬은 맨 뒤 "기타"로 모은다.
CONFIG_PATH = ".github/skill-archive.json"
try:
    with open(CONFIG_PATH, encoding="utf-8") as f:
        CATEGORIES = [(c["name"], c.get("emoji", "")) for c in json.load(f).get("categories", [])]
except (OSError, json.JSONDecodeError, KeyError, TypeError) as e:
    print(f"::warning::{CONFIG_PATH}를 읽지 못해 분류 없이 한 목록으로 만듦: {e}", flush=True)
    CATEGORIES = []
OTHER = ("기타", "📁")
THREADS_FILE = "skill-archive-threads.json"  # 위키 저장소 루트 — skill_archive.py가 쓰고 여기선 읽기만 한다
BRANCH = "develop"
NOTICE = (
    "> 🤖 `skill-archive` 워크플로가 레포 원본에서 자동 생성한 페이지예요. "
    "**위키에서 직접 고치면 다음 동기화 때 덮어써지니**, 수정은 원본 파일에서 PR로 해주세요."
)
SIDEBAR_START = "<!-- auto:start — skill-archive 워크플로가 관리, 이 블록 밖에만 직접 쓰세요 -->"
SIDEBAR_END = "<!-- auto:end -->"
REL_LINK = re.compile(r"(\]\()(?!https?://|mailto:|#|/)([^)\s]+)(\))")


def parse(path):
    """frontmatter(한 줄 key: value 형식 전제)와 본문을 분리."""
    text = open(path, encoding="utf-8").read()
    meta, body = {}, text
    if text.startswith("---\n"):
        end = text.find("\n---", 4)
        if end != -1:
            for line in text[4:end].splitlines():
                m = re.match(r"^\s*([\w-]+):\s*(.*)$", line)
                if m:
                    meta[m.group(1)] = m.group(2).strip().strip("\"'")
            body = text[end + 4 :].lstrip("\n")
    return meta, body


def blob(path):
    return f"{SERVER}/{REPO}/blob/{BRANCH}/{path}"


def absolutize_links(body, src_path):
    """`../commit-types.md` 같은 상대 링크는 위키에서 깨지므로 레포 blob URL로 바꾼다."""
    base = posixpath.dirname(src_path)

    def repl(m):
        target, _, anchor = m.group(2).partition("#")
        resolved = posixpath.normpath(posixpath.join(base, target))
        return f"{m.group(1)}{blob(resolved)}{'#' + anchor if anchor else ''}{m.group(3)}"

    return REL_LINK.sub(repl, body)


def cell(text, limit=160):
    text = " ".join(text.split()).replace("|", "\\|")
    return text if len(text) <= limit else text[: limit - 1].rstrip() + "…"


def first_sentence(text):
    m = re.match(r"(.+?(?:다|요)\.)(\s|$)", text)
    return m.group(1) if m else text


def by_category(rows):
    """(name, summary, category) 목록을 설정 순서대로 [((분류명, 이모지), [(name, summary)...]), ...]로 묶는다(빈 분류 생략)."""
    known = dict(CATEGORIES)
    groups = [(c, [(n, s) for n, s, cat in rows if cat == c[0]]) for c in CATEGORIES]
    groups.append((OTHER, [(n, s) for n, s, cat in rows if cat not in known]))
    return [(c, items) for c, items in groups if items]


def category_label(category):
    """스킬 페이지 상단 표기용 — 설정에 있으면 이모지를 붙이고, 없으면 기타."""
    emoji = dict(CATEGORIES).get(category)
    return f"{emoji} {category}".strip() if emoji is not None else f"{OTHER[1]} {OTHER[0]}"


def skill_page(name, meta, body, src, discord_url=None):
    lines = [
        f"# /{name}",
        "",
        NOTICE,
        "",
        f"**{meta['short-description']}**" if meta.get("short-description") else "",
        "",
        f"분류: {category_label(meta.get('category', ''))}",
        "",
        "## 언제 쓰나",
        meta.get("description", "(description 없음)"),
        "",
        f"- 원본: [{src}]({blob(src)})",
        f"- 추가 이유·변경 이력·논의: [Discord 포럼 글]({discord_url})" if discord_url
        else "- 추가 이유·변경 이력·논의: Discord 포럼 `/" + name + "` 글 (아직 연결 정보 없음)",
        f"- 호출: Claude Code에서 `/{name}` 또는 설명의 트리거 문구로 요청",
        "",
        "---",
        "",
        absolutize_links(body, src),
    ]
    return "\n".join(lines).rstrip() + "\n"


def agent_page(name, meta, body, src):
    lines = [
        f"# {name} (서브 에이전트)",
        "",
        NOTICE,
        "",
        "## 언제 쓰나",
        meta.get("description", "(description 없음)"),
        "",
        f"- 원본: [{src}]({blob(src)})",
        f"- 사용 도구: `{meta['tools']}`" if meta.get("tools") else "- 사용 도구: (지정 없음 — 전체)",
        f"- 모델: `{meta['model']}`" if meta.get("model") else None,
        f"- 호출: Claude Code에서 \"{name}로 리뷰해줘\"처럼 이름을 지정하거나, 스킬이 내부에서 띄운다",
        "",
        "---",
        "",
        absolutize_links(body, src),
    ]
    return "\n".join(l for l in lines if l is not None).rstrip() + "\n"


def index_page(title, intro, rows, prefix, grouped=False):
    """grouped=True면 rows는 (name, summary, category)이고 분류별 표로 나눈다(스킬). 아니면 표 하나(에이전트)."""
    out = [f"# {title}", "", NOTICE, "", intro, ""]
    sections = [(f"## {emoji} {cat}".rstrip(), items) for (cat, emoji), items in by_category(rows)] if grouped else [(None, rows)]
    for heading, items in sections:
        if heading:
            out += [heading, ""]
        out += ["| 이름 | 설명 |", "|---|---|"]
        out += [f"| [{name}]({prefix}{name}) | {cell(summary)} |" for name, summary in items]
        out.append("")
    return "\n".join(out).rstrip() + "\n"


def sidebar_block(skill_rows, agent_rows):
    def group(icon, title, index, prefix, rows, grouped=False):
        # <summary> 뒤 빈 줄이 있어야 안쪽 마크다운 목록이 렌더된다
        if grouped:  # 스킬은 분류별 접이식 하위 목록으로
            items = "\n\n".join(
                f"<details open>\n<summary>{emoji} {cat} ({len(sub)})</summary>\n\n"
                + "\n".join(f"- [{name}]({prefix}{name})" for name, _ in sub) + "\n\n</details>"
                for (cat, emoji), sub in by_category(rows)
            )
            items = f"\n{items}"
        else:
            items = "\n".join(f"- [{name}]({prefix}{name})" for name, _ in rows)
        return (f"<details open>\n<summary><b>{icon} {title} ({len(rows)})</b></summary>\n\n"
                f"- **[전체 목록]({index})**\n{items}\n\n</details>")

    return "\n".join([
        SIDEBAR_START,
        "**[🏠 Home](Home)**",
        "",
        group("🧩", "Claude 스킬", "Claude-Skills", "Skill-", skill_rows, grouped=True),
        "",
        group("🤖", "서브 에이전트", "Claude-Agents", "Agent-", agent_rows),
        SIDEBAR_END,
    ])


def merge_sidebar(existing, block):
    """사람이 쓴 사이드바 내용은 보존하고 자동 블록만 교체(없으면 맨 위에 삽입)."""
    if existing and SIDEBAR_START in existing and SIDEBAR_END in existing:
        head, rest = existing.split(SIDEBAR_START, 1)
        tail = rest.split(SIDEBAR_END, 1)[1]
        return head + block + tail
    return block + "\n" + (f"\n{existing.lstrip()}" if existing and existing.strip() else "")


def main():
    if len(sys.argv) != 2 or not os.path.isdir(sys.argv[1]):
        sys.exit("사용: wiki_sync.py <위키_클론_디렉터리>")
    wiki = sys.argv[1]
    pages = {}
    # skill_archive.py가 위키에 남기는 스킬 ↔ Discord 스레드 연결(#347) — 스킬 페이지에 글 링크를 단다. 없으면 링크만 생략
    try:
        with open(os.path.join(wiki, THREADS_FILE), encoding="utf-8") as f:
            threads = json.load(f)
    except (OSError, json.JSONDecodeError):
        threads = {}
    guild = threads.get("guild", "")

    def discord_url(name):
        entry = threads.get("skills", {}).get(name) or {}
        return f"https://discord.com/channels/{guild}/{entry['thread']}" if guild and entry.get("thread") else None

    skill_rows = []
    for path in sorted(glob.glob(f"{SKILLS_DIR}/*/SKILL.md")):
        name = path.split("/")[2]
        meta, body = parse(path)
        pages[f"Skills/Skill-{name}.md"] = skill_page(name, meta, body, path, discord_url(name))
        skill_rows.append((name, meta.get("short-description") or first_sentence(meta.get("description", "")), meta.get("category", "")))

    agent_rows = []
    for path in sorted(glob.glob(f"{AGENTS_DIR}/*.md")):
        meta, body = parse(path)
        name = meta.get("name") or os.path.splitext(os.path.basename(path))[0]
        pages[f"Agents/Agent-{name}.md"] = agent_page(name, meta, body, path)
        agent_rows.append((name, first_sentence(meta.get("description", ""))))

    pages["Skills/Claude-Skills.md"] = index_page(
        "Claude 커스텀 스킬",
        f"레포의 `{SKILLS_DIR}/`에 있는 팀 공용 Claude Code 스킬 {len(skill_rows)}개예요. "
        "작업 흐름 속 쓰임새는 [docs/WORKFLOW.md]" f"({blob('docs/WORKFLOW.md')})의 \"스킬 체인\" 절을 보세요.",
        skill_rows,
        "Skill-",
        grouped=True,
    )
    pages["Agents/Claude-Agents.md"] = index_page(
        "Claude 서브 에이전트",
        f"레포의 `{AGENTS_DIR}/`에 있는 팀 공용 서브 에이전트 {len(agent_rows)}개예요. 주로 스킬이 리뷰·추출 단계에서 띄워요.",
        agent_rows,
        "Agent-",
    )

    sidebar_path = os.path.join(wiki, "_Sidebar.md")
    old_sidebar = open(sidebar_path, encoding="utf-8").read() if os.path.exists(sidebar_path) else None
    pages["_Sidebar.md"] = merge_sidebar(old_sidebar, sidebar_block(skill_rows, agent_rows))

    # 원본에서 사라졌거나 위치가 바뀐 관리 대상 페이지 정리(위키 어디에 있든 — 폴더 도입 전 루트 파일 포함)
    managed = ("Skill-*.md", "Agent-*.md", "Claude-Skills.md", "Claude-Agents.md")
    for pattern in managed:
        for stale in glob.glob(os.path.join(wiki, "**", pattern), recursive=True):
            rel = os.path.relpath(stale, wiki)
            if rel not in pages:
                os.remove(stale)
                print(f"🗑 {rel}")

    for fname, content in pages.items():
        dest = os.path.join(wiki, fname)
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        old = open(dest, encoding="utf-8").read() if os.path.exists(dest) else None
        if old != content:
            with open(dest, "w", encoding="utf-8") as f:
                f.write(content)
            print(f"{'✏️' if old is not None else '🆕'} {fname}")
    print(f"스킬 {len(skill_rows)}개 · 에이전트 {len(agent_rows)}개 동기화 완료")


if __name__ == "__main__":
    main()
