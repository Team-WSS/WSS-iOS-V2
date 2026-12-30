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

## 테스트 (필수)

- 새 **Domain** 코드 중 판단하는 코드(분기·검증·계산이 있는 Entity·정책·UseCase)는 **테스트 없이 머지 금지**. 넘기기만 하는 UseCase는 테스트하지 않는다.
- 작업 순서(목록 합의 → 작성 → ArchLint·`TEST_SPEC.md` → 뮤테이션)와 이유는 [docs/TESTING.md](TESTING.md) (테스트=읽히는 명세).
- **테스트 없이 머지 금지 의무는 Domain 한정**. 단 Data·Feature에도 테스트가 있으면 CI가 함께 돌려 지킨다.

## CI

- 워크플로: `.github/workflows/test.yml` (`Run Tests`).
- 트리거: **develop 또는 main 대상 PR을 올리면 자동 실행**. `/domain-test` 댓글·수동 `workflow_dispatch`는 재실행용.
- `Project.swift`가 `.tests` 타깃을 선언한 **정식 모듈(Domain·Data·Feature)** 을 자동 스캔해 모듈별 병렬 테스트.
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
