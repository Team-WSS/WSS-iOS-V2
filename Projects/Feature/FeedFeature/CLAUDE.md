<!-- 모듈 가이드. 이 모듈 작업 시 상위 Projects/Feature/CLAUDE.md(레이어 규칙)와 함께 자동 로드됨. -->
# FeedFeature

피드 작성/수정, 상세, 목록(내 피드/소소피드) 화면.

- 식별자: `ModuleType.feature(.feed)` / 의존: `FeedDomain`, `CollectionDomain`(컬렉션 불러오기 목록 조회, #317), `SearchDomain`(작품 태깅 검색 — `CreateFeed`가 `SearchNovelUseCase` 사용), `ProfileDomain`, `SocialDomain`(피드 신고), `BaseDomain`, `Logger`(`SosoFeedViewModel`이 `logger: Logger? = nil` 주입받음)

## 화면 동작 계약 — 피드 목록(`SosoFeedView`, 내 피드/소소피드)

정적 디자인으로는 안 잡혀 **사람에게 확인받아 확정한 것**만 적는다(2026-09-03, 사용자 확정 — 스크롤 보존 우선).

- **재진입(탭 복귀·상세/수정/프로필/작품상세에서 pop)에 목록을 다시 받지 않는다.** 대신 목록에서 **들어갔던
  피드**(셀 탭 → 상세, "수정하기" → 수정 — View가 떠나기 직전 `.feedVisited`로 기억시킨다)만 복귀 시 피드
  상세 API(`LoadFeedDetailUseCase`, 구현체 `DefaultLoadFeedUseCase`)로 그 셀을 교체한다(`TotalFeed.updated(from:)`).
  상세가 `.notFound`/`.forbidden`(삭제·숨김·차단 — `FeedDetailViewModel.isFeedUnavailable`와 같은 판정)이면
  셀을 제거하고, 그 외 실패는 셀을 그대로 둔다(잘못 지우는 것보다 낫고 당겨서 새로고침으로 복구). 로딩·토스트
  없음. 스크롤·목록 길이 그대로.
  - 왜: 목록을 다시 받으면 커서 0·20개로 줄어 깊이 스크롤한 위치가 위로 튄다. "보던 개수만큼 재조회"(작품
    상세 피드 탭이 #256 전까지 쓰던 `NovelFeedPageSizePolicy` 방식 — 새 글 유입 시 기존 글이 밀려나는 결함
    까지 드러나 그쪽도 #256에서 이 화면과 같은 셀 동기화로 통일·정책 삭제)는 상한 100에서 길이가 잘려
    채택하지 않았다. V1도 피드 페이지는 진입 1회 로드였다(`V1_BEHAVIOR_CONTRACT.md` 1.1).
  - ⚠️ 이 화면은 [Feature CLAUDE.md](../CLAUDE.md)의 "탭 콘텐츠는 탭 복귀마다 갱신" 규약의 **명시적 예외**다 —
    `.load`가 탭별 `hasLoadedMyFeeds`/`hasLoadedSosoFeeds`로 첫 로드/셀 동기화를 가른다.
  - 실측(2026-09-03, iPhone 17 Pro 시뮬레이터·dev 서버·App 스킴): 소소피드 2페이지(40개) 깊이에서 셀 탭 →
    상세 좋아요 → 복귀 시 요청은 `GET /feeds/{id}` 1건뿐(목록 GET 없음), 셀 배치 그대로, 그 셀 좋아요만 1→2.
    홈 탭 왕복 시 피드 요청 0건·위치 유지. 상세에서 수정·삭제 후 복귀 반영도 확인(사용자 실측).
- **전체 최신화는 당겨서 새로고침뿐**(`.pullToRefresh` → 현재 탭을 커서 0·20개로 교체, 인디케이터는
  `awaitFeedsLoad()`로 로드 완료까지 유지). **다른 탭·다른 경로에서 일어난 좋아요/댓글/작성/수정/삭제는
  반영되지 않는다** — 의도된 절충(V1과 동일. #256에서 "앱 어느 탭에서든 작성 시 재로드"하던 전역 신호를
  걷어내며 홈/서재/My 경유 작성도 이 절충에 합류했다).
- **피드 탭 연필 아이콘으로 작성해 성공 복귀하면 두 목록(내 피드/소소피드)을 초기 로드처럼 완전히 새로 받는다**
  (#256, `.reloadForCreatedFeed` — 두 목록·`myFeedsTotalCount`·탭별 hasLoaded를 전부 비우고 현재 탭을 커서
  0·20개로 재로드. 목록이 비면 View 로딩 분기가 LoadingView로 갈아타 ScrollView가 새로 서며 스크롤도 자연히
  최상단 — 예전 `listGeneration` 카운터는 제거됐다). 새 글이 이 목록에 들어오는 **유일한 경로**다. 신호는
  App `FeedRootView` 로컬 `@State`를 `makeSosoFeedView(needsReloadForCreatedFeed:)`(Binding)로 받아 복귀
  `onAppear`가 소비한다(true→false + 리셋. 예전 앱 전역 `FeedListInvalidation` 카운터는 #256에서 제거).
  **수정 완료·작품 상세 경유 작성엔 켜지 않는다**(수정은 셀 동기화가 처리 — 켜면 복귀마다 스크롤이 튄다.
  작품 상세 경유 작성은 그 작품 상세가 자기 피드 섹션을 리셋한다 — 사용자 확정).
- **탭(내 피드↔소소피드) 전환은 재조회하지 않는다**(2026-09-09 사용자 확정) — 이미 세운 탭은 캐시를 그대로
  보여주고 **탭별 스크롤 깊이까지 보존**된다. View가 두 리스트를 ZStack에 상시 mount하고 보이는 쪽만 켠다
  (`tabList(for:)` — 숨은 쪽은 `opacity 0`+`allowsHitTesting(false)`+`accessibilityHidden(true)`. if/else로
  갈아끼우면 branch 이탈 순간 UIScrollView가 파괴돼 스크롤이 리셋되므로 안 된다). 첫 진입·작성 복귀 후
  첫 전환만 첫 로드를 탄다(`selectTab`이 `hasLoaded(tab)`이면 재조회 생략). 절충: 다른 유저의 변경은
  전환만으론 반영되지 않는다(재진입과 동일 — 전체 최신화는 당겨서 새로고침).
- **소소피드 옵션/내 피드 필터/정렬 전환은 그 탭만 처음부터 다시**(`reloadFromScratch` — 진행 중 로드 취소 +
  재대입) + 그 탭 스크롤 최상단(`.id(scrollIdentity(for:))` — 자기 축만 담겨 다른 탭 스크롤은 안 건드린다).
  **같은 값 재선택은 무시**한다 — 재로드하면 목록이 20개로 줄어 스크롤이 튄다.
- **좋아요**: 낙관 반영(두 목록 모두 — 내 글은 소소피드에도 섞여 나온다), 실패 시 스냅샷의 좋아요 두 필드만
  롤백(`preservingLikeState`, 목록별 스냅샷), 같은 셀 연타는 서버 동기화가 끝날 때까지 무시. 목록 교체·셀
  동기화가 in-flight 좋아요를 되덮지 않게 병합 보호를 건다(전체 목록 재조회 병합의 정본은 UserPage 쪽).
- **목록 로드 실패(첫 페이지·더보기·당겨서 새로고침·작성 복귀 재로드 불문)는 그 탭 콘텐츠 자리를
  `NetworkErrorView`(재시도)로 대체한다**(#195 계약 적용, 2026-09-10) — 실패를 목록보다 먼저 판단하고(더보기
  실패도 남은 목록을 걷어냄), 재시도는 그 탭을 비우고 처음부터 다시 세운다. 사용자 액션 실패(좋아요·삭제·
  신고)는 `.networkDelay` 토스트 lane. 인증 만료의 예외 처리는 아직 없다(아래 주의사항).

## 주의사항 (작업 중 발견 시 누적)

- **컬렉션 연결(#317)** — 작성 화면의 '컬렉션 불러오기'는 `CollectionPickerView`를 작품 연결처럼 **`.sheet`로** 띄운다
  (Figma `35037:48125`, 사용자 확정 — 처음엔 push였다가 디자인 갱신으로 시트로 바뀜). 높이·모서리는 작품 연결 시트와 같다
  (기본 `.large` + `presentationCornerRadius(16)` — 12-14 시안 갱신. 그 전엔 `.fraction(595/812)` + 모서리 미지정이었다).
  ⚠️ 높이를 다시 `.large`보다 낮게 지정하게 되면 조심: iOS 26은 화면을 다 덮지 않는 시트를 양옆·아래 여백이 있는 떠 있는 카드로
  그리고(끄는 API 없음), 거기에 `presentationCornerRadius`를 주면 아래 모서리까지 그 값으로 깎여 기기 모서리와 어긋난다(시뮬레이터
  실측) — 그땐 모서리를 지정하지 말 것. 반대로 `presentationBackground`는 빼면 안 된다 — 없으면 iOS 26 기본
  재질(Liquid Glass)이 스크롤 끝에서 더 당길 때 시트 전체를 고무줄처럼 늘린다(배경만 뺀 빌드로 재현·확인, fraction 높이 시절).
  하단 '해당 컬렉션 연결' 버튼은 작품 연결 시트처럼 **선택했을 때만** 나타난다. 비공개 토스트는 시트 전체가 아니라 목록 영역에
  걸어야 버튼을 덮지 않는다. 불러오기 화면이 쓰는 컬렉션 조회 UseCase 3종 + 로그인 사용자
  ID는 Factory → `CreateFeedView`(`CollectionPickerDependencies`, internal)로 전달만 되고 작성 VM은 모른다 — 그래서
  `makeCreateFeedView`/`makeEditFeedView` 둘 다 이 4개를 필수로 받는다(작성 조립 4곳 + `FeedDetailAssembly.makeEditFeedView`).
  - **열지 막을지는 VM이 정한다**(`connectNovelTapped`·`loadCollectionTapped`) — 예전엔 작품 칸이 View에서 `connectedNovel == nil`을 직접 보고 시트를 열었다(`//TODO: ViewModel로 로직빼기`가 #135부터 남아 있었고 컬렉션 버튼도 이를 따라 만들었다가 #317 리뷰에서 함께 옮김). 시트·불러오기 화면의 열림 상태(`isLinkNovelSheetPresented`/`isCollectionPickerPresented`)도 VM이 들고, View는 `Binding(get:set:)`으로 읽고 닫힘만 `dismissLinkNovelSheet`/`dismissCollectionPicker`로 알린다 — 확정 액션(`confirmSelectedNovel`·`setConnectedCollection`)도 스스로 닫는다. View에서 열림 bool을 다시 만들지 말 것.
  - 이미 연결돼 있으면 화면을 열지 않고 `collectionAlreadyConnected` 토스트(작품과 같은 1개 제한), 내 비공개 컬렉션은 불러오기
    화면이 `CollectionCard.isPrivate`로 막고 `privateCollectionNotConnectable` 토스트를 띄운다(FeedDomain이 `CollectionCard`를 몰라서
    Feature 몫). 차단 관계는 서버가 거른다 — 클라이언트 필터링 금지.
  - 수정 진입 프리필은 `FeedDetail.reconnectableCollection`만 쓴다 — 사용 불가 컬렉션은 연결 해제된 채 시작한다(사용자 확정).
    이때 화면상 바뀐 게 없어도 '완료'를 켠다(도메인 `FeedDraftBaseline(editing:original:)`이 판단 — 테스트로 지켜짐) — 서버엔 연결이 남아 있어 저장해야 해제된다(사용자 확정, #317 리뷰).
  - **목록 셀은 사용 불가 컬렉션 행을 그리지 않는다**(`availableInfo`만 넘김) — 시안이 없어 기획 문의 중인 임시 처리(사용자 확정).
    상세만 "해당 컬렉션을 찾을 수 없어요" 배너(`FeedDetailLinkCollectionBlock`, 탭 동작 없음)를 보여준다. 답이 오면 이 두 곳을 맞출 것.
  - 작품 상세 피드 탭·유저 페이지 카드엔 아직 `linkCollection`을 넘기지 않는다(기획 문의 중, 이슈 #317 문의 사항).
  - 상세에서 연결 작품 바로 아래 컬렉션이 붙으면 둘 사이 16, 아니면 리액션까지 30(Figma).
  - **이 push로 작성 화면의 `onAppear`가 돌아올 때마다 다시 불린다** — 그 전엔 시트만 띄워 1회였다. 진입 트래킹(`writeViewed`)은
    `hasTrackedWriteViewed`로 1회 가드한다(#317 리뷰). 수정 모드 로드는 원래 `hasLoadedForEdit`로 막혀 있다. `onAppear`에 새 일을 붙일 땐 1회 가드부터.
  - **불러오기 화면의 로딩 표시는 저장하지 않고 계산한다**(#317 리뷰, "상태가 곧 화면 표현") — 탭마다 걸린 작업 `inFlight`(종류+`Task` 한 값)와 결과(`hasLoaded`·`loadError`)만 두고, 첫 로딩 화면(`showsInitialLoading` = 첫 페이지 전이고 실패 아님)·더보기 스피너(`showsLoadingMore` = 걸린 작업이 더보기)는 거기서 파생한다. 끝·실패·취소 모두 `inFlight = nil` 하나로 표시가 따라온다. 예전엔 `isLoading`/`isLoadingMore`를 따로 켜고 껐는데, `onDisappear → .close`가 Task만 취소하고 표시·슬롯을 안 맞춰 "작업은 없는데 로딩 중"에 갇힐 수 있었다. 취소는 `cancelLoad` 한 곳에서만 하고(취소된 `loadPage`는 아무것도 안 건드림), 로딩 Bool을 State에 다시 만들지 말 것. `Task` 핸들을 관찰되는 State에 둔 건 템플릿(내부 값은 `@ObservationIgnored` Property)과 다른 **의도된 예외**다 — 종류와 작업을 한 값으로 묶어 어긋날 수 없게 하려는 것이라, **View는 `inFlight`(특히 `.task.cancel()`)를 직접 만지지 말고 표시 계산값만 읽는다**.
    - 실측(시뮬레이터, 로드에 임시 지연): push였던 시절, 불러오기 로딩 중 딥링크로 같은 탭 스택에 화면이 쌓이면 SwiftUI가 불러오기 화면을 닫아 버렸다. 지금은 시트라 닫히면 VM도 함께 버려져 같은 VM 재등장 경로가 없다. 로딩 중 탭 전환·뒤로 갔다 다시 열기도 정상. `[weak self]`만으론 await 동안 VM이 잡혀 있어 실제로 놓아주는 건 `.close`의 취소다.
- **작성 화면 두 시트(작품 연결·컬렉션 불러오기)의 X는 버튼 44×44 + 버튼 바깥 `.padding(10.5)`로 시안의 65 틀을 유지한다**(#328) — 65 전체가 버튼이던 시절엔 컬렉션 시트에서 X 틀 아래 끝이 탭 바 위 끝에 붙어 있어 '전체 컬렉션' 탭을 누를 때 X가 같이 눌렸다. 여백을 `.contentShape` 인셋이 아니라 버튼 **바깥** 패딩으로 둔 건 접근성 프레임=터치 영역이 되게 하려는 것(사용자 확정). 아이콘만 있는 버튼이라 `.buttonStyle(.plain)`은 뺐다(눌림 피드백, 상위 CLAUDE.md).
  - ⚠️ **44 밖이라도 X가 눌리는 지점이 있다**(시뮬레이터 실측) — 컬렉션 시트에서 44 경계 바깥 아래 약 3pt·왼쪽 약 6pt·위 약 9pt 지점에서도 X가 눌렸다. 가까운 버튼으로 터치를 보정하는 iOS 동작으로 추정한다(원인은 직접 확인 못 함). 아래에 다른 버튼이 있으면 그쪽이 이긴다 — 컬렉션 시트에서 y=123·126 두 지점을 찍어 보니 수정 전엔 X가 눌렸고 수정 후엔 안 눌렸다(그 지점은 탭 바로 위라 손가락 오차로 X가 눌리던 곳). 작품 연결 시트는 X 아래가 버튼이 아니라 키보드 내리기 탭 제스처 영역이라, 44 경계 약 7pt 아래(y=124)를 눌러도 X가 눌려 시트가 닫혔다. "44 밖인데 왜 눌리지?"는 코드보다 이 동작부터 의심할 것.
- **`FeedAnalyticsEvent`에 기획측 CSV엔 없는 V2 신규 이벤트 12종이 추가돼 있다** — 이미지 추가/삭제
  (`write_image_add`/`_remove`), 글 작성 공개/비공개 전환(`write_private_on`/`_off`), 작품 연결 확정/해제
  (`write_connect_novel_confirm`/`_remove` — CSV의 `write_connect_noevel`은 오탈자로 추정되는 별개
  항목이라 `connectNovelSheetOpened`가 그대로 쓰고, 이 둘은 "연결 확정"이라는 다른 시점이라 새로 만듦),
  피드/댓글 삭제(`feed_delete`/`write_comment_delete` — CSV에 삭제 이벤트 자체가 없음), 탭/옵션 전환
  (`feed_tab_select`/`feed_soso_option_select`), 내 피드 정렬/필터(`feed_myfeed_sort`/`_filter_apply`).
  CSV에 없는 이름이라 기존 명명 패턴(`write_*`/`feed_*`)을 따라 새로 지었다 — 기획팀 확정 이벤트명이
  아니니 나중에 실제 스프레드시트와 이름이 갈리면 이 항목부터 볼 것.
- **`feed_all` 화면진입 이벤트는 `hasTrackedScreenViewed`(전용 1회 가드)로 최초 진입에만 쏜다**(#250
  리뷰로 정정) — 이 화면은 탭(내 피드/소소피드)별로 `hasLoadedMyFeeds`/`hasLoadedSosoFeeds`를 따로
  갖는데, "화면 진입" 자체는 어느 탭에서 시작하든 1건이라 탭별 플래그로는 못 가른다. 별도 플래그를 둔 이유.
- **`CreateFeedConnectNovelSheet`의 `inquiryNovelAction`(검색 결과 없을 때 "작품 문의하기" 버튼)은 이제
  `CreateFeedView`에서 트래킹(`.connectNovelContactTapped`, #249) + `AppURL.inquiryAddNovel`을 함께 연다**
  (한때 트래킹 배선 중 빈 클로저(`{ }`)로 남아 탭해도 반응이 없는 죽은 버튼이었던 걸 develop에서 고쳤다 —
  다른 화면(`SearchFeature`/`KeywordFeature`)과 동일 패턴으로 통일됨).
- **네비바는 시스템 툴바가 아니라 플랫 `WSSNavigationBar` + `.wssCustomNavigationBar()`다**(#244, 패턴 정본은 [WSSComponent](../../UI/WSSComponent/CLAUDE.md)). 이 모듈의 두 화면에 코드만 봐선 모르는 배치 결정이 있다:
  - ⚠️ **`CreateFeedView`의 `WSSNavigationBar`는 content를 감싼 `allowsHitTesting`/`opacity`/`overlay(로딩)` 스코프 *밖*(바깥 VStack)에 둔다** — 제출 중(`isSubmitting`)·수정 로드 중(`isLoadingForEdit`)에도 back(→ `showDismissAlert` 확인 알럿)이 눌려야 하기 때문. content VStack 안에 넣으면 그 스코프에 걸려 back이 죽고 로딩 오버레이가 네비바까지 덮는다. **미저장 초안 확인 알럿이 있어 `swipeBackConfirmation: { showDismissAlert = true }`**(#256 — 스와이프 pop은 막되, 시도가 감지되면 back 버튼과 같은 확인 알럿이 뜬다). 이 화면은 principal 타이틀이 없어 `WSSNavigationBar(title: "")`.
  - ⚠️ **`FeedDetailView`의 threedots 드롭다운 `overlay(alignment: .topTrailing)`과 "바깥 탭 닫기" `onTapGesture`는 네비바를 감싼 VStack이 아니라 content(`Group`)에 걸어야 한다** — (1) `.padding(.top, 4)`가 네비바 *아래* 4pt에 드롭다운을 앉히려면 기준이 content 상단이어야 하고, (2) VStack(네비바 포함)에 `onTapGesture`를 걸면 네비바 trailing의 threedots 탭(`showFeedDropdown.toggle()`)과 부모 탭이 충돌한다. threedots는 `trailing` 슬롯으로 옮겼고, 일반 상세라 스와이프백은 허용(기본 true). ⚠️ **`loadedFeedDetailView` 안 ScrollView에 있던 중복 `.navigationBarBackButtonHidden()`는 제거했다** — 그게 `hidesBackButton=true`를 세우면 전역 pop 제스처 delegate가 이 화면 스와이프백을 거부해(swipe 허용과 모순) 죽는다.
- ⚠️ **`SosoFeedViewModel`의 목록 로드는 `feedsTask` 한 슬롯**이고 동시성 불변식은 서재 `LibraryViewModel.loadPage`와
  같다(정본은 [LibraryFeature](../LibraryFeature/CLAUDE.md)): 시작 경로는 `nil` 확인(`load`/`loadMore`) 또는
  취소+즉시 재대입(`reloadFromScratch`) 둘 중 하나, 취소된 로드의 `defer`는 **아무것도 정리하지 않는다**
  (`if !Task.isCancelled`) — 정리하면 자기를 밀어낸 새 로드의 슬롯·로딩 표시를 지운다. 시작 표시(`loadingTab` — 로드 중인 탭, Bool 아님: 상시 mount 구조에서 어느 탭의 스피너인지 잃으면 엉뚱한 탭에 뜬다)는
  Task 스폰 **전** 동기 구간에서 세운다. ⚠️ 취소는 `CancellationError`가 아니라 `RepositoryError.unknown`으로
  도착한다(`URLError.cancelled` → `NetworkingError.unknown` → `.unknown`; #244에서 오프라인만 `networkUnavailable`로
  가르며 취소는 `.unknown`이 됐다 — 값이 뭐든 로직엔 무관) — 실패 경로 첫 줄도
  `guard !Task.isCancelled`여야 옛 로드가 에러를 세우지 않는다. 다녀온 셀 동기화(`cellSyncTask`)는 별개 슬롯이고
  `reloadFromScratch`가 취소+nil로 함께 버린다.
  - ⚠️ **`syncVisitedFeeds`의 슬롯 정리는 defer가 아니라 루프 끝 명시 정리 + 재귀 drain이다**(#256 리뷰) —
    도는 동안 새로 쌓인 pending을 즉시 이어서 소비하려면 `cellSyncTask = nil` 후 자기 재귀를 불러야 하는데,
    이 정리를 defer로 되돌리면 **재귀가 새로 대입한 다음 태스크를 defer가 도로 지워** 그 동기화가 유실된다
    (defer는 마지막에 실행). 취소된 태스크는 여전히 아무것도 정리하지 않는다(취소한 쪽이 슬롯·대기열을 비움).
    같은 이유로 `.load`의 `feedsTask == nil` 가드는 **첫 로드 분기에만** 걸려 있다 — 셀 동기화는 별개
    슬롯이라 더보기가 in-flight인 복귀에도 진행해야 한다(가드를 함수 전체로 되돌리면 그 복귀의 동기화가
    다음 재진입까지 밀린다).
- ⚠️ **재진입 `.load`의 첫 로드/셀 동기화 분기는 탭별 `hasLoadedMyFeeds`/`hasLoadedSosoFeeds` 플래그다 —
  `state.myFeeds.isEmpty`로 대체하면 안 된다.** 피드 0건 유저는 첫 로드가 성공해도 배열이 비어, 복귀마다
  `LoadingView`↔빈 뷰가 깜빡인다(서재 `hasLoadedContent`와 같은 이유).
- 재로드가 도는 중 바닥에 닿은 `loadMore`는 슬롯 가드에 조용히 드롭된다(작품 상세·서재와 같은 좁은 창 — 스크롤
  재실현으로 복구). "밀린 요청 기억" 방어는 넣지 말 것(서재 #195에서 더 나쁜 결함으로 판명).
- **목록 로드 실패는 탭별 `myFeedsLoadError`/`sosoFeedsLoadError`(`RepositoryError?`)가 표현한다**(2026-09-10,
  #195 계약 적용 — 예전엔 View가 안 읽는 죽은 `errorMessage`뿐이라 무표시였고, #256 작성 복귀 리셋 실패 시
  "아직 남긴 기록이 없어요" 빈 화면 트랩이 감수 사항으로 남아 있었다 — 이제 실패 뷰+재시도로 해소).
  재시도(`.retryLoad`)는 그 탭 목록을 비우고 `reloadFromScratch`를 태운다 — 더보기 실패로 목록이 남아 있던
  경우도 로딩 분기로 갈아탄다(옛 목록이 재시도 중 잠깐 비치지 않게, `NovelDetailViewModel.retryFeeds`와 같은
  결). `reloadFromScratch`가 시작 시 그 탭 에러를 되돌리므로 실패 뷰와 로딩이 공존하지 않는다(안 되돌리면
  재시도 버튼이 "눌러도 반응 없는" 상태가 된다 — NovelDetail `selectTab`에서 실측된 함정). 사용자 액션
  실패(좋아요·삭제·신고)는 `isActionFailedToastPresented` → `.networkDelay` 토스트(FeedDetail과 동일 lane).
  - ⚠️ **`reportFeed`만은 이미 신고한 경우를 그 lane과 분리한다**(#255 QA) — 서버 `REPORT-002`/`REPORT-004`
    (`ReportError.alreadyReported`)면 `isActionFailedToastPresented` 대신 `isAlreadyReportedToastPresented`
    → 전용 `WSSToastType.alreadyReportedFeed` 토스트("이미 신고한 피드예요")로 안내하고, 그 외 실패는 위
    일반 액션 실패 lane 그대로다.
  - ⚠️ **인증 만료 라우팅(`onAuthenticationRequired`)은 여전히 없다**(`App/FeedRootView` 주석 참고) — 계약상
    auth는 실패 뷰 대신 로그인 라우팅이어야 하지만 이 화면엔 그 lane 자체가 없어, 401도
    `NetworkErrorView`의 default("일시적 오류")로 흡수된다(재시도는 같은 401로 되돌아온다 — 조용한 빈
    화면이던 예전보단 낫지만 근본 해결은 라우팅 배선, FeedFeature 후속 작업). **`FeedDetailView`는 이와
    별개로 #244에서 auth 라우팅이 들어왔다**(아래).
- **`FeedDetailView`의 인증 만료 라우팅은 로드 경로에만 건다**(#244) — `FeedDetailViewModel`이
  `State.requiresAuthentication` + `routeToLoginIfAuthenticationRequired(_:)`를 두고, **상세/댓글/프로필 이미지
  로드**(`loadFeed`·`loadComments`·`loadCurrentUserProfileImage`)의 catch에서 실패 플래그·알럿보다 **먼저** 걸러
  `return`한다(`loadFeed`는 `isFeedUnavailable` 판정보다도 앞). View가 `onChange(of:requiresAuthentication)` →
  `onAuthenticationRequired`(Factory·`FeedDetailAssembly.makeView`·4탭 Root까지 전달, 기본값 `{}`)로 올린다.
  ⚠️ **좋아요·댓글 작성/수정/삭제·삭제·신고 같은 개별 사용자 액션 실패는 일부러 auth 라우팅에 태우지 않았다** —
  이미 로드된 화면의 "사용자 액션 실패" 토스트 lane([상위 CLAUDE.md] 로드 실패 표현 계약)이 담당하고, 화면을
  "갇히게" 만드는 건 로드 401뿐이라서다(게다가 `create/editComment`는 성공 여부를 `Bool`로 돌려주는 구조,
  `toggleLike`는 `try?`로 에러를 삼켜 라우팅 자체가 어색하다). 이 경계를 "통일하자"며 액션 경로까지
  넓히려면 그 Bool/`try?` 설계부터 다시 볼 것.
  ⚠️ **`reportSpoiler`/`reportImproper`는 #255 QA로 더 이상 `try?`가 아니다** — 예전엔 성공·실패를 구분 못 해
  **에러를 삼킨 채 항상 "신고가 완료됐습니다" 알럿으로 전환**하는 버그가 있었다(이미 신고한 피드/댓글을 다시
  신고해도 완료로 뜸). 지금은 두 함수가 `Bool`을 반환해 `confirmAlert`가 성공일 때만 완료 알럿으로 전환하고,
  실패 시(특히 서버 `REPORT-002`/`REPORT-004` → `ReportError.alreadyReported`) `state.alreadyReportedTarget`
  (`.feed`/`.comment`로 문구 분리, `WSSToastType.alreadyReportedFeed`/`.alreadyReportedComment`)을 세운다 —
  단 이 실패도 **여전히 auth 라우팅엔 안 태운다**(위 문단의 정책 그대로, 방식만 `try?`→`do/catch`로 바뀜).

- ⚠️ **댓글 입력은 반드시 `CommentDraft.maxContentCount`(500)로 clamp한다** — `CommentDraft.init`이 DEBUG에서
  초과 시 `assertionFailure`로 죽는다. `FeedDetailView`가 로컬 `@State commentDraft` 버퍼 + `.onChange` 2단계
  (clamp → 초과면 로컬 재대입 / 아니면 VM 전달)로 처리한다([상위/UserPageFeature CLAUDE.md]의 글자수 제한
  TextField 함정과 동일 패턴, #222 복원). 전송 버튼 활성(`FeedDetailCommentInputBar.isSendEnabled`)은 "비어있지
  않고 수정 모드면 원본과 다름"을 View(`isCommentSendEnabled`)가 계산해 넘긴다 — 무변경 재전송 가드.
- **댓글 작성/수정/삭제·피드 삭제 실패는 조용히 삼키지 않는다**(#222 회귀 복원) — `FeedDetailViewModel`이
  `isActionFailedToastPresented`로 `WSSToastType.networkDelay` 토스트를 띄우고, 전송 실패 시 입력 내용·수정
  모드를 보존해 재시도하게 한다(성공했을 때만 입력 비우고 목록 재조회). `create/editComment`가 성공 여부를
  `Bool`로 돌려주는 이유. "사용자 액션 실패"라 전면 뷰가 아니라 토스트([상위 CLAUDE.md] 로드 실패 표현 계약).
- **`CreateFeedConnectNovelSheet`(작품 연결 검색)는 `searchNovelUseCase.searchByText`를
  `recordRecentSearch: false`로 호출한다**(#255 QA) — 이 검색은 피드에 작품을 태깅하려는 부수 수단이지
  "일반 검색 화면"에서의 검색이 아니라, 최근 검색어로 기록되면 안 된다(`SearchDomain/CLAUDE.md` 참고).
- **`CreateFeedConnectNovelSheet`(작품 연결 검색)의 결과 영역은 `searchedNovels`가 아니라
  `CreateFeedViewModel.state.hasSearchedNovel` 플래그로 가른다** — `WSSSearchBar.onSearch`는 제출
  (엔터/검색 버튼)에만 발화하고 타이핑 자체는 매 글자마다 `updateConnectedNovelSearchText`로 바로
  반영된다. `hasSearchedNovel`은 그 액션이 매번 꺼뜨리고 `fetchSearchedNovels(_:)`가 응답을 **실제로
  받은 뒤에만** 켠다 — 시트는 `!hasSearched`면 결과 배열 상태와 무관하게 무조건 빈 화면(흰 배경)이다.
  원래는 `hasSearched`가 시트의 로컬 `@State`였고 검색 **제출 시점**에만 켜졌는데(응답을 기다리지 않고),
  텍스트를 편집해도 끄지 않아 결과를 받은 뒤 재입력하면 직전 결과/결과없음 뷰가 남는 문제가 있었다 —
  `CollectionFeature`의 `AddNovelViewModel`과 같은 패턴으로 VM 소유로 옮기며 고쳤다(`CollectionFeature/CLAUDE.md`
  참고, 정본은 그쪽).
  - ⚠️ **`searchNovelTask`(진행 중 검색 `Task` 프로퍼티)를 완료 시 반드시 `nil`로 되돌려야 한다** —
    안 그러면 `loadMoreSearchedNovels`의 `searchNovelTask == nil` 가드가 첫 검색 이후 영원히 막혀
    무한스크롤이 죽는다(`AddNovelViewModel`이 실제로 겪었던 버그와 동일).
  - 무한스크롤은 `SearchFeature.NormalSearchViewModel`과 동일한 정수 `page`(0부터) 방식 —
    `novelList`가 `LazyVStack`(non-lazy `VStack`이면 전체 행이 한꺼번에 나타나 즉시 연쇄 로드된다)의
    마지막 행 `onAppear`에서 `onLoadMore()`를 부른다.
  - 결과 `ScrollView` 내부(특히 빈 여백)는 상위 `VStack`의 배경 탭 제스처가 안 먹는다(스크롤뷰가 그
    터치를 자기 것으로 가져감) — `novelList`의 `ScrollView` 자신에도 같은
    `.contentShape(Rectangle()).onTapGesture { isSearchFocused = false }`를 직접 걸어야 한다
    (`SearchFeature/CLAUDE.md`의 자동완성 항목과 동일 함정). `.scrollDismissesKeyboard(.immediately)`도
    같이 건다.
  - **`CreateFeedDemoScene`은 Mock 토글이 없다** — `DefaultSearchNovelUseCase` + 실제 dev 서버로만
    동작해서(`CollectionFeature`의 Demo와 달리), 이 시트의 검색/무한스크롤을 시뮬레이터에서 직접
    확인하려면 dev 서버 접근이 필요하다.
  - **`SosoFeedDemoScene`(피드 목록 데모)은 셀 탭으로 실서버 피드 상세를 push한다**(2026-09-03) — 재진입 시
    목록 재조회 없이 다녀온 셀만 동기화되는지(스크롤 유지·좋아요/댓글수/삭제 반영)를 앱 로그인 없이 보기 위한
    배선. Demo 앱 진입 씬(`FeedFeatureDemoApp`)도 이 씬으로 바꿔뒀다.
    ⚠️ **Demo 실서버 모드는 `TEST_API_KEY`(`Config/Config_Debug.xcconfig` → Info.plist)가 만료되면
    `authenticationRequired`로 실패해 "일시적인 오류가 발생했어요" 실패 뷰가 뜬다**(2026-09-10부터 —
    예전엔 무표시라 "0개의 기록 / 아직 남긴 기록이 없어요"로 떠 "피드가 없는 계정" 오진이 잦았다,
    2026-09-03 실측). 재시도를 눌러도 같은 401이라 안 풀린다 — 실패 뷰가 뜨면 OSLog
    (`kr.websoso.FeedFeatureDemo:feed`)에서 `authenticationRequired`인지부터 볼 것. 토큰 갱신은 사람만 할 수 있다.
  - **피드 상세 데모는 씬이 둘이다** — `FeedDetailDemoScene`은 실서버(`NetworkingClient` + 토큰)로만
    떠서 네트워크가 막힌 시뮬레이터/샌드박스에선 화면 자체가 안 뜬다. `FeedDetailMockDemoScene`은
    mock UseCase 12개를 주입해 **dev 서버 없이** 상세를 띄우고, create/edit/delete UseCase가 일부러
    `throw .networkUnavailable`해 **조용한 실패 토스트·입력 보존(#222 #1)** 을 재현한다. `currentUserID`를
    피드·댓글 작성자와 같은 값(2)으로 둬 "내 글/내 댓글"이 되므로 수정/삭제 드롭다운·**전송 게이트(#3)**
    도 확인할 수 있다(`FeedDetailView`의 `#Preview` mock을 데모 타깃으로 승격한 형태).
- `fetchMyFeeds`/`fetchUserFeeds` 응답(`UserFeedResponse`, FeedData)은 작성자 닉네임/프로필 이미지를 내려주지 않는다(서버 스펙). `SosoFeedViewModel`이 `ProfileDomain.LoadProfileUseCase`로 프로필을 따로 조회해 `TotalFeed.author`를 다시 조립해 채운다(`applying(_:to:)`). `TotalFeed.author`가 `private(set)`이라 직접 mutate 불가 — **`TotalFeed.replacingAuthor(_:)`로 작성자만 바꾼 사본을 만든다**(#317). ⚠️ 예전엔 공개 `init`으로 다시 조립했는데, 기본값이 `nil`인 `connectedCollection`을 빠뜨려도 컴파일러가 못 잡아 **내 피드 셀의 컬렉션 행만 조용히 사라졌다**(서버·매퍼는 정상이라 실측 진단 로그로야 찾았다). 목록 항목을 VM에서 `TotalFeed(...)`로 재조립하지 말고 도메인 사본 메서드(`replacingAuthor`·`preservingLikeState`·`updated(from:)`)를 쓸 것.
  - ⚠️ 이 조회 결과는 `cachedMyProfile`에 VM 생존 기간 내내 캐시된다(탭 전환마다 재조회하지 않기 위함) — **`.pullToRefresh`가 이 캐시도 함께 `nil`로 무효화한다**(2026-09-08). 안 그러면 프로필 편집 후 이 화면으로 당겨서 새로고침해도 목록은 최신인데 작성자 닉네임/프로필 이미지만 편집 전 값으로 계속 붙는다 — 탭 전환·필터 전환 등 다른 `reloadFromScratch` 경로는 이 캐시를 그대로 재사용한다(전체 최신화가 계약인 pull-to-refresh만의 예외).
- 이 조합 로직 때문에 FeedFeature가 `ProfileDomain`(다른 최상위 도메인)을 직접 의존한다 — Domain 레이어 규칙상 Domain끼리는 `BaseDomain` 외 서로 의존 못 하므로, 이런 두 도메인 조합은 Feature(ViewModel) 레벨에서 한다.
- `MyFeedOption.sortType`은 genres/visibilityType과 달리 필터 시트의 draft→`applyMyFeedFilter` 커밋 흐름을 타지 않는다. `WSSSortButton` 탭이 `.toggleMyFeedSort`로 `state.myFeedOption`을 즉시 갱신하고 바로 재조회한다(시트를 열 필요 없음) — 필터 시트가 열릴 때 draft가 `resetMyFeedFilterDraft`로 이 값도 그대로 복사해가므로 두 경로가 어긋나지 않는다.
- `state.myFeedOption.genres` 기본값은 "전체 선택" UX를 `NovelGenre.myFeedFilter`(필터 시트에 보이는 장르 전부) + `includesUncategorized: true`로 표현한다(연결 작품 없는 내 피드까지 포함). FeedData는 이를 그대로 명시적 장르 필터로 보낼 뿐 정규화하지 않는다 — 카테고리 칩(장르+"그 외")을 전부 해제하면 `MyFeedOption.genres == []`가 되고 FeedData의 `genres.isEmpty ? nil : genres`가 이를 무필터로 해석해 전체 목록이 온다. **이는 의도된 동작**(빈 선택 = 무필터)이라 공개/비공개 체크박스와 달리 최소 1개 선택 가드를 두지 않는다. ⚠️ **기본값을 `NovelGenre.allCases`로 되돌리지 말 것** — 시트에 없어 끌 수도 없는 장르가 서버 쿼리에 실린다. 시트에 장르를 추가할 땐 `myFeedFilter`만 고치면 기본값도 따라온다. ⚠️ 단 시트 높이는 칩 3줄에 맞춘 고정값(514)이라, 칩이 4줄이 되면 제목·버튼이 위아래로 잘린다 — 줄 수가 바뀌면 `MyFeedFilterSheet`의 detent도 함께 조정할 것(#329, SE·iPhone 15·15 Plus 실측).
- **피드 셀 threedots 드롭다운**(`SosoFeedView.feedMenuContext`)은 `NovelDetailFeature`의 같은 패턴을 참고했지만 좌표공간 태깅 위치가 다르다 — `NovelDetailView`는 몰입형 헤더라 `ScrollView` 자체에 `coordinateSpace(name:)`를 걸고 `ignoresSafeArea`로 화면 최상단과 맞춘다. `SosoFeedView`는 일반 화면(시스템 safe area 존중)이라 그 방식 대신 **루트 `ZStack`에 직접 `coordinateSpace(name: feedMenuSpaceName)`를 건다** — 셀 앵커(탭별 `myFeedCellTopYs`/`sosoFeedCellTopYs`)와 오버레이(`feedMenuOverlay`)가 같은 루트의 형제이므로 이러면 별도 오프셋 계산 없이 좌표가 바로 맞는다. 이 화면에 몰입형 헤더 같은 걸 얹게 되면 이 가정이 깨지니 재검토할 것.
- 피드 삭제/신고 확인·완료 알럿은 `WSSComponent`의 공용 `WSSAlertType`(`deleteMyFeed`/`reportSpoilerContent`/`reportImproperContent`/`receivedReportSpoilerContent`/`receivedReportImproperContent`) 5종을 그대로 재사용한다 — `NovelDetailFeature`와 동일한 타입을 공유하므로 카피를 바꾸려면 두 Feature 모두에 영향이 간다.
- **소소피드 옵션(전체글/추천글)·내 피드 필터(장르/공개여부/정렬) 전환 시 스크롤이 이전 위치에 남는 문제**는 각 탭 `ScrollView`에 `.id(scrollIdentity(for:))`를 걸어 해결한다 — 그 탭의 자기 축(내 피드=genres/includesUncategorized/visibilityType/sortType, 소소피드=옵션)만 문자열로 합친 값이라 그중 하나가 바뀌면 SwiftUI가 그 탭 ScrollView만 "새 뷰"로 취급해 스크롤 오프셋을 버리고 최상단부터 다시 그린다(**탭 축은 일부러 없다** — 탭 전환은 스크롤 보존이 계약, 위 화면 동작 계약 참고). 배열 교체 자체는 `reloadFromScratch`가 하므로, 이 `.id()`는 순수하게 "화면(스크롤 위치)"만 리셋하는 역할이다. 재진입·당겨서 새로고침에선 어느 축도 안 바뀌어 스크롤이 유지된다. **새 필터 축을 추가하면 그 탭 `scrollIdentity(for:)`에도 반영해야** 그 축 변경 시에도 스크롤이 리셋된다. 작성 완료 재로드는 이 장치를 안 탄다 — 두 목록을 통째로 비워 로딩/빈 분기로 갈아타므로 ScrollView가 내려갔다 새로 서며 자연히 리셋된다(예전 `listGeneration` 항은 #256에서 제거).
- ⚠️ **두 탭 리스트 상시 mount(2026-09-09)의 파생 함정 2개** — ① 셀 상단 y 실측(`myFeedCellTopYs`/`sosoFeedCellTopYs`)은 **탭별 딕셔너리로 분리**돼 있다. 내 글은 같은 feedId가 양쪽 리스트에 동시에 있어, 한 딕셔너리로 합치면 숨은 리스트의 GeometryReader가 보이는 쪽 threedots 앵커를 덮어써 드롭다운이 엉뚱한 y에 뜬다. ② `.loadMore(FeedTab)`은 발화한 탭을 실어 보내고 VM이 `tab == state.selectedTab`이 아니면 버린다 — 숨은 리스트도 레이아웃은 살아 있어서, 삭제(`removeCell`)로 셀이 밀려 올라오며 숨은 쪽 마지막 셀이 새로 실현되면 onAppear가 발화하는데, 가드가 없으면 그게 **현재 탭**의 다음 페이지를 당겨버린다. 숨은 리스트에 상호작용/실현 부수효과가 있는 장치를 새로 달 땐 이 두 사례처럼 "어느 탭에서 온 신호인지"를 항상 판별할 것.
- ⚠️ **"탭바 현재 탭 재탭 → 목록 최상단"은 SwiftUI 자동 기능에 맡기지 못하고, 명시 신호 + 미끼 2단계로 구현한다**
  (상시 mount의 파생, #261 후속 — iPhone 17 Pro Max/iOS 26 시뮬레이터 로그인 세션 실측 완료). 자동 스크롤-투-탑은
  화면 안 **첫 번째 ScrollView 하나**에만 걸리는데, 상시 mount라 **먼저 선언된 `.myFeed`에** 걸려 (1) 소소피드에선
  헛돌고 (2) 내 피드는 **숨어 있어도(opacity 0)** 재탭마다 리셋된다(자동 동작이 투명한 뷰도 후보로 잡는다는 뜻 —
  이게 미끼가 통하는 근거이기도 하다). 그래서:
  - **① 명시 신호**: App `MainTabView`가 커스텀 `TabView(selection:)` Binding으로 재탭을 감지해(**iOS 26에서도
    setter가 같은 값으로 발화함을 실측 확인**) `scrollToTopSignal`(증가 카운터)을 `FeedRootView`→`makeSosoFeedView`
    →`SosoFeedView`로 흘려보내고, 각 리스트 `ScrollViewReader`+최상단 0높이 앵커가 받아 **`viewModel.state.selectedTab
    == tab` 가드로 보이는 서브탭만** 올린다(숨은 쪽도 onChange를 받지만 가드가 막는다 — 안 막으면 그 탭 스크롤 깊이
    보존 계약이 깨진다).
  - **② 미끼 ScrollView**(`automaticScrollToTopDecoy`, `FeedListSection` ZStack 맨 앞): ①만으론 자동 동작이 여전히
    내 피드를 리셋하므로, **자동 동작이 첫 ScrollView만 잡는 성질을 역이용**해 투명·빈 ScrollView를 실제 두 리스트보다
    먼저 둬 자동 동작을 흡수시킨다. 그러면 진짜 두 리스트는 오직 ①의 명시 신호로만 움직인다. 미끼는 전체 크기·`opacity 0`
    ·스크롤 가능한 콘텐츠(자동 동작의 유효 대상이 되게)를 갖되 터치·접근성에서 빠진다. **이 미끼를 지우면 "내 피드는
    재탭마다 항상 최상단으로 리셋"이 재발한다**(#261 실측).
- 피드 셀 좋아요 버튼은 `feedRow`에서 `WSSFeadView`의 `likeButtonTapped`로 `.toggleLike(feed.feedId)`를 발화한다 — 낙관 반영/실패 롤백은 `SosoFeedViewModel.toggleLike`(엔티티 `TotalFeed.toggleLike()` 사용) 참고.
- ⚠️ **피드 셀 연결 작품 별점(`WSSLinkNovel.novelRating`)은 "글쓴이 별점"이지 작품 전체 평점이 아니다** — `feedRow`가 `ConnectedNovel.rating`을 넘길 때 `?? 0`으로 뭉개지 말고 **옵셔널 그대로** 넘긴다(없거나 0이면 셀이 별점 표기를 생략, 상세 `FeedDetailLinkNovelBlock`의 `if feedWriteUserRating > 0`과 같은 규칙). 상세 다녀와서 복귀할 때 이 별점이 전체 평점으로 바뀌던 버그(#261 후속, 2026-09-11)와 목록/상세 API 필드명 불일치(목록=`novelRating`, 상세=`feedWriterNovelRating`)의 전말은 `FeedDomain/CLAUDE.md`의 `TotalFeed.updated(from:)` 항목이 정본. 같은 셀을 쓰는 타유저 피드(UserPage)·작품 상세 피드 탭도 동일.
- **셀 제거(`removeCell` — 삭제·셀 동기화의 notFound/forbidden)는 "n개의 기록" 헤더(`myFeedsTotalCount`)도 함께 내린다** — 안 내리면 다 지워도 헤더만 옛 개수로 남는 모순이 생긴다(2026-09-09 실측 발견·수정). 로드된 `myFeeds`에 있던 것만 판별 가능한 best-effort고, 놓친 케이스는 당겨서 새로고침이 서버 값으로 복구한다.
- **화면 전환 의도는 `onRoute: (SosoFeedRoute) -> Void` 하나로 나간다**(#253 — 낱개 클로저 5개(`onFeedTapped`/`onCreateFeedTapped`/`onEditFeedTapped`/`onUserProfileTapped`/`onNovelTapped`)와 기본값 no-op을 통합·제거). 셀 탭(안쪽 인터랙션 제외)=`.feedDetail`, 프로필 탭(`Author.userId` nil이면 호출 안 함)=`.userProfile`, 연결 작품 배너=`.novelDetail`, 연필 아이콘=`.createFeed`, 내 글 "수정하기"=`.editFeed`. 정본은 `Sources/Navigation/SosoFeedRoute.swift`.
  - **내 글이면 프로필 탭 자체가 비활성화된다** — `feedRow`가 `WSSFeadView`에 `isProfileTappable: !feed.isMyFeed`를 넘긴다(내 프로필로 "이동"할 곳이 없어서, #196). 탭이 죽은 영역이 되는 게 아니라 그대로 행의 나머지 영역과 동일하게 피드 상세 진입으로 흘러간다 — 구현 방식은 `WSSComponent/CLAUDE.md`의 `isProfileTappable` 항목 참고. 소소피드 탭에 내 글이 섞여 나오는 경우(전체글/추천글)도 `feed.isMyFeed` 기준이라 탭과 무관하게 항상 맞게 적용된다.
  - ⚠️ **`FeedDetailView`(피드 상세, 목록과는 별개 화면)의 프로필 탭은 #197까지 `print`만 찍는 죽은 버튼이었다** — `makeSosoFeedView`가 처음부터 `onUserProfileTapped`를 가졌던 것과 달리, `makeFeedDetailView`엔 그 파라미터 자체가 없었다(사용자 리포트로 발견, 2026-08-28). 이제 `FeedDetailView`/`makeFeedDetailView` 둘 다 `FeedDetailRoute.userProfile`(#253 전엔 `onUserProfileTapped` 낱개 클로저)로 받고, `viewModel.isMyFeed`로 `isProfileTappable`을 계산해 `WSSFeadHeaderView`에 넘긴다 — 목록 화면과 동일한 계약이 됐다. 이 화면에 새 콜백형 진입점을 추가할 때 "Factory에 파라미터가 있다고 View까지 실제로 쓰는 건 아니다"를 전제로 짝을 맞춰 확인할 것.
  - ⚠️ **탈퇴 유저(`Author.userId == -1`) 판정은 `guard let userId = author.userId`(nil 체크)가 아니라
    `BaseDomain.Author.accessibleUserId`를 쓴다**(#197 후속, 2026-08-28) — 매퍼가 서버 `Int`를 항상
    `UserID`로 감싸 `userId`가 nil이 될 일이 없어, `SosoFeedView`/`FeedDetailView` 둘 다 nil 체크만
    하던 시절엔 죽은 가드였다(실제 탈퇴 유저는 `userId == -1`로 통과해버림). 이제 두 화면(+댓글) 모두
    `accessibleUserId`가 nil이면 이동 대신 `WSSToastType.unknownUser`("웹소소를 떠난 유저예요") 토스트를
    띄운다 — `SosoFeedViewModel`/`FeedDetailViewModel`에 각각 `isUnavailableUserToastPresented` +
    `userProfileUnavailableTapped`/`dismissUnavailableUserToast` 액션 쌍이 있다. `-1` 리터럴을 View에서
    다시 비교하지 말 것 — 센티널은 `Author` 안에 캡슐화돼 있다(`BaseDomain/CLAUDE.md` 참고).
- **`CommentRow`(`Sources/Comment/`)는 `userID: Int` 저장 프로퍼티 대신 `profileImageTapped: () -> Void`
  콜백만 받는다**(#197 후속, 2026-08-28 — 원래 `userID`는 표시에 안 쓰이고 죽은 `print` 안에서만 쓰였다).
  탈퇴 유저 판정(`Author.accessibleUserId`)은 호출자(`FeedDetailView`)가 하고 이 컴포넌트는 Domain 타입을
  모른다. **차단(blocked)/숨김(hidden) 댓글은 프로필 탭 자체를 비활성화한다**(내 댓글과 동일 취급, 사용자
  확정) — 두 상태에선 닉네임 자체가 "차단한 유저"로 가려져 나오는데 탭만 살아있으면 어색해서다.
  - ⚠️ **행 컨테이너는 `simultaneousGesture`가 아니라 평범한 `onTapGesture`다.** 프로필(`WSSFeadHeaderView`)·좋아요(`WSSFeedReactView`)가 안쪽 `Button`으로 승격되기 전엔 그 둘이 `onTapGesture`라 행의 "피드 상세 진입"을 `simultaneousGesture`로 걸 수밖에 없었는데, `simultaneousGesture`는 조상·자손을 **동시에** 발화시켜(하나가 이기는 구조가 아님) 프로필/좋아요를 눌러도 피드 상세로 같이 넘어가는 버그가 있었다(그 자리가 원래 no-op placeholder라 안 드러났다가 실제 콜백을 연결하며 드러남). 지금은 셀 안 서브 액션이 전부 진짜 `Button`이라 `Button`이 조상의 평범한 `onTapGesture`보다 우선한다 — 새 서브 액션을 이 화면에 추가할 땐 `onTapGesture`가 아니라 `Button`으로 만들 것(자세한 이유는 `WSSComponent/CLAUDE.md` 참고).
- **우상단 연필 아이콘 → 피드 작성 진입은 `onRoute(.createFeed)`**(#196에서 추가, #253부터 Route) — 호출자(App)가 `makeCreateFeedView`를 조립해 push/present한다.
- **`FeedFeatureFactory.makeCreateFeedView(connectedNovel: ConnectedNovel? = nil)`**(#197) — 작품 상세의
  "나도 한마디"/피드 탭 플로팅 버튼처럼 **이미 어떤 작품을 보고 있는 채로 작성 화면에 들어가는 경로**를
  위한 파라미터다. 값이 있으면 초기 draft(`FeedFeatureFactory.emptyDraft(connectedNovel:)`)가 그 작품이
  이미 연결된 상태로 시작한다 — `CreateFeedConnectNovelSheet`로 나중에 연결하는 흐름과 달리 화면이 뜨는
  시점부터 연결돼 있다. 우상단 연필 아이콘처럼 특정 작품 맥락이 없는 진입점은 `nil`(기본값)을 그대로 둔다.
- **`onSubmitted()`**(#236, `makeCreateFeedView`/`makeEditFeedView` 공통, **필수 파라미터 — 기본값 없음**) — 작성/수정 제출
  **성공**으로 닫힐 때 dismiss 직전 발화(취소로 닫힐 땐 안 부른다 — `.submitted` 전이에서만). "작성 완료!"
  토스트는 이 화면이 dismiss되므로 App의 크로스스크린 피드백 채널이 복귀 화면 위에 띄운다(V1 `feedEdited`
  알림 parity — V1처럼 작성·수정 모두 발화한다). 기본 no-op을 일부러 안 둔 이유: 작성 조립이 탭 Root 4곳에
  복제돼 있어 기본값이 있으면 새 조립 지점이 완료 토스트를 말없이 빼먹어도 컴파일이 통과한다(#236 리뷰).
- **"수정하기" 계열 드롭다운(피드 상세·목록 셀 둘 다 "수정하기"/"삭제하기"로 통일, #255 QA — 예전엔 피드
  상세만 "수정"/"삭제"로 짧아 목록 셀과 문구가 갈렸다)은 전부 대상 `FeedID`만 콜백으로 넘긴다**(`.editFeed(FeedID)`
  라우트 — 목록은 `SosoFeedRoute`, 상세는 `FeedDetailRoute`) — 이전 화면에서 데이터를 미리 준비하지 않고, App이
  `FeedDetailAssembly.makeEditFeedView(feedID:dependencies:)`로 곧장 화면을 전환한다(#197, 빠른 전환 우선 —
  "누르자마자 로딩 화면이 잠깐 보였다 수정 화면으로 또 전환"되는 이전 방식은 화면이 두 번 깜빡여 UX상
  되돌렸다). 실제 로드는 `CreateFeedViewModel` 자신이 한다(아래 항목).
- **`CreateFeedViewModel`은 `mode == .edit`이면 `.load`(View `onAppear`) 시 스스로 대상 피드를 불러온다** — `loadFeedDetailUseCase: LoadFeedDetailUseCase?`(작성 모드에선 `nil`)로 `FeedDetail`을 조회하고, 첨부 이미지는 URL만 있어(서버가 바이트를 안 돌려줌) `URLSession`으로 미리 받아 `draft`/`attachedImageDatas`를 채운다(`loadForEdit`, 서버 수정 API가 전체 교체 방식이라 기존 이미지를 유지하려면 필요 — `FeedDomain/CLAUDE.md`의 `EditFeedUseCase` 항목 참고). 로드 중엔 `state.isLoadingForEdit`로 `CreateFeedView`가 로딩 오버레이 + `allowsHitTesting(false)`를 걸어 **사용자가 로드 완료 전에 draft를 건드릴 수 없게 막는다** — 이 가드가 없으면 로드가 사용자의 진행 중 편집을 덮어쓸 수 있다. `hasLoadedForEdit` 가드로 재진입 시 재요청하지 않는다.
  ⚠️ **`.load`가 스폰하는 `Task`는 `[weak self]`로 감싼다**(#197 PR 리뷰에서 발견 — 처음엔 강한 캡처였다) — 없으면 화면이 로드 완료 전에 닫혀도 `Task`가 VM을 계속 붙잡고 있다가 완료 시점에 이미 죽은 화면의 `state`에 쓰게 된다. `CollectionFeature.CreateCollectionViewModel.loadForEdit`(동일 패턴이라 서로 참조하는 사이)가 처음부터 이 가드를 갖고 있었다 — 두 화면 중 하나만 고칠 게 아니라 앞으로도 짝을 맞출 것.
- ⚠️ **`CreateFeedViewModel`의 `draft.attachedImages`와 `attachedImageDatas`는 키가 어긋나도 에러 없이 조용히 이미지가 빠진다** — 제출 시 `draft.attachedImages.compactMap { state.attachedImageDatas[$0] }`(`CreateFeedViewModel.swift`)로 매핑하는데, `compactMap`이라 `attachedImages`의 `AttachedImageID`가 `attachedImageDatas`에 없으면 그 이미지만 매핑에서 빠지고 나머지는 정상 제출된다(크래시도, 로그도 없음). `loadForEdit`은 같은 루프에서 `draft.addImage(id)`와 `attachedImageDatas[id] = data`를 1:1로 채워 이 함정을 피한다 — 두 값을 채우는 새 코드를 추가할 땐 같은 방식으로 짝지어 채울 것.
- **`CreateFeedView`는 `submitState == .submitted`가 되면 `.onChange`로 자동 `dismiss()`한다**(작성·수정 공용, #197) — 제출 완료 후 사용자가 직접 뒤로가기를 누를 필요가 없다. 작성/수정 모드를 구분하지 않는 이유는 `submitState`가 두 모드가 공유하는 단일 상태라서다.
- **작성/수정 성공 시 앱스토어 평점 요청**(#221 재도입) — `CreateFeedViewModel.submit()` 성공(`state.submitState = .submitted`) 직후 `recordEngagementAndGateReview()`가 `AppReviewRequestUseCase`(BaseDomain, 감상평과 **공유** → 앱 전역 게이트)에 참여를 기록하고, 게이트(누적 참여 ≥ 임계치 AND 이번 버전 미요청)를 통과하면 `state.shouldRequestReview = true`. 실제 프롬프트는 `CreateFeedView`가 `import StoreKit` + `@Environment(\.requestReview)`로 띄운다 — ⚠️ **`submitState == .submitted` onChange에서 `dismiss()`보다 먼저 `requestReview()`를 부른다**(화면 pop 후에도 밑 화면 위로 정상 표시됨, 시뮬레이터 실측 확인). 작성·수정 모두 이 단일 `.submitted`를 지나므로 둘 다 카운트되지만 게이트가 버전당 1회로 수렴한다. V1은 성공마다 무조건 호출했으나 "무분별 호출 금지"로 게이트를 얹었다.
- **"완료" 버튼(`canSubmit`)은 내용이 비어있지 않은 것과 별개로, 기준 draft(수정 모드는 `loadForEdit` 완료 시점, 작성 모드는 빈 draft) 대비 저장할 변경이 있어야(`hasChanges`) 활성화된다**(사용자 확정, #197). #317부터 이 판단은 도메인 `FeedDraftBaseline.hasChanges(_:)`가 한다(VM은 `baseline`만 들고 위임 — 사용 불가 컬렉션을 비운 수정은 그대로여도 변경으로 치는 규칙 포함) — 수정 모드에서 아무것도 안 바꾸고 "완료"를 누를 수 있으면 안 된다는 요구. `FeedDraft`/`ConnectedNovel`이 이 비교를 위해 `Equatable`을 준수한다(합성 비교로 충분 — `attachedImages`는 ID 목록이라 이미지 추가/삭제도 이 비교에 자연히 걸린다). 작성 모드는 별도 분기 없이도 항상 성립한다(빈 draft와 달라지는 순간 자연히 `hasChanges == true`). 로드 중(`isLoadingForEdit == true`)엔 `state.draft`가 아직 placeholder라 기준 draft와 같아 자연히 비활성 상태를 유지한다.
- **`FeedDetailLinkNovelBlock`(연결 작품 배너)의 표지는 `WSSNovelCoverImage`가 항상 `.fill`로 통일되며(#237,
  `WSSComponent/CLAUDE.md` 참고) 원본을 안 자르고 보여주던 이전 동작(`.fit`)에서 크롭 표시로 바뀌었다** —
  `aspectRatio: Metric.coverAspectRatio`(86/123, 로컬 파일 상수)로 넘겨 컴포넌트가 내부에서 크기·클립을
  전부 처리한다(밖에서 `.frame`+수동 `.clipped()`를 거는 방식은 쓰지 않는다 — `WSSComponent/CLAUDE.md`의
  "누가 프레임을 정하느냐" 원칙대로 `aspectRatio` 모드에선 컴포넌트가 프레임 소유자).
- **피드 첨부 이미지(`FeedDetailAttachImageBlock`·`FeedDetailImageViewer`)는 `WSSFeedImageView`가 아니라
  raw `WSSAsyncImage`를 쓴다**(#244) — `WSSFeedImageView`는 "썸네일 1장 + 개수 배지"인 **목록 셀
  미리보기** 전용(`WSSFeadView`가 씀)이고, 이 둘은 첨부를 전부 그리드/확대로 펼치는 다른 화면이라
  맞지 않는다. 원래 raw `AsyncImage`였던 걸 반복 렌더·확대 시 placeholder 번쩍임을 없애려 공유 캐시
  래퍼(`WSSAsyncImage`)로만 옮긴 것이니 **`WSSFeedImageView`로 통합하려 하지 말 것**(표지/프로필처럼
  정형 래퍼가 안 맞는 자리라 raw `WSSAsyncImage`가 맞다 — `WSSComponent/CLAUDE.md`). 첨부 블록은
  `isLoading`으로 로딩 중 `ProgressView`/실패 시 기본 썸네일을 구분하고, 확대 뷰는 구분 없이 `ProgressView`.
- **저장 시 서버가 연결 컬렉션을 거부하면(`SubmitFeedError.unavailableCollection`) 작성 화면은 컬렉션 연결을 풀고 "연결할 수 없는 컬렉션이에요" 토스트를 띄운 뒤 `submitState`를 `.idle`로 되돌린다**(기획 확정, #317) — 바로 다시 저장할 수 있게. 이 토스트는 `isUnavailableCollectionToastPresented`로 따로 든다: 기존 `showToast`는 `validationError`에서 파생되는 값이라(`presentValidationError`가 매 액션마다 다시 계산) 저장 실패를 거기 섞으면 다음 액션에 꺼진다.
