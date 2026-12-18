# 네이밍 · 코드 스타일 · 에러 규약

레이어 공통 규약. 레이어별 세부는 각 `Projects/<Layer>/CLAUDE.md` 참고.

## 네이밍

### 타입 접두/접미
| 패턴 | 의미 | 예 |
|---|---|---|
| `Xxx` (protocol) | 계약 | `NovelRepository`, `NovelService`, `LoadNovelUseCase` |
| `DefaultXxx` | 기본 구현체 | `DefaultNovelRepository`, `DefaultLoadNovelUseCase` |
| `MockXxx` | 테스트용 Mock | `MockNovelRepository` |
| `XxxRepository` | 데이터 접근 계약(Domain)/구현(Data) | |
| `XxxService` | 네트워크 호출 (Data) | `DefaultNovelService` |
| `XxxMapper` | DTO ↔ Entity 변환 (Data, `enum` + static) | `NovelMapper` |
| `XxxFactory` | 조립 진입점 (Data, `enum` + static) | `NovelDataFactory` |
| `XxxEndPoint`/`XxxEndpoint` | API 경로 정의 (Data) | `NovelEndPoint` |
| `XxxAction` | 로깅 액션 식별자 (Data) | `NovelAction` |
| `XxxResponse`/`XxxRequest`/`XxxQuery` | DTO (Data) | `SearchNovelsResponse` |
| `XxxDraft` | 작성/수정 입력 모델 (Domain) | `FeedDraft`, `CommentDraft` |

### 함수·기타
- UseCase 진입점은 `execute(...)`.
- 테스트 helper는 `make~` (`makeNovel`, `makeNovelInformation`).
- 식별자는 raw 타입 금지 → `BaseDomain`의 ID 래퍼 (`NovelID`, `UserID`, `FeedID`, `CommentID`...).
- 모듈명은 `ModuleType.swift`가 단일 진실 소스 (`XxxDomain`/`XxxData`, Core/UI는 suffix 없음).

## Import 순서

세 그룹, 그룹 사이 **빈 줄 1개**. 각 그룹 내부 규칙:

1. **Apple 프레임워크** — 알파벳순 (`Foundation`, `Observation`, `SwiftUI`…).
2. **외부 라이브러리** — 알파벳순. (현재 "외부 의존성 없음 원칙"이라 보통 비어 있음.)
3. **자체 모듈** — 레이어 순서 **Feature → Domain → Data → Core → UI**.
   각 레이어 안에서는 **Base 모듈 우선**(`BaseDomain`, `BaseData`), 그 뒤 알파벳순.

```swift
// Data Repository
import Foundation

import BaseDomain         // Domain (Base 우선)
import NovelDomain        // Domain
import BaseData           // Data (Base 우선)
import Networking         // Core
```
```swift
// Feature Factory/View
import SwiftUI

import BaseDomain         // Domain (Base 우선)
import NovelReviewDomain  // Domain
import Logger             // Core
import DesignSystem       // UI
import WSSComponent       // UI
```

## 접근제어

- 모듈의 **공개 표면은 최소화**한다. 조립 진입점 **Factory**(`enum` + static)와 그것이 노출하는 **계약(Protocol)·Entity·입력 모델(Draft)**만 `public`.
- **구현체는 internal**: `DefaultXxxRepository`·`DefaultXxxService`·`XxxView`/`XxxViewModel`·Mapper 등은 public일 필요 없다 — Factory가 프로토콜/`some View`로 감싸 반환한다.
  모범: `NovelReviewFactory`("모듈의 유일한 public 진입점", View/VM internal + opaque 반환).
- **예외(현실)**: App(DI)이 **직접 생성·주입**하는 타입은 public이 필요하다. 현재 UseCase 구현체(`DefaultLoadNovelUseCase` 등)는 App이 조립하므로 public 유지 — Domain에 조립 Factory가 생기기 전까지의 한시적 예외.

## 주석

- **코드를 읽어 알 수 있는 것(what)은 적지 않는다.** 코드만 봐선 모르는 **"왜"·정책·불변식·함정**만 남긴다. (root CLAUDE.md 문서 철학의 코드판.)
- 공개 API·계약·정책은 `///` doc comment, **한글**. 예: `ReadingPeriod` 불변식, `NovelReviewFactory` 진입점/주입 설명.
- 함정·주의는 인라인 `//`. 함정 없으면 주석이 없어도 된다.

## 비동기

레이어별 비동기/상태 모델(Domain/Data/Core = `async/await`, Feature = `@Observable`/`@State`, UI/App = 순수 SwiftUI)은
root `CLAUDE.md` Non-negotiable #2가 **정본**. 여기선 **throwing 규약만** 다룬다:

- Domain/Data의 throwing은 **typed throws** (`throws(RepositoryError)`, 기능 전용 실패가 있으면 그 기능 에러 — 아래 "기능 에러" 절).
- ⚠️ **`async let`·`withThrowingTaskGroup`은 typed throws를 `any Error`로 지운다** → `throws(RepositoryError)`
  함수 안에서 수확하면 컴파일이 깨진다. **병렬성을 포기하고 순차로 펴는 게 아니라** `do/catch`로 되돌린다
  (`catch let error as RepositoryError { throw error } catch { throw .unknown }`).
  기능 에러 함수(`throws(ReportError)` 등)에서 수확하면 기능 케이스는 그대로 다시 던지고 공용 실패만
  감싼다(`catch let error as ReportError { throw error } catch let error as RepositoryError { throw .repository(error) } catch { throw .repository(.unknown) }`).
  실제로 이걸 피하려다 홈 로드가 순차로 퇴행한 적이 있다 — 경위·대안 검토는
  [RecommendationDomain](../Projects/Domain/RecommendationDomain/CLAUDE.md)에 남겼다.

