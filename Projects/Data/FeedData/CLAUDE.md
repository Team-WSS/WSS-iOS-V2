<!-- 모듈 가이드. 이 모듈 작업 시 상위 Projects/Data/CLAUDE.md(레이어 규칙)와 함께 자동 로드됨. -->
# FeedData

`FeedDomain.FeedRepository` 구현 — 피드 작성/수정/삭제, 상세, 소스별 목록, 좋아요.

- 식별자: `ModuleType.data(.feed)` / 의존: `FeedDomain`, `BaseDomain`, `BaseData`, `Networking`, `Logger`
- 진입점: `FeedDataFactory.makeFeedRepository(client:logger:)`

## 핵심 시나리오

- 목록 응답 DTO가 소스별로 나뉨 (`TotalFeedResponse`, `UserFeedListResponse`, `NovelFeedListResponse` 등) → `FeedMapper`가 도메인 `Paginated<TotalFeed>`로 통일.
- 작성/수정 입력은 `SubmitFeedRequest` — `feed` 파트 JSON인 `SubmitFeedPayload`(feedContent/novelId?/collectionId?/isSpoiler/isPublic)와 `images` 파트로 가는 이미지 `Data`의 묶음.

## 주의사항 (작업 중 발견 시 누적)

- **이미지 필드(아바타·썸네일·피드 이미지)는 버킷 상대 경로로 올 수 있다** — `URL(string:)` 직조립 금지, `ImageURLResolver.resolve(from:)`(BaseData) 경유(full URL/경로 혼재 흡수). 직조립하면 경로형 응답에서 이미지가 조용히 placeholder로 깨진다.
- 목록 커서가 `lastFeedID` — 쿼리 DTO(`GetSosoFeedsQuery`/`GetUserFeedsQuery`)에서 매핑 규약 확인. 첫 페이지는 커서 0.
- **`fetchNovelFeeds`의 `size: Int?`는 nil→`pageSize`(20) 폴백만 하고 상한 클램프는 일부러 하지 않는다**(#236) — 현재 모든 호출자가 `nil`만 넘긴다(가변 size를 쓰던 정책 `NovelFeedPageSizePolicy`는 소비자였던 작품 상세 전체 재조회와 함께 #256에서 삭제됨). 향후 가변 size를 되살린다면 요청 크기 규칙(상한 클램프 포함)은 그때도 Domain 정책에 둘 것 — 여기서 한 번 더 자르면 상한이 두 곳으로 갈라진다.
- `FeedEndpoint.query`가 `switch ... default: .none` 구조라, **목록 케이스를 새로 추가할 때 query 분기를 빼먹으면 파라미터가 조용히 유실**된다(에러 없이 빈 쿼리로 요청됨). 실제로 `getNovelFeeds`가 커서/size를 안 보내던 버그가 있었다(#154에서 수정) — raw 값 대신 query DTO를 case에 싣는 패턴을 유지할 것.
- `UserFeedResponse.likerUsers`는 `FeedMapper`가 전혀 읽지 않고 실제 서버 응답과도 안 맞아 `getMyFeeds`/`getUserFeeds`의 JSON 디코딩이 실패하는 원인이었다 → 제거함. `UserFeedListResponse.feedsCount`(페이지네이션 전 전체 개수)는 실제 응답 필드가 맞다 — **#222부터 `FeedMapper.userFeeds`가 이 값을 `Paginated.totalCount`(BaseDomain, optional·기본 nil)에 실어** 내 피드 "n개의 기록" 표시가 로드된 배열 길이 대신 서버 전체 개수를 쓴다(V1 parity). **Response DTO는 형제 DTO를 베껴 짐작하지 말고, 실제 응답 바디로 검증할 것.**
- **`getMyFeeds` 쿼리 조립은 `DefaultFeedRepository.fetchMyFeeds`에 있다** — 예전엔 `DefaultFeedService`가 문자열→Bool 변환·`genres.isEmpty ? nil : genres`를 했으나 A2에서 Service 밖으로 걷어냈다(**Service는 순수 passthrough, 매핑/분기는 Repository·`FeedMapper`로** — arch-lint `service-no-branch`가 warning으로 감시). `genres.isEmpty ? nil : genres`라서 **빈 배열이면 서버가 무필터로 처리**한다. `SosoFeedViewModel`의 기본 필터 상태는 "전체 선택" UX를 `MyFeedOption.genres = NovelGenre.myFeedFilter`(시트에 보이는 장르 명시 나열) + `includesUncategorized: true`로 표현하고, Repository는 이를 그대로 매핑해 보낼 뿐 별도 정규화는 하지 않는다. 카테고리 칩(장르+"그 외")을 전부 해제해 `genres == []`, `includesUncategorized == false`가 되면 같은 이유로 무필터가 되어 전체 목록이 오는데, **이는 의도된 동작**이다(빈 선택 = 무필터). 장르 문자열 변환은 BaseData의 `NovelGenre.serverKey`/`init?(serverKey:)` — 연결 작품의 장르를 모르면 `connectedNovel`이 nil로 떨어진다. 공개범위(`VisibilityType`)는 `FeedMapper.visibilityFlags`가 `isVisible`/`isUnVisible` 두 Bool로 바꾼다(all=둘 다 nil).
- **내 피드 `sortCriteria`는 `option.sortType.rawValue.uppercased()`로 대문자화해 싣는다** — `BaseDomain.SortType`이 `case recent`/`old`에 명시 rawValue가 없어 raw는 소문자 `recent`/`old`인데, **서버는 대문자 `RECENT`/`OLD`를 쓰는 V1과 같은 엔드포인트**라 타 모듈 패턴(`NovelMapper`의 읽기상태, `CollectionDetailQuery`의 정렬 — 둘 다 `.rawValue.uppercased()`)에 맞춘 것. ⚠️ **실서버 검증(C2 2026-08-28): 서버는 실제로 `sortCriteria` 대소문자 무관**(`recent`==`RECENT` 순서 동일)이라 소문자여도 기능은 정상이었으나, **일관성을 위해 대문자로 통일**했다(사용자 확정). 소소피드 옵션(`feedsOption`)은 `SosoFeedOption`이 `= "ALL"`/`"RECOMMENDED"`로 rawValue를 명시해 애초에 문제없다 — **명시 rawValue 없는 열거형을 서버로 실을 때 case명 소문자가 새지 않게 `.uppercased()` 또는 명시 rawValue를 쓸 것.**
- **`fetchUserFeeds`(타 유저 피드 목록)는 상대가 프로필을 비공개로 설정했을 때(`USER-015`) `LoadUserFeedsError.privateProfile`을 별도로 throw한다**(#321 전엔 `RepositoryError.privateProfile`이었다. 그 밖의 실패는 `.repository(...)`로 감싼다) — 공용 `NetworkingError.toRepositoryError()`(BaseData)를 건드리지 않고 `catch let error as NetworkingError` 블록 안에서 개별 처리(UserPageFeature #172). 이 코드가 의미 있는 호출은 이 메서드와 `ProfileData`의 장르/작품 취향 조회뿐이라 공용 변환기에 넣지 않기로 했다.
- **연결 컬렉션(#317)은 응답 `collection` 객체 하나로 세 상태를 가른다** — `null`=연결 안 함(`.notConnected`), `isAvailable=false`=사용 불가(`.unavailable`, 나머지 값 전부 `null`), 그 외=사용 가능(`.available`). `FeedMapper.collectionConnection(from:)`이 **사용 가능이라면서 id·제목·작품 수가 빠진 응답도 `.unavailable`로** 받는다(목록 한 페이지가 통째로 깨지지 않게 — 임의 결정, 이슈 #317 기록). 서버 명세는 생성기 한계로 `collection`에 nullable 표시가 없지만 실제로는 `null`이 온다 — DTO는 Optional이어야 한다.
  - 요청의 `collectionId`는 `nil`이면 **키를 아예 싣지 않는다**(합성 `Encodable`의 `encodeIfPresent`). 서버는 "생략=null"로 보고, **수정(PUT)에서는 연결 해제**로 처리한다 — 그래서 수정 화면이 사용 불가 컬렉션을 비운 채 저장하면 서버에서도 연결이 끊긴다(사용자 확정 동작).
  - 컬렉션 응답 테스트(`Tests/FeedCollectionConnectionTests`)는 DTO를 직접 만들지 않고 **명세 응답 예시 JSON을 디코딩**한다 — 필드 이름이 서버와 어긋나면 테스트가 바로 깨지게 하려는 것. 새 응답 필드를 붙일 때 이 방식을 따를 것.
- **저장(`submitFeed`/`editFeed`)에서 서버가 연결 컬렉션을 거부한 세 코드(`FEED-006` 400 비공개, `BLOCK-007` 403 차단, `COLLECTION-001` 404 삭제)는 `SubmitFeedError.unavailableCollection`으로 바꾼다**(#317). 상태 코드가 제각각이라 바디의 비즈니스 코드로만 가른다. **컬렉션을 연결하지 않은 글이면 같은 코드가 와도 컬렉션 탓이 아니므로** 공용 변환(`.repository(toRepositoryError())`)을 따른다.
- **multipart의 `.json` 파트는 넘긴 값을 통째로 `JSONEncoder`로 인코딩한다**(#318) — `Data` 필드가 섞여 있으면 에러 없이 base64로 실린다. 실제로 첨부 이미지가 `feed` JSON과 `images` 파트에 두 번 전송됐고, 서버가 모르는 필드를 무시해 드러나지 않았다. 그래서 `SubmitFeedRequest`(전송 묶음)는 **일부러 `Encodable`이 아니고**, JSON에 실을 필드만 `SubmitFeedPayload`에 둔다. 서버 필드가 늘면 `SubmitFeedPayload`에 추가할 것. 요청 모양은 `Tests/SubmitFeedMultipartTests`가 클라이언트에 넘어간 파트로 확인한다.
