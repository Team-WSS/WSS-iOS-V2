<!-- 모듈 가이드. 이 모듈 작업 시 상위 Projects/Domain/CLAUDE.md(레이어 규칙)와 함께 자동 로드됨. -->
# FeedDomain

피드 도메인 — 작성/수정/삭제(Draft), 상세 조회, 목록 조회(소스별), 좋아요.

- 식별자: `ModuleType.domain(.feed)` / 의존: `BaseDomain`
- 디렉토리가 기능별로 나뉨: `Entity|UseCase/{FeedDraft, FeedDetail, TotalFeed}`

## 핵심 시나리오

- **목록은 소스별 4종**: `fetchSosoFeeds`(소소피드, `SosoFeedOption`), `fetchMyFeeds`(`MyFeedOption`), `fetchUserFeeds(id:)`, `fetchNovelFeeds(id:)`. 모두 `Paginated<TotalFeed>` 반환.
- **페이지네이션은 `lastFeedID` 커서 방식** (page 번호 아님).
- 작성/수정은 `FeedDraft` 입력. 좋아요는 `addLike`/`deleteLike`.

## 주의사항 (작업 중 발견 시 누적)

- **연결 컬렉션은 세 가지 상태다(#317)**: `CollectionConnection`의 `.notConnected`(연결 안 함) / `.unavailable`(삭제·비공개·차단 — 서버가 정보 없이 `isAvailable=false`만 준다) / `.available(정보)`. 사용 불가 원인은 구분하지 않는다(화면이 같은 배너 하나). 목록(`TotalFeed`)은 `ConnectedCollection`, 상세(`FeedDetail`)는 설명·표지를 더한 `ConnectedCollectionDetail`을 담는다.
  - **바깥에 `?`를 씌우지 않는다** — 처음엔 `nil`=연결 안 함 + case 두 개짜리 enum이었는데, Optional을 벗겨야 안이 보여 읽기 어려웠고 `.unavailable`(연결은 돼 있음)과 `nil`의 차이가 코드에 안 드러나 case 세 개로 폈다(#317 리뷰). 같은 이유로 `isConnected` 같은 편의 속성은 두지 않았다 — `.unavailable`에서 true가 돼 "정상 연결"로 오해되기 쉬워서, 화면은 `!= .notConnected`로 직접 비교한다.
  - 제네릭 `Info`는 `ConnectedCollectionInfo`(카드·상세 두 타입만 준수)로 묶어 컬렉션 정보만 들어가게 했다. 이 프로토콜이 `basicInfo`를 요구하는 덕에 상세→카드 변환이 범용 `map` 대신 `basicConnection` 하나다(`TotalFeed.updated(from:)`).
  - `FeedDraft.connectedCollection`만은 그대로 `ConnectedCollection?`다 — 작성 중인 글엔 "사용 불가" 상태가 없다(붙였다/안 붙였다 둘뿐).
  - **작품과 같은 경험으로 컬렉션도 1개만 연결된다**(사용자 확정, 2026-12-05) — 이미 있으면 `setConnectedCollection`이 `.connectedCollectionOverLimit`을 던지고, 바꾸려면 칩 X로 먼저 해제한다. 한때 "다시 고르면 교체" 안이었다가 작품과 경험을 맞추기로 뒤집혔다. 작품·컬렉션은 서로 막지 않아 동시에 연결할 수 있다.
  - **수정 진입 시 사용 불가 컬렉션은 연결 해제된 채 시작한다** — `FeedDetail.reconnectableCollection`이 그 규칙이다. 수정 화면이 `connectedCollection`을 직접 풀어 쓰면 이 규칙을 우회하게 된다.
  - 그렇게 비운 수정은 **화면상 그대로여도 '저장할 변경'으로 친다** — 저장해야 서버 연결이 풀리기 때문. 작성 화면 '완료' 활성 판단 전체가 `FeedDraftBaseline.hasChanges(_:)`에 있다(#317 리뷰로 VM에서 옮김 — VM의 `||` 한 줄은 테스트가 못 지켜서). 판단 규칙(`||` 포함)은 도메인에 두고 VM에서 다시 짜지 말 것. 기준 draft 자체는 이미지 다운로드 때문에 VM(`loadForEdit`)이 조립하지만, **그 draft의 컬렉션은 반드시 `reconnectableCollection`으로 채운다** — `init(editing:original:)`은 이를 검사하지 않고 믿는다.
  - "나만 보는 컬렉션은 연결 불가"는 이 도메인에 없다 — 불러오기 목록 항목(`CollectionCard.isPrivate`)을 FeedDomain이 모르기 때문에 Feature의 불러오기 화면이 판단한다.
- **`TotalFeed` 사본은 반드시 도메인 메서드로 만든다**(`replacingAuthor`·`preservingLikeState`·`updated(from:)`) — 공개 `init`의 `connectedNovel`·`thumbnailImageURL`은 기본값 `nil`, `connectedCollection`은 기본값 `.notConnected`라, 밖에서 다시 조립하며 빠뜨려도 컴파일이 된다. #317에서 내 피드 작성자 채우기가 이렇게 컬렉션을 지웠다. 필드를 새로 늘리면 이 세 메서드에도 넣을 것.
- 커서가 `lastFeedID`라, 첫 페이지 호출 시 어떤 ID를 넣는지 호출 측 규약 확인 (Data 구현/매핑 참고).
- ⚠️ **`TotalFeed`의 `==`는 `feedId`만 비교하는 identity 등가다**(커스텀 구현, `TotalFeed.swift`) — **내용 변경 감지에 쓰지 말 것**. 같은 ID 목록이면 본문·좋아요·댓글수가 달라도 "같음"이 된다. #236에서 재조회의 "무변화면 대입 스킵" 최적화가 이 `==` 위에 올라가 수정·좋아요 반영을 통째로 삼킬 뻔했다(리뷰에서 발견·제거). 내용 비교가 필요하면 표시 필드를 명시 비교하는 별도 수단을 만들 것.
- **`TotalFeed.updated(from: FeedDetail)`**(2026-09-03) — 피드 탭 목록이 재진입에 목록 대신 **다녀온 셀만** 상세로 갱신할 때 쓴다(`FeedFeature/CLAUDE.md` 화면 동작 계약). 본문·좋아요·댓글수·스포일러/공개/수정 여부·연결 작품·이미지(썸네일=첫 장, 개수)는 상세 값을 따르고 **`feedId`·`createdDate`·`author`·`isMyFeed`는 로컬을 유지**한다 — `isMyFeed`는 상세 응답에 없고, `author`는 내 피드 목록이 프로필 조회로 덧씌운 값이라 상세의 author로 되돌리면 그 조립이 풀린다. 상세의 `feedImageURLs`가 `[URL?]`라 썸네일은 `first ?? nil`(이중 옵셔널 평탄화).
  - ⚠️ **연결 작품 별점(`ConnectedNovel.rating`)은 "작품 전체 평점"이 아니라 "글쓴이 별점"이다** — 그래서 이 갱신은 `detail.connectedNovel?.basicInfo`를 통째로 넣지 않고, id·제목·장르만 `basicInfo`에서 가져오되 **`rating`은 `feedWriterRating`으로** 채운 `ConnectedNovel`을 새로 만든다(2026-09-11 버그 수정 — 예전엔 `basicInfo`를 통째로 넣어 상세 복귀 순간 별점이 전체 평점으로 바뀌었다). **필드명 불일치 주의**: 같은 "글쓴이 별점"을 목록 API는 `novelRating`으로, 상세 API는 `feedWriterNovelRating`으로 내려준다(상세의 `novelRating`은 전체 평점 — `FeedMapper.feedDetail`이 `basicInfo.rating`=전체, `feedWriterRating`=글쓴이로 가른다). 상세 화면(`FeedDetailLinkNovelBlock`)은 두 값을 나란히 보여줘 `basicInfo.rating`이 계속 필요하므로 **매퍼를 고치지 말고 이 갱신 지점에서만** 별점을 글쓴이 값으로 집어온다. `rating`이 `nil`/0이면(글쓴이 미평가) 목록 셀(`WSSLinkNovelView`)이 별점 표기를 생략한다.
- **목록 4종 중 `fetchNovelFeeds`만 `size: Int?`를 받는다**(#236) — 작품 상세의 재진입 조용한 재조회("보던 개수만큼 통째 교체")를 위해 뚫었던 배관인데, **그 재조회가 #256에서 셀 동기화로 교체되며 요청 크기 정책(`NovelFeedPageSizePolicy`)은 테스트와 함께 삭제됐고 현재 모든 호출자가 nil(기본 페이지 크기)만 넘긴다.** 파라미터 자체는 Repository 계약이라 남겨뒀다 — 가변 size가 다시 필요해지면 이 배관을 재사용하되, "보던 개수 window 교체"는 새 글 유입 시 기존 글이 창 밖으로 밀리는 결함이 판정된 방식이니 되살리지 말 것(`NovelDetailFeature/CLAUDE.md` 2026-09-08 재판정).
- `MyFeedOption.includesUncategorized`(연결 작품 없어 장르가 없는 내 피드 포함 여부)는 **`NovelGenre`에 케이스를 추가하는 방식으로 풀지 않는다** — `NovelGenre`는 Novel 도메인 전역(검색·상세 등)이 공유하는 순수 장르 enum이라, 여기 값을 하나 늘리면 `WSSComponent`의 `NovelGenre+Presentation` 같은 exhaustive switch가 전부 영향받는다. "미분류"는 Feed 전용 개념이라 별도 `Bool` 필드로 표현하고, 서버가 이걸 받는 실제 값("etc" sentinel)으로의 변환은 FeedData(`DefaultFeedRepository.fetchMyFeeds`)가 담당한다.
- **`fetchUserFeeds`/`LoadUserFeedsUseCase`는 항상 "타 유저" 조회로 취급**한다 — "내 피드"는 별도 `fetchMyFeeds`가 있으므로 로그인 사용자와 대상 id를 비교해 `isMyFeed`를 판단하지 않는다(UserPageFeature #172). 응답에 author(닉네임·프로필 이미지)가 없어 `nickname`/`profileImage` 파라미터로 호출 측이 직접 채운다 — 이 조회는 유저 페이지에서만 일어나므로 호출 측(Feature)이 이미 프로필 조회로 그 값을 갖고 있다는 전제.
- ⚠️ **`LoadFeedDetailUseCase` 프로토콜의 구현 클래스명은 `DefaultLoadFeedDetailUseCase`가 아니라 `DefaultLoadFeedUseCase`다**(파일 `UseCase/FeedDetail/LoadFeedDetailUseCase.swift`) — 다른 Default 구현체는 전부 프로토콜명 그대로라(`DefaultDeleteFeedUseCase` 등) 관례를 따라 이름을 추측하면 컴파일 에러로 걸린다(App #196에서 실측). 리네임하면 이 문서도 같이 고칠 것.
- ⚠️ **`EditFeedUseCase.execute(feedID:editedFeed:imageDatas:)`는 이미지를 부분 수정이 아니라 전체 교체로 받는다** — `attachedImages: [AttachedImageID]`는 순서·목록만 있고 실제 바이트는 별도 `imageDatas: [Data]`로 같이 넘겨야 하는데, 기존에 이미 업로드된 이미지는 URL만 있어 바이트가 없다. **수정 시 기존 이미지를 유지하려면 호출 측(Feature)이 그 URL들을 먼저 다운로드해 `imageDatas`에 다시 실어 보내야 한다** — 그냥 빈 이미지로 제출하면 서버 응답이 기존 이미지를 지워버린다(사용자 확정, #197). 이 도메인엔 "기존 이미지 유지"를 표현하는 별도 파라미터가 없다.
- **글 저장(`submitFeed`/`editFeed`와 두 저장 UseCase)은 `RepositoryError`가 아니라 `SubmitFeedError`를 던진다**(#317). 저장에만 있는 실패 이유(연결 컬렉션 거부 `.unavailableCollection`)를 공용 `RepositoryError`에 넣으면 공용 에러가 화면마다의 사정으로 불어나서다. 그 밖의 실패는 `.repository(RepositoryError)`로 감싸 세션 만료·네트워크 같은 공용 처리를 그대로 탄다 — 저장에 새 실패 이유가 생기면 이 타입에 케이스를 더한다.
- **타 유저 피드 조회(`fetchUserFeeds`/`LoadUserFeedsUseCase`)는 `LoadUserFeedsError`를 던진다**(#321) — `.privateProfile`
  (서버 `USER-015`)은 이 조회에만 있는 실패라 공용 `RepositoryError`에 두지 않는다(`RepositoryError`는 ArchLint가 고정). 같은
  의미의 케이스가 ProfileDomain `ProfileAccessError`에도 있지만, FeedDomain이 ProfileDomain을 의존하지 않도록 일부러 따로 둔다.
