# 작업 방식 (Workflow)

전체 구조는 [ARCHITECTURE.md](ARCHITECTURE.md), 코드 규칙은 각 레이어 가이드(`Projects/<Layer>/CLAUDE.md`) 참고.
이 문서는 **프로세스**(브랜치·커밋·PR·모듈 추가·테스트·CI)만 다룬다.

## 브랜치 · 커밋 · PR

- **브랜치**: `Type/#이슈번호` — 예: `Feat/#108`, `Fix/#88`, `Docs/#130`, `Chore/#98`, `Refactor/#96`, `Design/#123`.
- **커밋 메시지**: `[Type] #이슈번호 - 한글 설명` — 예: `[Feat] #108 - 홈 화면 추천 섹션 구현`.
  - 양식은 `.githooks/commit-msg` 훅이 로컬 커밋 시 검증한다(Xcode/터미널 직접 커밋 포함). Type 어휘의 단일 진실 소스는 `.claude/skills/commit-types.md`. 훅 활성화는 클론 후 1회 `git config core.hooksPath .githooks`(`/setup`이 안내).
- **base 브랜치**: `develop` (운영 릴리스는 `main` — `develop → main` 단방향 승격만 한다. 아래 "배포(App Store 심사 제출)" 참고).
- **머지는 반드시 PR 경유** — 브랜치 보호 규칙이 직접 push를 막는다.
- 작업 시작: `develop` 최신화 → `Type/#이슈`로 분기.

## 스킬 체인 (작업 한 사이클)

한 작업은 아래 스킬 순서를 탄다. 메인이 **전환점마다 다음 스킬을 능동 제안**한다(행동 규칙은 루트 `CLAUDE.md` "작업 흐름" 절). 절차·함정은 각 `SKILL.md`가 정본.

1. **`new-issue`** — GitHub 이슈 생성 + `Type/#이슈` 브랜치 분기·push (외부 비가역 → 승인 게이트).
2. **`new-feature`** *(Feature 작업 한정)* — 모듈 생성 → View/VM·Factory 골격 → Figma→WSS UI → 리뷰 수렴.
3. **`make-PR`** — 통합 리뷰 수렴 → 관련 문서 동기화 → PR 본문 검토 → GitHub PR 생성 (**PR 생성까지만**).
4. **`ready-merge`** — 작업 브랜치를 `develop` 위로 rebase + `--force-with-lease` push로 머지 가능 상태로 (**머지 버튼은 사람이**).

비-Feature 작업은 2번을 건너뛴다(`new-issue` → 작업 → `make-PR` → `ready-merge`).

### 스킬 아카이브 · Discord 포럼 · 위키 (#295, #347)

