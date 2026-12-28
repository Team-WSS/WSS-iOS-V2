# CLAUDE.md — WSS-iOS-V2 작업 허브

웹소소(WSS) 앱의 차세대 iOS 클라이언트. **Tuist 멀티 모듈 + Clean Architecture**.

이 파일은 항상 로드되는 **진입점**이다. 세부 규칙은 여기 담지 않고, 아래 "문서 자동 로딩" 방식으로
**작업 중인 위치에 해당하는 문서만** 컨텍스트에 들어오게 설계했다.

> **언어**: 사용자와의 모든 소통(설명·답변·커밋 메시지·문서)은 **한국어**로 한다. 코드 식별자·기술 용어는 원문 그대로 둔다.

---

## 🚨 작업 전 반드시 알 것 (Non-negotiables)

1. **의존성은 단방향**: `App → Feature → (UI / Domain) ← Data → Core`
   - Domain은 상위 레이어도, 구현체(Data)도 import 하지 않는다. Data가 Domain 프로토콜을 구현한다.
   - arch-lint `dependency-direction`이 각 `Project.swift`의 의존 선언으로 이 방향을 CI에서 강제한다(→ `Tooling/ArchLint`). 단 `ui→domain`은 허용(WSSComponent가 도메인 타입 렌더).
2. **비동기·상태 모델은 레이어마다 다르다**
   - Domain / Data: **Swift Concurrency** (`async/await`, `throws(RepositoryError)`)
   - UI / Feature: **SwiftUI Observation** — ViewModel은 `@Observable`, 상태는 단일 `private(set) var state`로 노출(View는 `@State`로 보유). `ObservableObject`/`@Published`/`@StateObject` ❌ (arch-lint가 CI에서 강제 → `Tooling/ArchLint`).
3. **모듈 레지스트리의 단일 진실 소스**는 코드다 →
   [`Plugins/DependencyPlugin/ProjectDescriptionHelpers/ModuleType.swift`](Plugins/DependencyPlugin/ProjectDescriptionHelpers/ModuleType.swift)
   문서/디스크보다 이 파일이 우선. 새 모듈은 여기 먼저 등록한다.
   - **유령 폴더 주의**: 디스크엔 레지스트리에 없는 폴더(rename·브랜치 전환이 남긴 gitignore된 `.xcodeproj`/`Derived` 잔재)가 남을 수 있다. **레포에 없고 삭제해도 재발**하니 청소 대상이 아니다. **모듈 목록을 `ls`로 추론하지 말고 ModuleType.swift로만 판단**한다(정식은 `XxxDomain`/`XxxData` 형태만).
4. **판단하는 코드는 테스트 필수**(현재 Domain 레이어 한정). 분기·검증·계산이 있는 Entity·정책·UseCase는 **테스트 없이 머지하지 않는다.** 저장소 호출을 넘기기만 하는 UseCase는 테스트하지 않는다.
   테스트는 "읽히는 기능 명세"로 작성하고 ArchLint 테스트 규칙(아직 일부 모듈만 — TESTING.md "적용 범위")·뮤테이션 도구로 검증한다 → 작성 전 [docs/TESTING.md](docs/TESTING.md) 필독. 모듈이 `Project.swift`에 `.tests` 타깃을 선언하면(레이어 무관) develop 대상 PR마다 CI가 자동으로 그 모듈 테스트를 돌린다.
5. **외부 의존성 없음 원칙** — 서드파티 라이브러리를 함부로 추가하지 않는다.
   (예외: `fastlane`(`Gemfile`) — 앱 바이너리에 링크되는 게 아니라 서명·아카이브·배포를 자동화하는
   빌드 툴링(Ruby gem)이라 이 원칙이 겨냥하는 "앱 런타임 의존성"과 다른 범주. #231에서 의도적으로
   도입, `docs/FASTLANE_ONBOARDING.md`·`docs/WORKFLOW.md`의 "배포" 절 참고.)
   - (예외: `FirebaseMessaging`(SPM) — fastlane과 달리 **앱 런타임 의존성**이지만, FCM 푸시 수신은
     Firebase SDK 없이는 불가하고 서버가 이미 FCM으로 발송한다(V1도 동일 SDK 사용). #243에서 사용자
     승인 하에 도입, **App 레이어에만 격리**(→ `Projects/App/CLAUDE.md` 푸시 배선). `FirebaseMessaging`
     하나만 링크(Analytics 등 제외). 이 도입이 Tuist 4.29.1→4.206.0 업그레이드를 부른 이유이기도 하다(`.mise.toml`).)
   - (예외: `AmplitudeSwift`·`Clarity`(SPM) — 애널리틱스(이벤트 트래킹·세션 리플레이)는 서드파티
     SDK 없이는 불가. #249에서 사용자 승인 하에 도입, **App 레이어에만 격리**(→
     `Projects/Core/Analytics/CLAUDE.md`의 `AnalyticsTracker` 프로토콜 + `Projects/App/Sources/Analytics/
     AmplitudeEventTracker.swift`). **Release 스킴에서만 초기화**한다 — Debug 이벤트가 운영 데이터와
     섞이면 안 돼 `Config_Debug.xcconfig`엔 API 키 자체를 안 둔다(`AppDependencies`/`WSSIOSV2App`이
     `#if RELEASE`로 가드).)
   - (예외: `GoogleMobileAds`(SPM) — AdMob 광고는 Google SDK 없이는 불가. #367에서 사용자 승인 하에
     도입, **App 레이어에만 격리**(→ `Projects/App/CLAUDE.md` 광고 배선).)
