<!-- 모듈 가이드. 이 모듈 작업 시 상위 Projects/Data/CLAUDE.md(레이어 규칙)와 함께 자동 로드됨. -->
# BaseData

Data 레이어의 **공통 인프라**. 거의 모든 Data 모듈이 의존한다. (= 여기 바꾸면 광범위 영향)

- 식별자: `ModuleType.data(.base)` / 의존: `BaseDomain`, `Networking`, `Keychain`, `Logger`

## 여기 들어있는 핵심 인프라

- **에러 변환의 본진**: `NetworkingError.toRepositoryError()` — 401→`authenticationRequired`, 403→`forbidden`, 404→`notFound`, 5xx→`serverUnavailable`, decoding→`invalidData`. ⚠️ **`.unknown(URLError)`은 갈린다**(#244): `URLError.notConnectedToInternet`/`.networkConnectionLost`(진짜 오프라인)만 `networkUnavailable`, 그 밖의 통신 실패(타임아웃·DNS·취소 등)는 `unknown`(재시도 가능한 일반 오류)이다 — 화면이 "인터넷 연결 확인" vs "일시적 오류" 문구를 정확히 가르기 위함(전엔 통신 실패를 전부 `networkUnavailable`로 뭉갰다). `URLError` 검사는 도메인 무관한 Foundation 심볼이라 Core가 아니라 이 변환 지점 몫. (전 Data 모듈이 이걸 씀)
- **로컬 저장**: `AppStorage` 프로토콜 + `UserDefaultsStorage` 구현 + `StorageKey<V>`(타입 안전 키). 예: `appStorage.get(.userID)`.
- **온보딩 힌트 저장**(`Onboarding/`, #221): `DefaultOnboardingHintRepository`가 `BaseDomain.OnboardingHintRepository`를 구현 — 힌트별 키를 `onboardingHint.<rawValue>`로 네임스페이스해 `Bool`로 저장한다. ⚠️ **네트워크가 없어(순수 로컬) Factory 없이 App(DI)이 `DefaultOnboardingHintRepository(appStorage:)`로 직접 조립**한다(BaseData는 `factory-exclusivity` 예외라 public struct를 그대로 열어도 됨 — `UserDefaultsStorage`와 같은 결). ⚠️ 힌트 플래그는 사용자 스코프 캐시(`clearUserScopedCache`)와 별개라, **회원 탈퇴 시에만** `DefaultAuthRepository`가 `resetAll()`로 전부 지운다(#283 — 재가입은 새 유저라 힌트를 다시 보여줌). 로그아웃·로그인 경로에선 지우지 않는다.
- **앱 리뷰 게이트 저장**(`AppReview/`, #221): `DefaultAppReviewRequestRepository`가 `BaseDomain.AppReviewRequestRepository`를 구현 — `appReview.engagementCount`(Int)·`appReview.engagementCountVersion`(String, 그 카운트가 쌓인 버전)·`appReview.lastRequestedVersion`(String) 세 키를 UserDefaults에 저장하고, `currentAppVersion`은 **init에서 `Bundle`(`CFBundleShortVersionString`)을 1회 읽어 고정**(`Bundle` 미보유 → Sendable-safe, `NetworkingConfig`의 plist 읽기와 같은 패턴). ⚠️ 이 repo는 **순수 저장소**라 "버전 바뀌면 카운트 리셋" 같은 정책 판단을 하지 않는다 — 값만 넣고 빼고, 리셋은 `AppReviewRequestUseCase`(Domain)가 `engagementCountVersion` 비교로 한다(테스트 가능성 때문). 온보딩과 마찬가지로 Factory 없이 App(DI)이 직접 조립. ⚠️ **`StorageKey<Int>`/`<String>` 키를 `static let`으로 두면 "StorageKey는 Sendable 아님" 컴파일 에러**라 `static var { StorageKey(...) }` computed로 매 접근 새로 만든다(온보딩이 인스턴스 키를 인라인 생성하는 것과 같은 회피).
- **로깅**: `DataLogger` (모듈명 + underlying `Logger`).
- **에러 타입**: `MappingError`, `CacheError`.
- **Keyword 전체 스택**: `DefaultKeywordRepository`/`Service`/`Mapper`/`Endpoint`/`Factory` + `KeywordCache`. → BaseDomain `KeywordRepository`의 실제 구현이 여기 있다. `KeywordRepository.fetchPopularKeywords`(실시간 인기 키워드)만 캐시를 안 거치고 **매번 서버 직접 호출** — 나머지(`fetchKeywords`/`searchKeywords`)는 캐시 경유이니 혼동 말 것.
- `NetworkingConfig` (Bundle plist에서 `BASE_URL`/`TEST_API_KEY`/`BUCKET_URL` 로드).
- **이미지 URL 해석**: `ImageURLResolver.resolve(from:)` — 서버가 full URL과 버킷 상대 경로를 섞어 주는 이미지 문자열을 URL로 통일(경로형은 `@{scale}x.png` 조립). **모든 매퍼의 이미지 필드는 예외 없이 이걸 경유**(직조립 금지) — 전 Data 모듈 매퍼에 전수 적용 완료. ⚠️ 단 **이미지가 아닌 외부 링크**(예: `NovelMapper`의 `platformUrl` — 플랫폼 사이트 주소)는 대상이 아니다(`URL(string:)` 유지, 실패 시 throw). 신규 매퍼도 이미지 필드는 반드시 경유할 것. ⚠️ **`KeywordMapper`는 예외** — DTO의 `categoryImage`는 존재하지만 의도적으로 미사용(카테고리 아이콘이 로컬 고정 에셋으로 바뀌어 서버 URL을 안 쓴다). 새 이미지 필드를 추가할 때 이 필드를 참고해 실수로 되살리지 말 것.

## 주의사항 (작업 중 발견 시 누적)

- **서버 장르 문자열 ↔ `NovelGenre` 변환은 `Genre/NovelGenre+Mapper.swift` 한 곳뿐이다** — Novel·Feed·Profile·Recommendation·Search 매퍼가 모두 이것을 쓴다. 서버는 같은 장르를 **영문 서버 값**(`serverKey`, 대부분의 API)과 **한글 이름**(`koreanName`, 작품 상세 basic의 `novelGenres`만)으로 섞어 보낸다. 모르는 문자열은 throw가 아니라 **nil** — 호출하는 매퍼가 그 항목만 건너뛴다(서버가 앱보다 먼저 장르를 늘려도 화면 전체가 실패하지 않게). 읽을 때 앞뒤 공백·줄바꿈은 무시한다 — 모르는 값처럼 공백도 장르를 조용히 빠뜨리기 때문이다(그래서 `NovelMapper`는 `/`로 쪼개기만 하고 공백 처리는 여기 맡긴다). ⚠️ 서재 필터 로컬 저장 토큰(`MyLibraryFilterSnapshotMapper`)은 **일부러 여기 묶지 않는다**(서버 문자열이 바뀌어도 사용자 저장값이 깨지지 않게 — `NovelData/CLAUDE.md`). 장르를 추가하면 이 파일의 두 `switch`와 토큰 쪽 두 `switch`(`genreToken`·`genre(fromToken:)`)를 함께 고칠 것.
- **작품 유형 변환은 `Novel/NovelFormat+Mapper.swift` 한 곳뿐이다** — 장르와 달리 값이 없거나 모르는 값이면 건너뛰지 않고 **웹소설**로 본다(서버 기본값이 `NOVEL`이고, 작품 자체를 숨길 이유는 없어서). ⚠️ 응답 필드명은 `contentType`인데 **피드 상세만 `novelContentType`**이다. DTO 필드는 옵셔널로 둘 것 — 이 필드가 아직 없는 서버에서도 화면이 떠야 한다. ⚠️ 엔티티 init의 기본값이 `.webnovel`이라, 새 매퍼에서 빠뜨리면 컴파일 에러 없이 웹툰이 웹소설로 표시된다.
- **`ImageURLResolver.displayScale`은 UI 컨텍스트(루트 뷰 `@Environment(\.displayScale)`)에서 1회 주입**해야 한다 — 매퍼(백그라운드)에서 `UITraitCollection.current`를 읽으면 0이 나올 수 있어 값 주입 방식을 택했다. 미주입 시 기본 3(@3x — 전 기기에서 다운스케일이라 안전).
- **plist 키(`BASE_URL` 등)는 Tuist `ModuleInfoPlist`가 featureDemo/data 타깃에만 주입**한다 — 새 키를 추가하면 xcconfig뿐 아니라 `Tuist/ProjectDescriptionHelpers/ModuleInfoPlist.swift`에도 넣어야 Bundle에서 읽힌다(빼먹으면 조용히 빈 문자열).
- ⚠️ **`NetworkingConfig.amplitudeAPIKey`/`clarityProjectID`(#249)가 Debug 빌드에서 빈 문자열인 건 버그가
  아니라 의도다** — 애널리틱스는 Release 스킴에서만 동작하도록 사용자가 확정해, `Config_Debug.xcconfig`엔
  이 두 키 자체를 안 둔다(`Config_Release.xcconfig`에만 존재). App(`AppDependencies`/`WSSIOSV2App`)이
  `#if RELEASE` + 빈 문자열 체크로 이중 가드하니, Debug에서 값이 비어 보여도 `Config_Debug.xcconfig`에
  키를 추가해 "고치려" 하지 말 것.
- `KeywordCache`는 **파일 기반**(캐시 디렉토리의 `keywords.json` JSON). "로컬 DB"라 부르지만 실제론 파일 캐시. 실패는 `CacheError`.
- 키워드는 `syncKeywords()`로 서버→파일 동기화 후, 다른 도메인이 캐시에서 읽어 주입받는 구조.
- `StorageKey` 추가 시 타입(`V`)을 정확히 — `UserDefaultsStorage`는 `as? V` 캐스팅이라 타입 불일치는 조용히 nil.
  - **사용자 개인 값 키를 새로 추가하면 `AuthData`의 `clearUserScopedCache`(세션 경계 정리 목록 — 로그아웃·탈퇴·로그인, #236)에도 반영할 것** — 컴파일러가 못 잡아주는 수동 동기화다(→ `AuthData/CLAUDE.md` 주의사항).
  - ⚠️ **`isRegistered`(#257) 같은 키는 "값의 의미"가 키가 아니라 읽는 쪽에 있다** — 이 키는 세 모듈이 나눠 만지고(AuthData 로그인=서버 isRegister 저장 / ProfileData 등록=true / SplashData 부트스트랩=읽기), **키가 없으면 "가입 완료"로 간주**하는 하위호환은 SplashData의 `?? true`가 소유한다. 즉 `StorageKey.swift`만 봐선 "키 없음=완료"·"세 모듈 분담"이 안 보이니, 이 키의 기본값 의미를 바꾸거나 소비처를 추가할 땐 `SplashDomain`/`AuthData`/`ProfileData` 주의사항을 먼저 볼 것.
  - 대부분 스칼라 키지만 `myLibraryFilter`(#221)는 **`StorageKey<Data>`**(JSON 스냅샷 직렬화) — 저장/조회 값도 항상 `Data`여야 한다(구조체를 직접 넣으면 `as? Data`에 걸려 조용히 nil). 복잡한 값은 이렇게 Data로 감싸 넣는다.
- **`AppStorage.remove`(#236)는 protocol extension 기본 구현(`set(key, nil)`)이 있다** — 기존 conformer(테스트 목)를 안 깨뜨리기 위한 것일 뿐, 실제 저장소 구현은 `UserDefaultsStorage`처럼 명시적 `removeObject`로 오버라이드하는 게 정답. dict 기반 목이 `set(nil)`을 "빈 값 저장"으로 구현했다면 remove가 조용히 어긋나니, 삭제를 검증하는 테스트는 목의 remove 동작부터 확인할 것.
- **`KeywordEndpoint`의 토큰 정책은 케이스마다 다르다**: `searchKeywords`는 `.requireToken`, `getPopularKeywords`는 `.usesTokenIfAvailable`(#165 전후로 분리) — 인기 키워드는 비로그인도 봐야 하는 화면이라 토큰 없이도 호출되지만, 로그인 상태면 토큰을 붙여야 서버가 유저 문맥이 필요한 응답(개인화 등)을 줄 수 있다. 새 케이스 추가 시 한 값으로 뭉뚱그리지 말고 화면 성격별로 정책을 나눠 볼 것 — `NovelData`의 검색 API도 `.withoutToken`으로 뭉쳐놨다가 최근 검색어 미기록 버그가 났었다(#165).
