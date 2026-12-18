# ArchLint — WSS 아키텍처 검사기 (A2)

리뷰어 눈이 새고 코드만 봐선 못 잡는 아키텍처 규칙을 **CI에서 자동으로 실패**시키는 자체 검사기.
`swift-syntax`로 소스를 AST 파싱하므로 **주석·문자열 속 토큰을 오탐하지 않는다**(grep 대비 핵심 강점).

> 앱에 링크되지 않는 **개발 도구**다. `swift-syntax`는 Swift.org 공식 프로젝트라
> "외부 의존성 없음" 원칙(앱 런타임)과 무관하다. Tuist 그래프 밖의 독립 SwiftPM 패키지라
> 에디터(Xcode 인덱서)가 `No such module` 가짜 경고를 낼 수 있으나 `swift build`는 정상이다.

## 구조

- `Sources/ArchLintCore/` — 아키텍처 규칙 13개 + 테스트 명세 규칙 14개(`Test*Rule`, #293) + 스캔/파싱 로직(라이브러리)
- `Sources/ArchLint/` — 얇은 실행 파일(`main.swift` → `runArchLint(...)` 호출)
- `Sources/MutationCore/` + `Sources/Mutate/` — 뮤테이션 도구(#293, 아래 "테스트 명세 규칙" 참고)
- `Tests/ArchLintCoreTests/`·`Tests/MutationCoreTests/` — 규칙·도구 자체 테스트

로직을 라이브러리로 뺀 이유: SwiftPM에서 **실행 타깃은 테스트가 import 못 하기** 때문(규칙을 테스트하려면 필수).

## 실행

```bash
swift run  --package-path Tooling/ArchLint ArchLint .   # 검사 실행 (인자: 레포 루트, 기본 ".")
swift test --package-path Tooling/ArchLint              # 규칙 자체 테스트 (회귀 그물)
ARCHLINT_DEBUG=1 swift run ...                          # 스캔·매칭 진단을 stderr로
swift run  --package-path Tooling/ArchLint ArchLint --write-test-specs .   # 테스트 목록 파일(TEST_SPEC.md) 갱신
swift run  --package-path Tooling/ArchLint Mutate AuthDomain              # 뮤테이션(로컬·수동, tuist generate 후)
swift run  --package-path Tooling/ArchLint Mutate AuthDomain --changed-since   # origin/develop 이후 바뀐 소스에만(기준은 --changed-since=<ref>)
```

`<root>/Projects` 아래 모든 `.swift`를 파싱해 규칙을 적용한다.
**error가 하나라도 있으면 종료코드 1**(게이트 실패), warning만 있으면 0.
CI(`GITHUB_ACTIONS=true`)에서는 `::error`/`::warning` 주석도 emit 해 위반이 PR diff에 인라인으로 붙는다.

## 심각도 — error vs warning (중요)

문법이 곧 위반인 규칙만 **error(하드 게이트)** 로 둔다. 문법이 위반의 *프록시*일 뿐인 규칙은
**warning(리포트만)** 으로 둔다 — 정당한 코드를 오탐해 멀쩡한 PR을 막지 않기 위해서.
(warning으로 수집하다 프록시 정확도가 실전에서 검증되면 error로 승격 — A4 철학.)

| 규칙 | id | 심각도 | 대상 | 내용 |
|---|---|---|---|---|
| ① VM 계약 | `vm-contract` | **error** | `Projects/{Feature,UI}/**/Sources` | `ObservableObject` 채택·`@Published`·`@StateObject`·`@ObservedObject`·`@EnvironmentObject` 금지. 문법==의미라 예외 없음. |
| ②-포지티브 VM 상태 | `vm-observable-state` | **error** | `Projects/{Feature,UI}/**/Sources` | `*ViewModel`은 `@Observable` + `private(set) var state` 필수(①의 짝 — "있어야 하는 것"). `*ViewModel` 네이밍 기준. |
| ③ 의존성 방향 | `dependency-direction` | **error** | `Projects/**/Project.swift` | 모듈이 선언한 internalDependencies의 레이어 방향 강제(App→Feature→(UI/Domain)←Data→Core). `ui→domain`은 허용. 매니페스트 선언이라 명확한 위반. |
| ⑤ Service 분기 | `service-no-branch` | warning | `Projects/Data/**/*Service*` (Sources) | `if`/`switch`/삼항(`?:`) 금지(매핑 leak 방지). `guard`·에러 전파는 제외. 분기≠항상 leak이라 프록시. |
| ⑦ Service 쿼리 조립 | `service-no-query-build` | warning | `Projects/Data/**/*Service*` (Sources) | `XxxQuery(...)` 생성자 호출 금지 — 완성 Query를 Input으로 받게 강제해 매핑 leak을 문법적으로 예방. `*Query` 네이밍 휴리스틱이라 프록시. |
| ⑧ VM 네이밍(역방향) | `vm-naming-reverse` | **error** | `Projects/{Feature,UI}/**/Sources` | `@Observable` class는 이름이 `*ViewModel`이어야 한다(②의 역방향 — "@Observable ⇔ ViewModel"을 닫는다). `@Observable`는 class 전용 매크로라 예외 없음. |
| ⑨ UseCase 네이밍 | `usecase-naming` | **error** | `Projects/Domain/**/Sources/UseCase` | 폴더의 **protocol**은 이름이 `*UseCase`. 곁에 사는 `Default*` 구현·반환 Entity(`HomeData` 등)는 대상이 아니라 protocol만 본다. |
| ⑩ Repository 네이밍 | `repository-naming` | **error** | `Projects/Domain/**/Sources/Repository` | 폴더의 **protocol**은 이름이 `*Repository`. 곁 enum(`AuthError`·`ProfileTarget`)은 대상이 아니라 protocol만 본다. |
| ⑪ Factory 존재성 | `factory-existence` | **error** | `Projects/Data/<Module>` (모듈 단위) | 각 Data 모듈은 조립 진입점 `public *DataFactory`를 노출한다. BaseData(공용 토대)는 제외. 파일이 아니라 모듈 전체를 봐야 해 `ModuleRule`로 둔다. |
| ⑫ Factory 배타성 | `factory-exclusivity` | **error** | `Projects/Data/<Module>` (모듈 단위) | ⑪의 짝 — Data 모듈의 top-level public은 `*DataFactory` **하나뿐**이어야 한다(Repository·Service·Mapper·DTO·Logger 등 나머지는 internal). "상위 레이어는 Factory만 안다"를 조인다. 타입 내부 멤버 public은 바깥이 internal이면 무해라 top-level만 본다. BaseData 제외. |
| ⑬ Feature Factory 배타성 | `feature-exclusivity` | **error** | `Projects/Feature/<Module>` (모듈 단위) | ⑫를 Feature로 옮김 — Feature 모듈의 top-level public은 `*FeatureFactory`만(⑫의 `*DataFactory`와 대칭 · View·VM·상태는 internal, Factory는 `some View` 반환). Data와 달리 **조립 seam 예외**: `Sources/Navigation/`의 **계약 타입(typealias·protocol + `*Route` enum, #253)만** 허용(App이 Feature 간 직접 의존 없이 콘텐츠 주입/화면 전환 의도 수신 — 같은 폴더라도 구체 View/VM·Route 아닌 enum은 위반). 판정 로직은 ⑫와 `publicTopLevelOffense` 공유(접미사만 `Factory`). `extension`은 외부 public 타입에 public 멤버를 붙일 때만 노출로 본다(로컬 internal 타입 확장은 제외). |
| ⑭ Feature 라우트 콜백 | `feature-route-callback` | warning | `Projects/{Feature}/**/Sources` | Feature **public 함수**(사실상 Factory 진입점 — ⑬이 그 외 public을 막음)의 `on…Tapped:`/`on…Selected:` 클로저 파라미터 금지 — 화면 전환 의도는 모듈 `*Route` enum + `onRoute:` 하나로(#253, 정본 `NovelDetailFeature/Sources/Navigation/NovelDetailRoute.swift`). 네이밍 관행 기반 프록시라 warning(비-라우팅 콜백 `onSubmitted`/`onSaved` 등 과거형 네이밍은 정상적으로 안 걸림). internal 서브뷰의 로컬 콜백은 대상 아님. |
| ⑮ 공용 에러 고정 | `repository-error-frozen` | **error** | `Projects/Domain/**/Sources`의 `enum RepositoryError` | 케이스 목록이 규칙 코드의 허용 목록(`RepositoryErrorFrozenRule.allowedCases`)과 정확히 같아야 한다 — 추가도 삭제도 위반(#321). 기능 전용 실패 이유는 그 기능 도메인의 전용 에러(`SubmitFeedError`·`ReportError` 모양: 기능 케이스 + `.repository(RepositoryError)`)로. 정말 공용 케이스가 필요하면 허용 목록을 고쳐 PR diff로 리뷰받는다. 선언 위치를 옮겨도 Domain `Sources` 안이면 계속 검사. |

## 테스트 명세 규칙 (#293)

"AI가 코드를 쓰고, 사람은 테스트를 보고 믿는다"를 위한 규칙. 사람이 테스트 이름(목록)과 본문만 읽고
믿을 수 있도록, 테스트가 **읽히고 · 규칙이 사는 곳을 직접 시험하고 · 버그면 실패하고 · 리팩터링엔 안 깨지고 ·
늘 같은지**를 검사한다. **`TestSpecScope.modules`에 든 모듈에만** 적용한다 — 재작성을 마친 모듈만 넣는다.

| id | 심각도 | 내용 |
|---|---|---|
| `test-name` | error | `@Suite`(한국어 이름) 안의 `@Test("~다")` 한국어 문장. 코드 식별자·`/`·모호어(성공적으로 등)·중복 금지 |
| `test-assert` | error | `#expect` 필수(`#require`만 ❌), `!= nil` 금지 |
| `test-name-number` | error | 이름의 숫자가 본문·arguments에 있어야 함. 숫자가 넣는 값이 아니라 단위를 말하면("0.5점 단위") allow 주석으로 뺀다 |
| `test-aaa` | error | 빈 줄로 준비/실행/확인 ≤3구역, 확인(`#expect`·`#require`)은 마지막 구역에만, `// Given` 라벨·for·if·switch·guard·삼항 금지 |
| `test-aaa-act` | warning | 실행 구역이 2문장 이상 — 설계 점검을 사람에게 묻는다 |
| `test-body-length` | warning | 본문 15줄 초과 |
| `test-arguments` | error | `arguments:` 배열은 항목마다 줄바꿈, 리터럴 항목엔 이유 주석(enum case는 면제) |
| `test-determinism` | error | `Date()`·`Date.now`·`Calendar/TimeZone/Locale.current`·`UUID()`·`.random`·`static var` 금지 |
| `test-result-only` | error | `@testable import` 금지, Entity 테스트(`Tests/Entity/`)에 Mock 금지 |
| `test-double-query` | error | `Testing/` 가짜 객체의 조회 메서드(`fetch…`·`load…`·`search…`)가 호출을 기록하면 위반(조회는 Stub, 명령만 Mock) |
| `test-passthrough` | error(모듈) | 저장소 호출을 넘기기만 하는 `Default…UseCase`를 테스트하면 위반. 결과를 거르거나 바꾸면(클로저·이어 부르기) 넘기기가 아니다 |
| `test-required` | error(모듈) | 분기·throw가 있는 타입이 테스트에 한 번도 안 나오면 위반 |
| `test-error-case` | error(모듈) | 에러 enum의 case마다 `#expect(throws: …case)` 필요(타입만 적으면 안 셈). 폴더·이름과 상관없이 찾고, 저장소 에러(`RepositoryError`·`Sources/Repository/`)는 대상이 아니다 |
| `test-source-constant` | error(모듈) | 테스트가 소스 `static let` 상수를 쓰면 위반 — 명세 값을 직접 쓴다 |
| `test-spec-file` | error | 모듈 루트 `TEST_SPEC.md`가 테스트와 다르면 위반(`--write-test-specs`로 갱신). 하위 `@Suite`는 부모 아래 한 단계 내린 제목으로 적는다 |

- **예외**: 위반 줄이나 바로 윗줄에 `// archlint:allow <id> — 이유`. **이유가 없으면 무시**된다(사람이 리뷰할 근거).
  `test-`로 시작하는 테스트 명세 규칙에만 통한다 — 위 아키텍처 규칙은 주석으로 끄지 못한다.
  이 주석은 PR에서 사람이 확인할 목록이다.
- **뮤테이션 도구(`Mutate`)**: 모듈 Sources에 버그를 하나씩 심어(연산자 뒤집기·`!` 삭제·true↔false·정수+1·문장 삭제)
  그 모듈 테스트를 돌리고, **살아남은 버그**(테스트가 못 잡음)를 보고한다. 넘기기만 하는 UseCase는 뺀다.
  소스를 직접 고쳤다 되돌리므로 Sources가 깨끗할 때만 시작한다. Ctrl-C·kill(-9 제외)·터미널 닫기·실행 실패로 끝나도 돌던 xcodebuild를 멈추고 시작할 때 읽어 둔 원본으로 되돌린다.
  버그 하나가 5분을 넘기면(무한 루프) 끊고 "잡힘(시간 초과)"로 센다.
  DerivedData를 Xcode와 나눠 임시 폴더(`$TMPDIR/wss-mutation-derived-data`)에 둔다 — 동시 빌드 충돌과 레포 안 빌드 폴더를 피한다. 로컬·수동 실행.
  `--changed-since[=<ref>]`(기본 `origin/develop`)는 갈라진 지점 이후 바뀐 소스(작업 폴더·추적 안 된 파일 포함)에만 심어 시간을 줄인다.
  모듈의 `Tests/`·`Testing/`이 바뀌었으면 모듈 전체에 심는다 — 테스트가 약해지면 손대지 않은 소스의 버그도 새로 살아남기 때문(`ChangedScope`).

## 규칙 추가하기

1. `Sources/ArchLintCore/`에 `Rule` 채택 struct + `SyntaxVisitor` 서브클래스를 만든다
   (`VMContractRule.swift` 참고). `applies(to:)`로 경로 스코프를, `check(...)`로 위반을 낸다.
2. `Linter.swift`의 `allRules` 배열에 등록한다.
3. **함정 — 삼항은 `TernaryExprSyntax`가 아니다**: 연산자 폴딩 전 raw 트리에선 삼항이
   `SequenceExpr` 안의 **`UnresolvedTernaryExprSyntax`** 로 나타난다. 폴딩을 돌리지 않으므로
   `visit(UnresolvedTernaryExprSyntax)`를 잡아야 한다(`if`/`switch`는 구문 단위라 정상). `ServiceBranchRule` 참고.
4. **`Tests/ArchLintCoreTests`에 테스트를 추가한다** — 소스 문자열에 규칙을 돌려 위반을 단언한다
   (error/warning 경로 + 오탐 없음 둘 다). 레포가 이미 초록이라 **위반 경로는 이 테스트로만 검증된다** →
   규칙을 나중에 건드려 감지가 깨지면 `swift test`가 잡는다(회귀 그물).

### 모듈 단위 규칙(`ModuleRule`)

"이 파일에 X가 있으면 안 된다"가 아니라 **"이 모듈에 X가 있어야 한다"** 같은 집계 조건은
파일 단위 `Rule`로 표현할 수 없다. 그럴 땐 `ModuleRule`을 채택하고 `allModuleRules`에 등록한다.
드라이버는 **Project.swift를 가진 정식 모듈만** 골라(유령 폴더 자동 제외) 모듈별로 `check(moduleName:files:)`를
부른다 — `files`는 그 모듈에서 규칙의 `applies`를 통과한 파일들. 테스트는 `lintModule(sources:moduleName:rule:)`로
여러 소스를 한 모듈로 묶어 돌린다(`FactoryExistenceRule` 참고).

## CI

`.github/workflows/test.yml`의 `arch-lint` job(`name: Architecture Rules`)이 PR마다 ubuntu +
공식 `swift:6.3.3` 컨테이너에서 돈다(Xcode 불필요). job은 **먼저 `swift test`로 규칙 자체를 검증**한 뒤
`swift run`으로 레포를 검사한다(규칙이 깨졌으면 레포 검사 전에 먼저 빨간불). 이 **job 이름을 develop
보호의 필수 통과 체크**로 건다 — 단일 job이라 test 매트릭스의 `All Tests Passed` 같은 gate 래퍼가 필요 없다.
단, 필수 체크로 켜는 건 **develop이 초록인 걸 확인한 뒤**(그전엔 모든 PR이 막힌다).