6. **작업 방식**: 브랜치 `Type/#이슈` (예: `Docs/#130`), 커밋 `[Type] #이슈 - 한글 설명`, 머지는 PR 경유(브랜치 보호). → [docs/WORKFLOW.md](docs/WORKFLOW.md)

---

## 🔁 작업 흐름 — 스킬 체인 (전환점마다 능동 제안)

한 작업 사이클은 아래 스킬 체인을 탄다. **각 전환점에서 다음 스킬을 먼저 능동적으로 제안**한다 —
사용자가 매번 스킬을 떠올리게 두지 말 것. **제안만 한다(자동 실행 ❌)**: 외부 비가역 작업(이슈
생성·push·PR·force-push)은 각 스킬의 승인 게이트가 이미 막으므로, 메인은 "다음 단계로 넘어갈까요?"를
띄울 뿐이다. 사용자가 거절하거나 다른 흐름을 원하면 강요하지 않는다.

| 전환점 | 제안할 스킬 | 제안 문구(톤) |
|---|---|---|
| 새 작업을 시작할 때 | `new-issue` | "이슈·브랜치부터 딸까요?" |
| *(Feature 작업이면)* 이슈·브랜치를 딴 직후 | `new-feature` | "화면 구현 시작할까요?" |
| 구현/작업이 끝나갈 때 | `make-PR` | "마무리 단계 같은데 PR 올릴까요?" |
| PR 생성 후 머지 준비가 되면 | `ready-merge` | "develop에 rebase하고 PR 갱신할까요?" |

- `new-feature`는 **Feature 작업에만** 끼운다. 비-Feature 작업은 `new-issue` → (작업) → `make-PR` → `ready-merge`.
- 이미 그 단계가 끝났거나 사용자가 명시적으로 다른 길을 택했으면 다시 제안하지 않는다.
- 각 스킬의 절차·책임 경계는 해당 `.claude/skills/<name>/SKILL.md`가 단일 진실 소스다(여기 복제 ❌).
  GitHub 위키(`Skill-*`·`Agent-*`)와 Discord 스킬 포럼 글은 머지 시 자동 생성되는 **사본**이라 거기서 고쳐도 원본엔 반영되지 않는다(위키는 덮어써진다) — 수정은 원본 파일에서 PR로(→ `docs/WORKFLOW.md` "스킬 아카이브" 절).
  **새 스킬을 만들면 frontmatter `metadata`에 `category`(분류)를 꼭 적는다** — Discord 포럼 태그와 위키 분류가 이 값으로 정해지고, 빠지면 "기타"로 간다(분류 목록은 `.github/skill-archive.json`).

---

## 📂 문서 자동 로딩 (컨텍스트 관리의 핵심)

문서는 **작업하는 디렉토리에 co-locate** 되어 있다. 어떤 파일을 열면 그 경로의
상위 `CLAUDE.md`들이 자동으로 함께 로드된다 → **필요한 문서만 정확히** 읽힌다.

```
CLAUDE.md                              ← 항상 (이 파일)
Projects/<Layer>/CLAUDE.md             ← 그 레이어 작업 시 자동 (레이어 코드 규칙)
Projects/<Layer>/<Module>/CLAUDE.md    ← 그 모듈 작업 시 자동 (모듈 시나리오·함정)
```

예: `Projects/Domain/NovelDomain/Sources/...`를 만지면 →
이 허브 + `Projects/Domain/CLAUDE.md` + `Projects/Domain/NovelDomain/CLAUDE.md` 가 함께 로드된다.

**→ 다른 레이어/모듈 문서를 일부러 찾아 읽지 말 것.** 작업 위치가 필요한 문서를 알아서 가져온다.