## 에러 처리 계약

### 타입과 책임
| 레이어 | 에러 타입 | 책임 |
|---|---|---|
| Core(Networking) | `NetworkingError` | 통신 실패 표현 (도메인 모름) |
| Data | (변환) | `NetworkingError`/`MappingError` → 도메인 에러로 **변환** |
| Domain | `RepositoryError`(공용) + 기능 에러(로그인 `AuthError`, 피드 저장 `SubmitFeedError`, 신고 `ReportError`, 타 유저 취향 `ProfileAccessError`, 타 유저 피드 `LoadUserFeedsError`) | 비즈니스 에러 계약 |

### 기능 에러 — `RepositoryError`는 고정 (#321)
- **`RepositoryError`에는 모든 저장소에 공통인 실패만 둔다**: `networkUnavailable`, `authenticationRequired`,
  `serverUnavailable`, `invalidData`, `notFound`, `forbidden`, `unknown`. 케이스를 더하거나 빼면 ArchLint
  `repository-error-frozen`(error, `Architecture Rules` 필수 체크)이 실패한다. 정말 공용 케이스가 필요하면 규칙의
  허용 목록(`RepositoryErrorFrozenRule.allowedCases`)을 고쳐 PR diff로 리뷰받는다.
- **기능 하나에만 있는 실패 이유는 그 기능 도메인에 전용 에러를 만든다.** 모양은 기능 케이스 + `.repository(RepositoryError)`
  (`SubmitFeedError` 정본) — 공용 실패를 감싸 넘겨 세션 만료·네트워크 같은 공용 처리를 그대로 타게 한다.
  같은 의미의 실패가 두 도메인에 있으면 도메인 의존을 만들지 말고 각자 둔다(`ProfileAccessError`·`LoadUserFeedsError`).
- ⚠️ **받는 쪽은 `.repository(let error)`를 풀어서 공용 처리에 넘긴다.** 화면이 `error as? RepositoryError`로
  인증 만료·실패 문구를 가르는 곳에 기능 에러를 그대로 넘기면 캐스트가 조용히 실패한다(로그인 유도 누락·`.unknown` 문구).
  `async let` 묶음처럼 `any Error`로 받는 곳은 특히 주의(`MypageViewModel.repositoryError(from:)` 사례).
- `AuthError`는 이 모양 이전부터 있던 예외다(공용 실패도 자체 케이스로 다시 정의) — 새 기능 에러는 따라 하지 말 것.

### 변환표 (Data 레이어가 수행)
**일반** — `NetworkingError.toRepositoryError()` (BaseData):
| 원인 | 결과 |
|---|---|
| 401 | `.authenticationRequired` |
| 403 | `.forbidden` |
| 404 | `.notFound` |
| 5xx | `.serverUnavailable` |
| 그 밖의 상태 코드 | `.unknown` |
| decoding·requestEncodingFailed | `.invalidData` |
| invalidURL | `.unknown` |
| requiresReauthentication | `.authenticationRequired` |
| unknown(`URLError` 오프라인: `notConnectedToInternet`·`networkConnectionLost`) | `.networkUnavailable` |
| unknown(그 밖의 통신 실패: 타임아웃·DNS·취소 등) | `.unknown` |
| `MappingError` | `.invalidData` |
| 그 외 | `.unknown` |

**로그인 전용** — `NetworkingError.toAuthError()` (AuthData):
| 원인 | 결과 |
|---|---|
| 4xx | `.invalidCredential` |
| 5xx | `.providerUnavailable` |
| decoding | `.invalidData` |
| invalidURL/requiresReauthentication | `.unknown` |
| unknown | `.networkUnavailable` |

### Repository 구현 규칙
- 모든 `catch` 분기에서 `logger`로 기록 후 변환된 에러를 throw.
- 패턴: `catch NetworkingError → toRepositoryError()`, `catch MappingError → .invalidData`, `catch → .unknown`.
  기능 에러를 던지는 메서드면 기능 전용 코드만 기능 케이스로 바꾸고, 나머지는 같은 변환 결과를 `.repository(...)`로 감싼다(위 "기능 에러" 절).

## 주의사항 (작업 중 발견 시 누적)

- `EndPoint`/`Endpoint` 표기가 모듈마다 섞여 있음 (`NovelEndPoint` vs `AuthEndpoint`). 새 코드는 기존 모듈 표기를 따르되 신규는 `Endpoint` 권장.
- **위 "일반" 변환표는 HTTP 상태 코드 기준이다.** 서버가 상태 코드가 아니라 응답 바디의 비즈니스 코드(`ErrorResponse.code`, 예: 비공개 프로필의 `"USER-015"`)로만 구분해주는 에러는 이 표로 못 잡는다. 이런 에러는 공용 `toRepositoryError()`를 고치지 않고, **그 코드를 실제로 받는 Repository 메서드 안에서만 개별로** `body?.code == "..."`를 확인해 처리한다 — 정본은 비공개 프로필(`ProfileAccessError`/`LoadUserFeedsError`의 `.privateProfile` — `ProfileData.fetchGenrePreferences`/`fetchNovelPreferences`, `FeedData.fetchUserFeeds`, UserPageFeature #172, #321에서 공용 에러 밖으로 이관). 개별로 잡은 코드는 공용 `RepositoryError`가 아니라 기능 에러로 던진다(위 "기능 에러" 절). 같은 화면이 병렬로 부르는 다른 조회라고 자동으로 같이 처리해야 하는 건 아니다 — 예를 들어 서재 통계(`NovelData.fetchUserRegisteredNovelStats`)는 서버가 그 엔드포인트엔 이 코드를 아예 안 내려줘서 뺐다.