`.claude/skills/<name>/`가 develop에 머지되면 `.github/workflows/skill-archive.yml`(로직은 `.github/scripts/skill_archive.py`)이 스킬별로 기록한다. 기록은 **Discord 포럼(정본 기록·논의)과 위키(읽기용 문서) 두 곳**이다 — GitHub 이슈는 쓰지 않는다(#347: 스킬마다 생기던 `[Skill] <name>` 이슈가 작업 이슈 목록에 섞여 없앴다. 그때까지의 #331~#346은 닫혀 있다). 두 job 모두 **develop에서만** 돈다(다른 브랜치를 골라 Run workflow 해도 skip — 미머지 스킬이 아카이브·위키에 섞이지 않게).

- **정본 = Discord 포럼 글** — 스킬 1개당 글 1개(스레드). 첫 글(카드)에 설명·활용(frontmatter `description`), 추가 이유, SKILL.md·위키·도입 PR 링크가 실리고, 변경 이력은 같은 스레드에 이어 붙는다. 보완 아이디어도 그 스레드에서 논의한다. PR 본문이 실려도 `@everyone` 등 멘션은 울리지 않게 막아뒀다.
- **추가 이유** = 스킬을 도입한 PR 본문의 `💭 Summary` 절(`make-PR` 4단계 안내 참고). 아카이브 도입 전부터 있던 스킬(백필, 또는 아카이브 없이 수정된 스킬)은 도입 커밋 제목·링크를 대신 쓰고 PR 링크는 싣지 않는다 — 초기 스킬은 기능 PR 스택에 섞여 머지돼서, 커밋으로 찾은 PR이 엉뚱한 PR(예: #144)을 가리킨다.
- **수정** → 같은 스레드에 "🔧 업데이트"(그 PR·Summary·diff)를 이어 붙인다 → 스킬을 건드리는 PR의 Summary는 전부 밖으로 나간다. **삭제** → "🗑 삭제됨"을 남긴다. 다시 추가되면 같은 스레드에 "♻️ 다시 추가"를 남기고 이어 쓴다. 첫 카드는 다시 만들지 않는다(설명이 바뀌어도 카드는 처음 그대로 — 최신 설명은 위키·SKILL.md).
- **스킬 ↔ 스레드 연결 = 위키 저장소의 `skill-archive-threads.json`** (`{"guild": 서버ID, "skills": {"<스킬>": {"thread": 스레드ID, "deleted": bool}}}`). 웹훅은 포럼 글 목록을 조회할 수 없어서 이 파일이 유일한 연결 기록이다 — **항목을 지우거나 파일을 잃으면 다음 처리 때 그 스킬 글이 새로 생긴다.** archive job이 위키를 클론해 읽고, 글을 만들거나 삭제·재추가 상태가 바뀌면 커밋·push한다(실패해도 그때까지의 변경은 push — `always()`). 위키 클론에 실패하면 중복 글을 막으려고 archive job이 멈춘다. 위키에 파일이 아직 없으면(첫 실행) 예전 `skill-archive` 라벨 이슈(#331~#346, 닫힘) 본문의 Discord 링크로 한 번 채운다 — #347 이전 스레드를 이어 쓰기 위한 1회성 이전이라, 그 이슈들을 지우기 전엔 파일이 위키에 생겼는지 확인할 것. 레포 브랜치가 아니라 위키에 두는 건 develop이 PR로만 바뀌어(브랜치 보호) 워크플로가 직접 커밋할 수 없어서다. `wiki` job은 archive 뒤에 돌며 이 파일로 스킬 페이지에 Discord 글 링크를 단다(위키 페이지 정리 대상이 아니라 지워지지 않는다).
- **최초 셋업(사람이)**: ① Discord 포럼 채널 생성 → 채널 설정 → 연동 → 웹훅 생성. 분류별 포럼 태그를 만들고 그 ID를 `.github/skill-archive.json`에 넣는다(아래 "분류" 항목). 분류가 없는 스킬은 태그 없이 올라가니 "태그 필수"는 끈다(켜 두면 그 글이 거절된다). ② repo Secrets에 `DISCORD_SKILL_WEBHOOK_URL` 등록 — **없으면 Discord 기록을 통째로 건너뛰고 위키만 동기화된다**(경고만 남김). 시크릿 없이 머지된 수정·삭제 이력은 나중에 백필로 복구되지 않는다(백필은 "존재"만 다룸). ③ 레포 Wiki 탭에서 첫 페이지(Home)를 한 번 만든다 — GitHub은 이 전엔 위키 저장소 자체를 만들지 않아 동기화가 건너뛰어지고, 연결 파일을 둘 곳이 없어 archive job도 멈춘다(목차 링크는 자동 사이드바가 넣는다). ④ Actions → `Skill Archive` → Run workflow(`skills=all`)로 기존 스킬을 백필한다(위키도 이때 함께 동기화된다).
- **백필(`skills=…`) 동작**: 연결 파일에 없는 스킬은 스레드를 만든다(추가 이유는 도입 커밋 제목). 이미 스레드가 있으면 건너뛴다(삭제 표시된 스킬이 다시 있으면 재추가로 기록). 디스크에서 사라졌는데 연결 파일엔 살아 있는 스킬은 삭제로 처리한다(`all`엔 안 잡히니 이름을 직접 준다).
- **실패 시**: 스레드 생성이나 삭제 처리 실패는 그 스킬명으로 Run workflow(`skills=<name>`)를 돌려 복구한다. **업데이트(수정) 기록 실패는 dispatch로 다시 안 올라가니** 스레드에 직접 남긴다. 실패한 run을 "Re-run"하면 같은 push의 성공한 스킬까지 업데이트가 중복 기록된다. 연결 파일 push가 실패하면 로그에 찍힌 파일 내용을 위키 저장소의 `skill-archive-threads.json`에 직접 반영한다(안 하면 다음 수정 때 글이 중복된다).
- **동시 머지**: archive job은 concurrency로 줄 세우지 않는다 — GitHub은 대기 실행을 1개만 남기고 취소해서, 연달아 머지되면 중간 push가 영구 유실되기 때문이다. 대신 같은 스킬을 수 초 간격으로 두 번 머지하면 스레드가 중복될 수 있다(드묾 — 생기면 하나를 지우고 연결 파일을 남은 스레드로 맞춘다). 연결 파일 push는 rebase 후 3번까지 재시도한다.
- **위키 = 읽기용 문서** — 같은 워크플로의 `wiki` job(`.github/scripts/wiki_sync.py`)이 스킬 **과 서브 에이전트(`.claude/agents/`)** 전체를 `Claude-Skills`·`Claude-Agents` 목차와 `Skill-<name>`·`Agent-<name>` 페이지로 다시 만든다(스킬·에이전트·두 스크립트가 바뀐 머지마다, 그리고 Run workflow 때). 원본에 없는 `Skill-*`·`Agent-*` 페이지는 지우고, 그 밖의 위키 페이지(Home 등)는 건드리지 않는다. GitHub 위키는 폴더를 지원하지 않는다 — 위키 저장소의 `Skills/`·`Agents/` 폴더는 클론해서 볼 때만 정리돼 보이고, 페이지 주소는 파일명만으로 정해진다(그래서 `Skill-`·`Agent-` 접두어로 이름 충돌을 막는다). 화면에서의 폴더링은 자동 생성되는 `_Sidebar.md`의 접이식 목록이 맡는다. 사이드바는 `<!-- auto:start …-->`~`<!-- auto:end -->` 블록만 다시 만들어지니(시작 마커는 안내 문구가 붙은 긴 주석 — 손으로 흉내 내지 말고 생성된 것을 그대로 둔다) 직접 쓸 내용은 블록 밖에 둔다. 정본은 레포 파일이니 **위키에서 직접 고치지 말 것**(다음 동기화 때 덮어써진다). SKILL.md 안의 상대 링크는 레포 blob URL로 바꿔 싣는다.
- **분류** — 스킬마다 SKILL.md frontmatter `metadata`에 `category: <분류명>`을 적는다(`short-description` 바로 아래). 분류 목록(순서·이모지·Discord 태그 ID)의 단일 정본은 `.github/skill-archive.json`이고 두 스크립트가 같이 읽는다. Discord는 새 글에 그 분류의 포럼 태그를 붙이고(`applied_tags`), 위키는 사이드바·`Claude-Skills` 목차를 분류별로 묶고 스킬 페이지 상단에 분류를 표시한다. `category`가 없거나 목록에 없는 분류는 위키에선 맨 뒤 "기타"로 모이고, Discord엔 태그 없이 올라간다(경고만 — 실패 아님).
  - **새 스킬**은 기존 분류 중 하나를 적는다. **새 분류**가 필요하면 Discord 포럼 태그를 먼저 만들고 그 ID와 함께 `skill-archive.json`에 추가한다. 태그 이름·`category`·설정의 `name`은 글자 그대로 비교한다(`환경·문서`의 가운뎃점은 U+00B7).
  - ⚠️ **Discord 태그는 글을 만들 때만 붙는다** — 웹훅은 이미 있는 글의 태그를 바꿀 수 없어서, 나중에 스킬의 분류를 바꾸거나 태그를 새로 만들면 기존 글의 태그는 포럼에서 손으로 고친다. 위키는 매 동기화마다 다시 만들어져 자동으로 따라온다.
  - 태그 ID는 Discord 화면에 안 보인다 — 웹 Discord(discord.com/app)에서 개발자 도구 Network를 열고 포럼 설정의 태그를 저장하면 생기는 `PATCH channels/<id>` 응답의 `available_tags`에서 읽는다. 비밀값이 아니라 파일에 그대로 둔다.
- **로컬 점검**(레포 루트에서, gh 로그인 필요 — PR 조회는 한다): `BEFORE=<sha> AFTER=<sha> python3 .github/scripts/skill_archive.py --dry-run`(또는 `INPUT_SKILLS=all`) — 웹훅 호출·연결 파일 저장 없이 payload만 출력한다. 위키의 연결 파일로 실제처럼 보려면 `THREADS_FILE=<위키 클론>/skill-archive-threads.json`을 같이 준다. 위키는 `python3 .github/scripts/wiki_sync.py <빈 디렉터리>`로 생성 결과를 확인한다.

## 테스트 (필수)

- 새 **Domain** 코드 중 판단하는 코드(분기·검증·계산이 있는 Entity·정책·UseCase)는 **테스트 없이 머지 금지**. 넘기기만 하는 UseCase는 테스트하지 않는다.
- 작업 순서(목록 합의 → 작성 → ArchLint·`TEST_SPEC.md` → 뮤테이션)와 이유는 [docs/TESTING.md](TESTING.md) (테스트=읽히는 명세).
- **테스트 없이 머지 금지 의무는 Domain 한정**. 단 Data·Feature에도 테스트가 있으면 CI가 함께 돌려 지킨다.

## CI

- 워크플로: `.github/workflows/test.yml` (`Run Tests`). (스킬 아카이브·위키 동기화 `skill-archive.yml`은 위 "스킬 아카이브" 절)
- 트리거: **develop 또는 main 대상 PR을 올리면 자동 실행**. `/domain-test` 댓글·수동 `workflow_dispatch`는 재실행용.
- `Project.swift`가 `.tests` 타깃을 선언한 **정식 모듈(Core·Domain·Data·Feature)** 을 자동 스캔해 **레이어별 잡**으로 묶고, 잡 안에서 모듈을 차례로 테스트한다(macOS 러너 동시 5대 한도 때문, #350). 한 모듈이 실패하거나 10분을 넘겨도 나머지는 계속 돌고, 모듈별 결과는 각 잡의 Summary 표에 남는다. 실패를 재실행하면 그 레이어 전체가 다시 돈다.
- **러너 부족 자동 재시도**: macOS 러너를 못 받아 취소된 잡은 `test-retry.yml`이 다시 돌린다(첫 실행 포함 최대 5번). 진짜 실패가 섞여 있으면 돌리지 않는다. `workflow_run`이라 **develop에 머지된 버전만 동작**하므로, 이 파일을 고친 PR에서는 바뀐 동작을 볼 수 없다.
- 유령 폴더(레지스트리에 없는 rename/브랜치 잔재)는 `Project.swift`가 없어 자동 제외된다 — 폴더 잔재가 매트릭스를 깨지 않는다.
- **머지 게이트**: `All Tests Passed` job이 전체 통과를 판정한다. develop 브랜치 보호에서 이 체크를 필수 통과(required status check)로 지정하면 빨간 PR은 머지가 막힌다(GitHub → Settings → Branches → develop → Require status checks → `All Tests Passed`).
- **아키텍처 검사**: `Architecture Rules` job이 자체 SwiftSyntax 검사기(`Tooling/ArchLint`)로 VM 계약(`ObservableObject` 계열 금지)을 **error**(막음), Service 분기를 **warning**(리포트만)으로 본다. Domain 테스트 명세 규칙과 `TEST_SPEC.md` 최신 여부도 여기서 error로 본다(`docs/TESTING.md`) — ubuntu + 공식 swift 컨테이너라 Xcode 불필요. 이 job(`Architecture Rules`)도 별도 필수 통과 체크로 걸 수 있다(develop이 초록인 걸 확인한 뒤). 규칙 추가·심각도 정책은 `Tooling/ArchLint/README.md`.
- **스타일 검사**: `Swift Format` job이 Apple swift-format(툴체인 번들 — 별도 설치 없음)으로 스타일을 검사한다 — **변경된 `.swift` 파일만**(레거시 전체 아님), 지금은 **report-only**(위반 출력만, 안 막음). 규칙 allowlist는 루트 `.swift-format`, 게이트 로직·규칙 선정 근거는 `Tooling/SwiftFormat/README.md`. develop 초록 확인 후 `--strict` + 필수 통과 체크로 승격 예정(전체 리포맷은 `docs/TODO.md`(AI 검증 후속) 3번).

## 배포 (App Store 심사 제출)

### 릴리스 흐름 — develop → main 단방향 (2026-10-04, #284)

```
develop ──●──●──●(준비 PR: 버전·노트)──●──●──
                 \
main ─────────────●(승격 PR merge → tag vX.Y.Z)
```

1. **준비 PR (base=develop)**: `Setting/#N` 브랜치에서 `Projects/App/Project.swift`의 `MARKETING_VERSION`과 `fastlane/metadata/ko/release_notes.txt`를 갱신해 develop에 머지한다.
2. **승격 PR (head=develop, base=main)**: develop 자체를 main으로 올린다. 머지 방식은 **"Create a merge commit"** — squash하면 main에 develop에 없는 커밋이 생긴다.
- 두 단계 모두 `make-release-PR` 스킬이 진행한다(`.claude/skills/make-release-PR/SKILL.md`).
- ⚠️ **main에만 들어가는 커밋을 만들지 않는다**(핫픽스 포함 — develop에서 고쳐 승격한다). 예전엔 버전·릴리즈노트 커밋을 릴리스 브랜치 → main에만 넣고 develop은 동기화하지 않아, 릴리스마다 `MARKETING_VERSION` 줄이 충돌하고 그래프가 양방향으로 꼬였다(PR #285에서 실측). `make-release-pr.sh preflight`의 `MAIN_ONLY_COMMITS`가 0이 아니면 이 규칙이 깨진 것 — 준비 PR에서 `origin/main`을 merge해 develop으로 흡수한 뒤 승격한다.

### 자동 제출

- 워크플로: `.github/workflows/release.yml` (`Submit to App Store Review`).
- 트리거: **`main`에 push**(= develop→main 릴리스 PR이 merge될 때). 내부적으로 fastlane `release` lane(`fastlane/Fastfile`)을 실행 — 빌드 → `deliver(submit_for_review: true)`로 실제 App Store 심사에 제출한다.
- ⏸ **현재 자동 제출 꺼짐(2026-10-21~)**: 당분간 App Store Connect에서 사람이 수동으로 제출한다 — `release` lane이 하던 **Release 빌드 업로드·릴리즈 노트 입력·심사 제출을 모두 사람이 직접** 한다(`release_notes.txt`도 자동으로 올라가지 않으니 그 내용을 ASC "새로운 기능" 칸에 직접 붙여 넣는다). repo variable **`AUTO_SUBMIT_ENABLED`**가 `true`가 아니면 `submit` job이 skip된다(미설정 = 꺼짐). 다시 켜려면 GitHub Settings → Variables에서 `AUTO_SUBMIT_ENABLED=true`로 만들면 된다(코드 수정 불필요).
- **세 겹의 안전장치**(컷오버 전 오발동 방지 + on/off 스위치):
  1. GitHub Actions repo variable **`CUTOVER_READY`**가 `true`가 아니면 job이 `if:`에서 그냥 **skip**된다 — 승인 요청조차 뜨지 않는다. **2026-09-21부터 `true`로 전환됨**(컷오버 체크리스트 완료 — Bundle ID·서명·Kakao/Apple 로그인 확인·실제 심사 승인·GitHub Actions secrets 등록까지 끝남, 히스토리는 git log 참고) — 이 조건만으로는 아직 실행되지 않고 2번 스위치도 켜져 있어야 한다.
  2. `AUTO_SUBMIT_ENABLED`가 `true`가 아니면 마찬가지로 `if:`에서 skip된다(위 ⏸ 참고).
  3. 위 둘이 `true`라도 `environment: app-store-release`에 걸린 **Required reviewers**가 GitHub에서 수동 승인해야 실제로 실행된다.
  - `Fastfile`의 `release` lane 자체에도 같은 `CUTOVER_READY` 가드가 있다 — 로컬에서 `bundle exec fastlane ios release`를 직접 쳐도 동일하게 막힌다(defense-in-depth).
- **푸시 설정 파일**: 운영용 `GoogleService-Info.plist` 내용을 `GOOGLE_SERVICE_INFO_PLIST` 시크릿에 그대로 넣어둔다. 없거나 다른 앱의 파일이면 빌드 전에 실패한다.
- **릴리즈 노트**: `fastlane/metadata/ko/release_notes.txt`가 이번 제출의 "새로운 기능" 문구로 자동 업로드된다(자동 제출이 켜져 있을 때만 — 꺼져 있으면 위 ⏸대로 수동 입력) — 준비 PR(develop 대상)마다 이 파일을 갱신한다(git으로 버전 관리·리뷰 대상).
- `main` 브랜치 보호는 `develop`과 동일하게 강화되어 있다(필수 상태 체크 `All Tests Passed`/`Architecture Rules`, force-push·삭제 금지) — `develop→main` PR도 `test.yml`의 같은 검사를 받는다(위 CI 섹션의 트리거가 `main`도 포함).
- TestFlight 내부 배포: Release 스킴(`release_beta` lane)은 GitHub Actions에서 `Submit to App Store Review`를 **Run workflow**로 수동 실행하면 된다(브랜치 선택 가능, 심사 제출·태그 생성은 안 함, `app-store-release` 승인은 필요). 로컬에서는 `archive-debug`/`archive-release` 스킬로 실행한다.
- **`tag_release` job**(같은 `release.yml`, #275)은 `submit` job과 별개로 **`CUTOVER_READY`·`AUTO_SUBMIT_ENABLED`와 무관하게 `main` push마다 항상 실행**된다 — `Projects/App/Project.swift`의 `MARKETING_VERSION`에서 버전을 추출해 `v{버전}` GitHub Release/태그를 만든다(notes는 `--generate-notes`의 자동 PR 목록만 — App Store용 `release_notes.txt`는 싣지 않음, 동일 태그 있으면 스킵). 실제 App Store 제출 여부와 무관한 순수 릴리즈 이력 기록용이라 별도 `concurrency` group으로 `submit`과 슬롯을 분리해뒀다.

## 새 모듈 추가 절차

> ⚡ **`/new-module <layer> <ModuleName>`** 스킬이 아래를 자동화한다 (의존성 추론 포함). 수동 시 아래 순서대로.

1. **레지스트리 먼저**: `Plugins/DependencyPlugin/ProjectDescriptionHelpers/ModuleType.swift`의 해당 enum(`DomainModule`/`DataModule`/...)에 case 추가. (단일 진실 소스)
2. **Project.swift**: `Projects/<Layer>/<Module>/Project.swift`를 템플릿(`Project.create<Layer>Module(...)`)으로 작성, `internalDependencies` 선언.
3. **`tuist generate`** 로 프로젝트 재생성.
4. 코드 작성은 해당 레이어 가이드(`Projects/<Layer>/CLAUDE.md`) 준수.
5. **모듈 가이드 작성**: `docs/MODULE_GUIDE_TEMPLATE.md`를 복사해 `Projects/<Layer>/<Module>/CLAUDE.md` 생성 (함정·시나리오 중심).
6. 테스트 작성 (Domain은 필수). `Project.swift`에 `.tests`를 선언하면 CI가 자동 인식한다.

## 자주 쓰는 명령

```bash
mise install        # Tuist 설치
tuist install       # 의존성 설치
tuist generate      # 프로젝트 생성
```

## 문서 유지

- 코드와 문서가 다르면 **코드가 진실** — 가장 가까운 가이드(`CLAUDE.md`)를 즉시 고친다.
- 작업 중(코드 변경 포함) 함정을 발견하면 `/learn`을 기다리지 말고 **스스로** 해당 문서의 "주의사항" 절에 누적한다(`/learn`은 수동 트리거).