### 필요할 때 찾아 읽는 공통 문서 (자동 로드 X)
| 문서 | 언제 |
|---|---|
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | 전체 구조·의존성·데이터 흐름 |
| [docs/GLOSSARY.md](docs/GLOSSARY.md) | 제품 용어 ↔ 코드 타입 (작업 시작 시 권장) |
| [docs/CONVENTIONS.md](docs/CONVENTIONS.md) | 네이밍·import 순서·주석·접근제어·비동기·에러 규약 |
| [docs/TESTING.md](docs/TESTING.md) | 테스트 작성/수정 전 (필수) |
| [docs/WORKFLOW.md](docs/WORKFLOW.md) | 브랜치·커밋·PR·새 모듈 추가·CI·스킬 아카이브(Discord·위키) |
| [docs/FASTLANE_ONBOARDING.md](docs/FASTLANE_ONBOARDING.md) | 신규 팀원 실기기 서명 셋업·새 기기 추가 |
| [docs/DEFINITION_OF_DONE.md](docs/DEFINITION_OF_DONE.md) | 작업 완료 직전 자가 점검 |
| [docs/TODO.md](docs/TODO.md) | **범위 밖이라 미룬 것**을 적거나 꺼낼 때 (그 PR에서 못 고친 결함·부활 대기 코드) |
| [docs/PENDING_DECISIONS.md](docs/PENDING_DECISIONS.md) | **판정이 열려 있는 결정 전부**를 모아둔 곳 — 개발 단독으로 못 닫는 것(백엔드·기획·디자인 확정 필요) + 개발이 실측 뒤 정하기로 미룬 것 |
| `Projects/Feature/<Module>/V1_BEHAVIOR_CONTRACT.md` | **Feature 화면을 고칠 때** — 운영 중 V1이 그 화면에서 무엇을 했고 V2가 유지/개선/삭제했는지의 **parity 판정 기록**(모듈마다 1개, 자동 로드 ❌). V2 화면의 정본은 여전히 모듈 `CLAUDE.md`의 `## 화면 동작 계약` 절 |

### 레이어 가이드 위치
| 레이어 | 가이드 |
|---|---|
| App | [Projects/App/CLAUDE.md](Projects/App/CLAUDE.md) |
| UI | [Projects/UI/CLAUDE.md](Projects/UI/CLAUDE.md) |
| Domain | [Projects/Domain/CLAUDE.md](Projects/Domain/CLAUDE.md) |
| Data | [Projects/Data/CLAUDE.md](Projects/Data/CLAUDE.md) |
| Core | [Projects/Core/CLAUDE.md](Projects/Core/CLAUDE.md) |
| Feature | [Projects/Feature/CLAUDE.md](Projects/Feature/CLAUDE.md) |

---

## ✍️ 문서 작성·유지 규칙

- **새 모듈 가이드**: [docs/MODULE_GUIDE_TEMPLATE.md](docs/MODULE_GUIDE_TEMPLATE.md)를 복사해
  `Projects/<레이어>/<모듈>/CLAUDE.md`로 만든다.
- **무엇을 적나**: 코드/디렉토리만 봐도 아는 것(구성요소 나열)은 적지 않는다.
  **코드만 봐선 모르는 것**(핵심 시나리오, 숨은 의존, 함정, 이유)만 적는다. 함정 없으면 짧아도 된다.
- 코드와 문서가 다르면 **코드가 진실** — 발견 즉시 가장 가까운 `CLAUDE.md`를 고친다.
- **작업 중(특히 코드를 바꾸다) 함정·숨은 의존·예외를 발견하면, `/learn` 호출을 기다리지 말고 그 자리에서 스스로** 가장 가까운 `CLAUDE.md`의 "주의사항 (작업 중 발견 시 누적)" 절에 한 줄 누적한다 — "코드만 봐선 모르는 것"만(자명한 나열은 노이즈). `/learn`은 같은 일을 명시적으로 부르는 수동 트리거일 뿐이다.
  - 이 선제 기록은 **Stop 훅(`.claude/scripts/caution-check.sh`)으로도 강제**된다 — 모듈 코드(`Sources/**.swift`)를 바꿨는데 그 모듈 `CLAUDE.md`를 안 건드린 채 턴을 끝내려 하면 점검하라고 한 번 되돌린다(같은 변경엔 1회). 적을 게 없으면 그 결론만 밝히면 통과한다.
- **문서 정합성 유지는 2-track**(자동 아님 — 프로세스로 강제):
  - **per-PR(좁게)**: PR마다 `make-PR` 2단계가 *이번 diff*로 stale해진 에이전트 문서만 메인이 판정·갱신한다.
    대상은 `CLAUDE.md` + `docs/*` + `Projects/Feature/Docs/*` + `.claude/agents/*` + `README.md`(모듈 현황).
  - **주기/온디맨드(넓게)**: `/claude-md-management:claude-md-improver`로 전 문서를 전수 감사해 **안 건드린 파일의 느린 drift**를 잡는다.
    매 PR이 아니라 릴리즈 전·정기적으로 **사람이 호출**한다. 짧은 문서는 이 레포 철학상 결함이 아니므로 플러그인 점수는 참고용.

---

## 🛠 자주 쓰는 명령

```bash
mise install        # Tuist 설치
tuist install       # 의존성 설치
tuist generate      # 프로젝트 생성
Scripts/patch-spm-deployment-target.sh  # ⚠️ generate 직후 매번 — SPM 리소스 번들 타깃의
                    # 낡은 deployment target(13.1)을 패치. 안 돌리면 Xcode 26.6+ IDE 빌드가
                    # 하드 에러로 깨진다(CLI 빌드는 통과해서 착각하기 쉬움). 이유는 스크립트 주석 참고.
```

빌드·테스트·UI 검증은 **XcodeBuildMCP 주력**(시뮬레이터 빌드/실행·`test_sim`·`tap`/`type`).
도구 셋업(팀 공유 `.mcp.json`)·표준 명령·함정은 → [docs/BUILD_AND_TEST.md](docs/BUILD_AND_TEST.md).
