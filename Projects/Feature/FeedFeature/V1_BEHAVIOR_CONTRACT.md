# FeedFeature — V1 동작 계약 (V1 Behavior Contract)

> **이 문서는 무엇인가** — 운영 중인 **V1**(`Team-WSS/WSS-iOS`, UIKit·RxSwift)의 피드 화면들(목록·상세·작성/수정)이
> **실제로 어떻게 동작했는지**를 코드에서 추출한 목록이다. V1은 "실제 운영으로 검증된 동작 기준"이고,
> V2가 이 각각을 **유지했는지 / 일부러 바꿨는지 / 삭제했는지**를 나중에 사람이 한 번에 점검하기 위한 재료다.
> (#205 축 C의 C1 산출물. 이슈 #222.)
>
> **이 문서가 아닌 것** — V2 화면의 정본 계약이 아니다. V2의 "코드만 봐선 모르는 것"은 여전히
> [`CLAUDE.md`](CLAUDE.md)가 정본이다. 이 문서는 **V1 기준으로 훑은 것**이고, 분류는 **초안**이다.
>
> 추출 당시(2026-08) "배선 진행 중(WIP)"이던 목록 화면의 화면 전환(작성·상세·프로필·작품)은 이후
> **전부 배선 완료**됐다(#196·#197·#253 — `SosoFeedRoute`/`FeedDetailRoute` + App 4탭 Root 조립).
> 아래 항목의 ✅/🔧 배지가 그 이후 상태를 반영한다. 아직 남은 미구현은 **목록 화면의 로드 실패 표현·
> 인증 만료 라우팅**뿐이다(본문 1.4 배지가 현황 정본).

## 읽는 법 · 분류 범례

각 동작에 **초안 분류 배지**가 달려 있다. 나중에 사람이 와서 배지를 확정하고(바꾸면 바꾸고) 한 줄 근거를 남긴다.

| 배지 | 뜻 | 사용자가 할 일 |
|---|---|---|
| ✅ **Keep** | V2가 **같은 관찰 동작**을 유지(구현·구조는 달라도 됨) | 맞으면 그대로 |
| 🔧 **Improve** | V2가 V1의 버그·한계를 **의도적으로 고침**(근거 있음) | 근거 확인 |
| 🗑 **Delete** | V2가 **의도적으로 제거**한 동작 | 정말 버릴지 확인 |
| ❓ **Unknown** | 회귀일 수도, 의도일 수도, 미구현일 수도 — **판정 대기** | **판정 필요** — 2026-08-28 기준 **0건**(전부 판정 완료) |

- 회귀 후보였던 항목(판정 완료)과 눈에 띄는 🔧/🗑는 [0 점검 대기 요약](#0-점검-대기-요약)에 모아뒀다.
- 근거는 **`repo@commit + 내부 경로`**로 남긴다(머신마다 다른 절대경로 금지). V1 스냅샷 기준 커밋: **`Team-WSS/WSS-iOS@eefcb9b2`**.
- V1 경로 접두사 생략형: `…/Feed/` = `WSSiOS/Source/Presentation/Feed/Feed/`, `…/FeedDetail/` = `WSSiOS/Source/Presentation/FeedDetail/`, `…/FeedEdit/` = `WSSiOS/Source/Presentation/FeedEdit/`.

## 화면 매핑 (V1 → V2)

| V2 (이 모듈) | V1 원본 | 성격 차이 |
|---|---|---|
| `Sources/SosoFeed/SosoFeedView.swift`+VM (내 피드/소소피드 목록) | `…/Feed/FeedViewController/FeedViewController.swift`(탭 컨테이너)·`FeedPageContentViewController.swift`·`FeedPageContentViewModel/FeedPageContentViewModel.swift` | **V1은 3-page `UIPageViewController`**(내 피드/소소전체/소소추천), V2는 탭 2개+옵션 전환 — 두 리스트를 `ZStack`에 상시 mount해 탭별 스크롤까지 보존(2026-09-09) |
| `Sources/SosoFeed/MyFeedFilterSheet.swift` (내 피드 필터 시트) | `…/Feed/Filter/FeedFilterViewController/FeedFilterViewController.swift` | 장르 + 공개/비공개 필터 |
| `Sources/FeedDetail/FeedDetailView.swift`+VM (피드 상세) | `…/FeedDetail/FeedDetailViewController/FeedDetailViewController.swift`·`FeedDetailViewModel/FeedDetailViewModel.swift` | 상세+댓글. RxSwift 다중 스트림 → 구조적 동시성 |
| `Sources/CreateFeed/CreateFeedView.swift`+VM (피드 작성/수정) | `…/FeedEdit/FeedEditViewController/FeedEditViewController.swift`·`FeedEditViewModel/FeedEditViewModel.swift` | **V1은 작성/수정 겸용 VC**, V2도 `Mode(create/edit)` 겸용 |
| `Sources/CreateFeed/ConnectNovelSheet/CreateFeedConnectNovelSheet.swift` (작품 연결 검색) | `…/FeedEdit/FeedEditViewController/FeedNovelConnectModalViewController.swift`·`FeedNovelConnectModalViewModel.swift` | 작품 검색 후 연결 |

> **피드 셀 UI 자체**(`WSSFeadView`)와 좌표계 드롭다운은 V2에서 `WSSComponent`로 승격됐다. V1 `…/Base/FeedList/*`(공용 피드 리스트 셀)에 대응 — 셀 내부 렌더 함정은 이 문서 범위 밖(WSSComponent 정본).

---

## 0. 점검 대기 요약

> **판정 상태(2026-09-09 갱신)**: 아래 항목의 배지는 본문 각 절의 확정 배지와 일치한다. **판정 대기 0건**.
> 추출 당시 "미배선(WIP)"이던 라우팅·prefill·카운트류는 이후 배선·구현 완료돼 ✅로 갱신됐다(각 항목 참조).
> 아직 결정만 되고 구현이 남은 것은 목록 화면의 **로드 실패 표현·인증 만료 라우팅**(본문 1.4의 🔨/🔧
> 배지가 현황 정본 — `FeedFeature/CLAUDE.md` 주의사항의 `errorMessage` 죽은 상태 항목 참조).

**되살리기/고치기로 결정 → 구현 대기 (`docs/TODO.md` 12절)**

1. 🔨 **목록 로드 실패 표현** (회귀 확정) — V1도 목록 실패 UI가 없었지만 **V2 Feature 계약(#195)대로 전면 `NetworkErrorView`+재시도로 표현**하기로 결정(V1 답습 안 함, 계약 우선). → [1.4](#14-빈-화면에러로딩)
2. 🔧 **인증 만료 라우팅 추가** — V2 목록/상세 VM에 `requiresAuthentication`/`onAuthenticationRequired`가 없다. Library식 라우팅 추가. → [1.4](#14-빈-화면에러로딩)
3. 🔨 **댓글 전송/삭제 조용한 실패 표면화** (회귀 확정) — `createComment`/`editComment`/`deleteComment`/`deleteFeed`의 빈 `catch {}` 4곳. "네트워크 지연" 토스트+버튼 재활성 복원. → [3.4](#34-댓글-작성수정삭제)
4. 🔧 **댓글 500자 제한 복원** — V1 하드컷, V2 무제한(서버 거부 위험). → [3.4](#34-댓글-작성수정삭제)
5. 🔧 **피드 좋아요 햅틱 복원** — V1 목록 좋아요에 light impact, V2 없음(정렬 토글엔 있음). → [1.5](#15-좋아요리액션)
6. ✅ **작성/수정 성공 후 앱 리뷰 요청 재도입 (#221 구현 완료)** — 참여 임계치+버전 게이트로 타이밍을 재설계해 재도입(감상평과 공유). → [4.3](#43-작성수정-완료저장)

**배선 완료 (추출 당시 미배선이던 것 — 이후 구현·배선됨)**

7. ✅ **구현 완료(#196·#253)** — **목록 화면 전환 4종** — 셀→상세·프로필→유저·연결작품→상세·작성 버튼→작성이 전부 `SosoFeedRoute`(`.feedDetail`/`.userProfile`/`.novelDetail`/`.createFeed`/`.editFeed`)로 App `FeedRootView`(및 각 탭 Root)에 배선됐다. → [1.6](#16-상호작용네비게이션)
8. ✅ **구현 완료(#197 후속)** — **프로필 탭 → 유저 페이지 / 탈퇴 유저 처리** — 목록·상세·댓글 모두 `Author.accessibleUserId == nil`이면 이동 대신 `WSSToastType.unknownUser` 토스트(`-1` 센티널은 `BaseDomain.Author`에 캡슐화). → [1.6](#16-상호작용네비게이션)·[3.6](#36-상호작용네비게이션-상세)
9. ✅ **Keep(레포 공통 확정과 동일 해소)** — **셀 선택 더블탭 가드** — V1 throttle(1s/500ms) 대신 서버 호출류는 VM Task 슬롯 가드, 화면 전환 중복 push는 `NavigationStack`이 막는다(NovelDetail·서재·홈과 같은 2026-08-28 확정 결론). → [1.6](#16-상호작용네비게이션)
10. ✅ **구현 완료(#197)** — **수정 기존 이미지 prefill** — `initialDraft` 주입 계약을 폐기하고 수정 화면(`CreateFeedViewModel`)이 `feedID`로 스스로 상세를 로드, 첨부 이미지는 `URLSession`으로 내려받아 채운다(V1의 Kingfisher prefill과 같은 관찰 동작). → [4.1](#41-진입prefill)
11. ✅ **구현 완료(#236·#256)** — **작성 성공 후 dismiss·목록 갱신·완료 피드백** — dismiss는 `.submitted` onChange(#197), 목록 갱신은 **피드 탭 연필 작성 성공 복귀 시 탭 Root 로컬 Binding 신호로 두 목록 초기 로드식 리셋**(#256 — #236의 "push 재진입 조용한 재조회"를 대체), 완료 토스트는 App `CrossScreenFeedback` 채널의 `onSubmitted` seam(#236). → [4.3](#43-작성수정-완료저장)·[3.6](#36-상호작용네비게이션-상세)
12. ✅ **구현 완료(#256)** — **빈 화면 "피드 작성" CTA** — `WSSEmptyView(type: .myFeed)`의 액션이 우상단 연필과 같은 `onRoute(.createFeed)`로 배선됐다. → [1.4](#14-빈-화면에러로딩)

**의도적 변경 (확인 완료)**

13. 🔧 **미분류(연결 작품 없는 내 피드) 필터** — V1 `etc` case → V2 `includesUncategorized: Bool` 별도 필드 + Data가 `"etc"` sentinel 부착(FeedDomain/CLAUDE.md:18 오탐 방지). → [2.2](#22-장르-필터)·[부록](#부록-a-서버-요청-파라미터-매핑-c2-비교-재료)
14. 🗑 **Amplitude 이벤트 제거** — 피드 진입·작성·좋아요·신고 등. 홈·리뷰와 함께 횡단 재도입 대상(12절). → [5](#5-부수-작업-v1이-피드에서-하던-것들)
15. ✅ **구현 완료(#236 — App 크로스스크린 피드백 채널)** — **`BlockUser`/`feedEdited` 알림 토스트** — V1의 싱글톤 `NotificationCenter` 배관 대신 App `CrossScreenFeedback` 채널(콜백 seam)이 차단·작성/수정 완료·평가 완료 토스트를 복귀 화면 위에 띄운다. → [5](#5-부수-작업-v1이-피드에서-하던-것들)

**추가 확정 (2026-08-28 사용자) → 전부 구현 완료**

16. ✅ **구현 완료** — **내 피드 개수 표시 출처 → 서버 `feedsCount` 사용** — `SosoFeedViewModel.myFeedsTotalCount`가 `page.totalCount`(서버 전체 개수)를 반영하고 View가 이를 우선 표시한다(없으면 배열 길이 폴백). → [1.3](#13-정렬내-피드-카운트)
17. ✅ **구현 완료(#197)** — **수정 "변경 감지" 게이트 복원** — `canSubmit`이 내용 비어있지 않음 + 기준 draft 대비 `hasChanges`(#317부터 도메인 `FeedDraftBaseline`)를 함께 본다(내용·스포일러·공개·연결작품·이미지 어느 것이든 바뀌어야 활성 — `FeedDraft: Equatable` 합성 비교). → [4.3](#43-작성수정-완료저장)
18. ✅ **구현 완료(#222 복원)** — **댓글 전송 버튼 무변경 재전송 가드 복원** — `FeedDetailView.isCommentSendEnabled`가 "비어있지 않고 수정 모드면 원본과 다름"을 계산해 `FeedDetailCommentInputBar`에 넘긴다. → [3.4](#34-댓글-작성수정삭제)

(나머지는 대부분 ✅ Keep 또는 문서화된 🔧 Improve.)

---

## 1. 피드 목록 (내 피드 / 소소피드)

원본: `…/Feed/FeedViewModel/FeedPageContentViewModel.swift`, `…/Feed/FeedViewController/FeedViewController.swift`·`FeedPageContentViewController.swift`

### 1.1 탭 구조·진입·재조회

- ✅ **Keep** — 상단 탭 2종(**내 피드 / 소소피드**), 소소피드 선택 시 하위 옵션 2종(**전체글 / 추천글**)이 추가로 뜬다.
  - V2: `FeedTab(myFeed/sosoFeed)` + `SosoFeedOption(all/recommended)`. 소소피드일 때만 옵션 칩 노출.
  - 근거: V1 `FeedViewController.swift:20-21`,`102-120`, `FeedTab.swift:10-53` · V2 `SosoFeedView.swift:198-245`, `SosoFeedViewModel.swift:18-31`
- 🔧 **Improve (수단)** — V1은 화면을 **`UIPageViewController` 3페이지**(내피드/소소전체/소소추천 각각 별도 VC+VM)로 만들고 좌우 스와이프는 막았다(탭 버튼으로만 전환). V2는 **단일 VM**이 두 배열을 들고, View가 두 탭 리스트를 ZStack에 상시 mount해 보이는 쪽만 켠다(2026-09-09 — 페이지 VC를 갈아타지 않던 V1처럼 탭별 스크롤 상태가 산다). 관찰 동작(탭 누르면 그 목록)은 같다.
  - V2: `state.myFeeds`/`state.sosoFeeds` + `tabList(for:)` 상시 mount.
  - 근거: V1 `FeedViewController.swift:28-31`,`207-229`(3 VC 생성·스크롤 잠금) · V2 `SosoFeedView.swift`(`FeedListSection`/`tabList`), `SosoFeedViewModel.swift:33-34`
- 🔧 **Improve** (확정 2026-09-09) — **탭 전환 재조회는 하지 않는다.** V1은 탭을 바꾸면 그 페이지를 처음부터 다시 채웠지만(페이징 리셋+재조회), V2는 이미 세운 탭이면 캐시를 그대로 보여주고 **탭별 스크롤 깊이까지 보존**한다(첫 진입·작성 복귀 후 첫 전환만 로드). **옵션(전체글/추천글)·필터/정렬 전환은 V1대로 처음부터 다시 채운다**(진행 중 로드 취소+재대입, 같은 값 재선택은 무시 — 2026-09-03, 그 탭만 `.id(scrollIdentity(for:))`로 최상단 리셋).
  - V2: VM `selectTab`이 `hasLoaded(tab)`이면 재조회 생략 / `selectSosoFeedOption` 등은 `reloadFromScratch`.
  - 근거: V1 `FeedPageContentViewModel.swift:282-288`(`resetFeedPagingState`+refresh), `:370-375` · V2 `SosoFeedViewModel.swift`(`selectTab`), 정본은 `CLAUDE.md` 화면 동작 계약
- ✅ **Keep + Improve** (확정 2026-09-03: V1처럼 재진입 재조회 없음, 대신 다녀온 셀만 동기화) — V1 각 페이지 VC는 `viewDidLoad`에서 1회 `reloadFeed`만 한다(진입 시 로드). **`viewWillAppear` 재조회는 없다** — 피드 작성/수정 후 목록 갱신은 위 `feedEdited` 알림(5)이나 탭 재선택으로만 일어났다.
  - V2: `SosoFeedView.onAppear → .load`는 탭별 첫 페이지를 세운 뒤엔 **목록을 다시 받지 않고**, 목록에서 들어갔던 피드(셀 탭·"수정하기")만 복귀 시 피드 상세 API로 그 셀을 교체한다(삭제·숨김이면 제거 — V1엔 없던 개선, 스크롤·길이 보존). 전체 최신화는 당겨서 새로고침. 피드 탭 연필 작성 성공 복귀는 두 목록을 처음부터 다시 채운다(#256 — 탭 Root 로컬 Binding 신호. V1 `feedEdited` 전역 알림과 달리 작품 상세 경유 작성은 이 목록에 신호를 보내지 않는다). V2 규약 "탭 콘텐츠는 복귀마다 갱신"의 명시적 예외(정본: `CLAUDE.md` 화면 동작 계약). 한때(#236) 복귀마다 커서 0·20개로 통째 재조회해 깊이 스크롤한 위치가 튀었던 것을 되돌린 것.
  - 근거: V1 `FeedPageContentViewController.swift:47-54` · V2 `SosoFeedView.onAppear`(`.load`) → `SosoFeedViewModel.load`/`syncVisitedFeeds`

### 1.2 목록 로드·페이지네이션

- ✅ **Keep** — **커서 페이지네이션**(`lastFeedId`): 마지막 피드의 `feedId`를 다음 페이지 커서로 넘기고, 첫 페이지는 커서 `0`. `isLoadable`이 true이고 진행 중(`isFetching`)이 아닐 때만 다음 페이지.
  - V2: `lastFeedID` 커서 동일(첫 페이지 `FeedID(0)`, `page.hasNext`로 더 있는지 판정, `!hasMore`면 무시). `Paginated<TotalFeed>`.
  - 근거: V1 `FeedPageContentViewModel.swift:21-23`,`92-107`,`231-255` · V2 `SosoFeedViewModel.swift:222-240`,`279-295`, `FeedDomain/CLAUDE.md`(lastFeedID 커서)
- ✅ **Keep** — 무한 스크롤(바닥 도달 시 다음 페이지 append).
  - V2: 수단 변경 — V1은 스크롤 오프셋 임계값(`offsetY + viewHeight >= contentHeight`, **여백 0 = 정확히 바닥**), V2는 `LazyVStack` 마지막 행 `onAppear` → `.loadMore`.
  - 근거: V1 `FeedPageContentViewController.swift:308-318`, `FeedPageContentViewModel.swift:231-255` · V2 `SosoFeedView.swift:290-294`
- ✅ **Keep** — 진행 중 중복 요청 가드(`isFetching`).
  - V2(2026-09-03): 서재와 같은 **단일 슬롯(`feedsTask`) + 취소/재대입** 구조 — `load`/`loadMore`는 슬롯이 비었을 때만, 탭/옵션/필터/정렬 전환·당겨서 새로고침·작성 완료는 진행 중 로드를 취소하고 재대입한다(`CLAUDE.md` 주의사항).
  - 근거: V1 `FeedPageContentViewModel.swift:22`,`232-237` · V2 `SosoFeedViewModel.swift:223`,`280`
- ✅ **Keep** — 당겨서 새로고침(pull-to-refresh)으로 목록을 처음부터 다시 받는다.
  - V2: `.refreshable { .pullToRefresh; await awaitFeedsLoad() }` — 현재 탭을 커서 0부터 다시 받고, 인디케이터는 로드 완료까지 남는다. 재진입이 목록을 다시 받지 않으므로(1.1) **전체 최신화는 이 경로뿐**이다(2026-09-03).
  - 근거: V1 `FeedPageContentViewController.swift:86`(refreshControl), `FeedPageContentViewModel.swift:257-280` · V2 `SosoFeedView.swift:310-312`
- 🔧 **Improve** — **내 피드 작성자 정보 조립**. V1 내 피드는 `getMyFeedData`가 `getMyProfileData`(프로필)와 `getUserFeed`(목록)를 **`zip`으로 매번 함께** 받아 닉네임/프로필을 합쳤다. V2는 프로필을 **한 번 받아 캐시**(`cachedMyProfile`)하고 탭을 오갈 때 재사용한다.
  - V2: `fetchMyFeeds` 응답에 작성자 정보가 없어 `LoadProfileUseCase`로 따로 조회 후 `applying(_:to:)`으로 `TotalFeed.author`를 채운다(FeedFeature가 `ProfileDomain`을 직접 의존하는 이유). 관찰 동작(내 피드에 내 프로필/닉네임 표시)은 같다.
  - 근거: V1 `FeedPageContentViewModel.swift:320-341` · V2 `SosoFeedViewModel.swift:127-129`,`246-277`, `CLAUDE.md`(fetchMyFeeds 프로필 조립)
- ✅ **Keep** — 소소피드 옵션(전체글/추천글)은 서버 파라미터 `feedsOption`(`ALL`/`RECOMMENDED`)로 전송.
  - V2: `SosoFeedOption.rawValue` 그대로. 값 동일.
  - 근거: V1 `FeedPageContentViewModel.swift:312-317`, `FeedTab.swift:22-32` · V2 `SosoFeedOption.swift:12-14`, `FeedData` `GetSosoFeedsQuery`

### 1.3 정렬·내 피드 카운트

- ✅ **Keep** — **내 피드 정렬 2종**(최신순/오래된순), 정렬 버튼 탭 시 즉시 토글되어 재조회 + **햅틱 선택 피드백**.
  - V2: `MyFeedOption.sortType`(`.recent`/`.old`) 토글, `WSSSortButton` 탭 → `HapticManager.selection()` + `.toggleMyFeedSort`(시트 안 거치고 즉시 재조회).
  - 근거: V1 `FeedPageContentViewModel.swift:113-117`, `FeedPageContentViewController.swift:283-287`(sort 햅틱) · V2 `SosoFeedView.swift:222-226`, `SosoFeedViewModel.swift:303-315`, `CLAUDE.md`(sortType는 필터 커밋 흐름과 별개)
- ✅ **Keep** — 정렬은 **내 피드에만** 있다(소소피드엔 정렬 컨트롤 없음).
  - 근거: V1 `FeedPageContentView`(`myFeedFilterHeaderView`가 my 페이지에만) · V2 `SosoFeedView.swift:200-245`(myFeed 케이스에만 sort 버튼)
- ✅ **구현 완료** (2026-08-28 확정 → 복원됨: 서버 `feedsCount` 사용) — **내 피드 개수 표시 출처**. V1은 서버 응답의 **전체 개수**(`userFeedListEntity.feedsCount`)를 필터 버튼에 "n개"로 표시.
  - V2: `SosoFeedViewModel.state.myFeedsTotalCount`가 `Paginated.totalCount`(서버 전체 개수)를 반영하고 View가 `myFeedsTotalCount ?? myFeeds.count`로 우선 표시한다. 셀 제거 시 이 카운트도 함께 감소(2026-09-09 — 헤더만 옛 개수로 남는 모순 방지, best-effort·당겨서 새로고침이 서버 값으로 복구).
  - 근거: V1 `FeedPageContentViewModel.swift:332-334`, `FeedPageContentViewController.swift:97-101` · V2 `SosoFeedView`("n개의 기록" 헤더), `SosoFeedViewModel.removeCell`

### 1.4 빈 화면·에러·로딩

- ✅ **Keep** — 내 피드가 0건이면 **빈 화면**(피드 없음 + "피드 작성" 유도)을 띄운다.
  - V2: `WSSEmptyView(type: .myFeed)`(내 피드 탭 한정). CTA 액션은 우상단 연필과 같은 `onRoute(.createFeed)`로 배선됐다(#256).
  - 근거: V1 `FeedPageContentViewController.swift:118-124`,`299-303`(emptyView.writeFeedButton) · V2 `SosoFeedView.tabListContent`(빈 상태 분기)
- 🔨 **회귀 확정→TODO** (2026-08-28: V2 계약대로 전면 뷰 표현) — **목록 로드 실패 표현**. V1은 목록 로드 에러를 **`onError`에서 `print`만** 하고 UI로 알리지 않았다(전면 에러 뷰 없음, 빈/직전 목록 유지). V2도 `catch`에서 `state.errorMessage`만 세팅하고 **`SosoFeedView`가 그 값을 안 그린다**(토스트도 전면 뷰도 없음 → 관찰상 V1과 같은 무처리).
  - **결정**: V1 parity(조용)를 답습하지 않고 **V2 Feature 계약(#195)대로** "목록 로드 실패=전면 `NetworkErrorView`+재시도"로 표현한다(계약이 V1보다 우선). 인증 만료는 위 라우팅으로 먼저 분기. 구현은 C1 범위 밖이라 `docs/TODO.md` 12절.
  - 근거: V1 `FeedPageContentViewModel.swift:108-110`,`252-254`,`277-279`(print) · V2 `SosoFeedViewModel.swift:241-243`,`296-298`, `SosoFeedView.swift:268-316`(errorMessage 미표시), [Feature CLAUDE.md](../CLAUDE.md)(로드 실패 표현 계약)
- 🔧 **통일 확정→코드 대상** (2026-08-28: Library식 authenticationRequired 라우팅 추가) — **인증 만료 처리**. V1엔 목록 화면 단위 인증 만료 분기가 없고 네트워크 계층(`tokenCheckURLSession`)이 재발급을 담당했다. V2 `SosoFeedViewModel`엔 `requiresAuthentication`/`onAuthenticationRequired`가 아예 없다(에러를 전부 errorMessage로).
  - 근거: V1 `FeedService.swift:40`(tokenCheckURLSession) · V2 `SosoFeedViewModel.swift`(인증 신호 없음), [Feature CLAUDE.md](../CLAUDE.md)(인증 만료 처리 계약)
- ✅ **Keep** — 첫 로드 시 로딩 표시, 갱신/추가 로드 중엔 목록 유지.
  - V2: `isLoading && currentFeeds.isEmpty`일 때만 `LoadingView`(보여줄 게 없을 때만 — 홈·서재와 같은 결).
  - 근거: V1 `FeedPageContentViewModel.swift`(로딩 뷰 개념 없음 — V1 목록은 별도 로딩 뷰 없음) · V2 `SosoFeedView.swift:270-271`

### 1.5 좋아요(리액션)

- ✅ **Keep** — 좋아요 토글은 **낙관 반영 후 실패 시 롤백**(카운트·상태 되돌림).
  - V2: `TotalFeed.toggleLike()` 낙관 반영 → 실패 시 동일 토글로 롤백(내 피드/소소피드 두 배열 중 있는 쪽). 관찰 동작 동일.
  - 근거: V1 `FeedPageContentViewModel.swift:186-223` · V2 `SosoFeedViewModel.swift:319-348`, `CLAUDE.md`(toggleLike)
- ✅ **구현 완료** (2026-08-28 확정 → 복원됨) — V1 좋아요는 **햅틱(light impact)**을 준다. V2 목록 좋아요도 `HapticManager.impact(.light)`를 준다(정렬 토글의 `.selection()`과 같은 결).
  - 근거: V1 `FeedPageContentViewModel.swift:196` · V2 `SosoFeedView.feedRow`(likeButtonTapped 햅틱)

### 1.6 상호작용·네비게이션

- ✅ **구현 완료(#196·#197·#253)** — V1 목록의 화면 전환 4종이 전부 배선됐다:
  - **셀 탭 → 피드 상세**(`.feedDetail` — 떠나기 전 `.feedVisited`로 기억시켜 복귀 시 그 셀만 동기화).
  - **프로필 탭 → 유저 페이지**(`.userProfile` — 내 글이면 `isProfileTappable: false`로 탭 자체 비활성, `accessibleUserId == nil`(탈퇴 유저)이면 `unknownUser` 토스트).
  - **연결 작품 탭 → 작품 상세**(`.novelDetail`).
  - **작성 버튼(연필) → 피드 작성**(`.createFeed` — 빈 화면 CTA도 같은 라우트, #256).
  - 화면 전환 의도는 `SosoFeedRoute` enum + `onRoute` 하나로 App `FeedRootView`(및 각 탭 Root)에 위임한다(#253). V1의 throttle 이중 가드는 Task 슬롯 가드 + `NavigationStack`으로 대체(요약 9).
  - 근거: V1 `FeedPageContentViewModel.swift:126-153`,`134-146`(탈퇴 유저), `FeedPageContentViewController.swift:126-138`, `FeedViewController.swift:122-128`(작성 버튼) · V2 `Sources/Navigation/SosoFeedRoute.swift`, `SosoFeedView`(각 `onRoute(...)` 발화), App `FeedRootView`(Destination 매핑), `CLAUDE.md`(onRoute 항목)
- ✅ **Keep** — 피드 셀 threedots 드롭다운: **내 글 = 수정/삭제, 남의 글 = 스포일러·부적절 신고(빨강)**.
  - V2: `feedMenuItems`가 `feed.isMyFeed`로 갈라 같은 2×2 구성. 삭제·신고는 확인/완료 알럿(`WSSAlertType` 5종 공용).
  - 근거: V1 `FeedPageContentViewModel.swift:155-184`(dropdown 분기) · V2 `SosoFeedView.swift:384-417`, `SosoFeedViewModel.swift:415-465`, `CLAUDE.md`(알럿 5종 공용)
- ✅ **Keep** — 신고는 **확인 알럿 → API → 접수 완료 알럿**의 2단, 삭제는 확인 알럿 → 목록에서 제거.
  - V2: `FeedAlert`에 `reportSpoilerCompleted`/`reportImproperCompleted` 별도 케이스로 2단 유지. 삭제 성공 시 두 배열에서 제거.
  - 근거: V1 `FeedPageContentViewController.swift:166-265` · V2 `SosoFeedViewModel.swift:423-465`
- ✅ **Keep** — 드롭다운이 떠 있을 때 스크롤을 시작하거나 다른 곳을 탭하면 드롭다운을 닫는다.
  - V2: 투명 오버레이 탭 → `feedMenuContext = nil`.
  - 근거: V1 `FeedPageContentViewModel.swift:225-229`(willBeginDragging→hide) · V2 `SosoFeedView.swift:372-375`

---

## 2. 내 피드 필터 시트 (FeedFilter)

원본: `…/Feed/Filter/FeedFilterViewController/FeedFilterViewController.swift`, `…/Data/Entity/Feed/FeedFilter.swift`

- ✅ **Keep** — 필터 대상은 **장르 다중선택 + 공개/비공개(공개여부)** 두 축뿐이다(정렬은 필터 시트 밖 — 1.3).
  - V2: `MyFeedFilterSheet`가 draft(`myFeedOptionDraft`)를 편집, "작품 찾기"류 CTA에서 `applyMyFeedFilter`로 커밋 후 재조회(ReadingPeriod 패턴). 시트는 순수 입력.
  - 근거: V1 `FeedFilterViewController.swift:22-24`,`160-173` · V2 `SosoFeedViewModel.swift:44-50`,`174-185`,`350-357`, `CLAUDE.md`(draft→apply 커밋)
- ✅ **Keep** — 닫기(X)는 편집을 버리고 원래 필터를 반환(취소), CTA만 편집본 적용.
  - V2: 시트가 draft 복사본을 편집, `resetMyFeedFilterDraft`로 열 때 커밋값을 복사해온다.
  - 근거: V1 `FeedFilterViewController.swift:151-158`(dismiss→initialFilterOption) · V2 `SosoFeedViewModel.swift:174-175`

### 2.1 공개/비공개 (Visibility)

- ✅ **Keep** — 공개/비공개는 독립 토글이지만 **둘 다 해제되는 상태는 허용하지 않는다** — 마지막 하나를 끄면 반대쪽이 자동으로 켜진다.
  - V2: `toggleMyFeedFilterVisibility`가 `guard includesPublic || includesPrivate else { return }`로 둘 다 꺼짐을 **무시**한다(같은 불변식, 표현만 `VisibilityType` enum).
  - 근거: V1 `FeedFilterViewController.swift:80-104`(비면 opposite 추가) · V2 `SosoFeedViewModel.swift:385-413`, `CLAUDE.md`(둘 다 해제 불가)

### 2.2 장르 필터

- 🔧 **Improve** — **미분류("그 외") 표현**. V1 필터 장르 목록(`NovelGenre.feedFilterGenres`)엔 **`etc` case**가 실제 장르처럼 끼어 있어, 연결 작품 없는 피드는 이 칩으로 걸렀다.
  - V2: `NovelGenre`에 case를 안 늘리고 **`MyFeedOption.includesUncategorized: Bool`** 별도 필드로 표현한다(장르 enum은 검색·상세가 공유하는 순수 타입이라 오염 금지). 서버 전송 시 Data가 `"etc"` sentinel을 덧붙인다. (오탐 방지: `FeedDomain/CLAUDE.md:18` 명문화 — Break로 오분류 금지.)
  - 근거: V1 `NovelGenre.swift:216`(feedFilterGenres에 `.etc` 포함), `FeedFilterViewController.swift:23`,`160-163` · V2 `MyFeedOption.swift:12-16`, `SosoFeedViewModel.swift:373-382`(toggleEtc), `FeedDomain/CLAUDE.md`(includesUncategorized), `DefaultFeedRepository.swift:174-178`("etc" sentinel)
- ✅ **Keep** — 필터 장르 다중선택, 선택한 장르만 서버로 전송.
  - V2: 장르 칩 토글 → `genres` 배열. **빈 배열 = 무필터(전체)**로 서버가 해석(V2가 이를 의도된 동작으로 명문화).
  - 근거: V1 `FeedFilterViewController.swift:106-118` · V2 `SosoFeedViewModel.swift:359-371`, `FeedData/CLAUDE.md`(genres.isEmpty=무필터)
- ✅ **Keep** — 장르 필터의 시트 표시 순서·목록은 **디자인 전용 로컬 배열**(V1 `feedFilterGenres`: 판타지·현판·로맨스·로판…etc 순 9종, V2 `NovelGenre.myFeedFilter`: 웹툰 확장 장르까지 14종, 상세탐색과 같은 순서를 임시 적용 — #329).
  - 근거: V1 `NovelGenre.swift:216`(`feedFilterGenres`) · V2 `MyFeedFilterSheet`(장르 나열)

---

## 3. 피드 상세 (FeedDetail)

원본: `…/FeedDetail/FeedDetailViewModel/FeedDetailViewModel.swift`, `…/FeedDetail/FeedDetailViewController/FeedDetailViewController.swift`

### 3.1 진입·로드 구조

- 🔧 **Improve (수단)** — V1은 `viewWillAppear`마다 **두 스트림을 병렬로** 발화했다: (a) `getSingleFeed`(피드 본문 → 좋아요·연결작품·이미지 등 채움), (b) `zip(getSingleFeedComments, getMyProfile)`(댓글+내 프로필, 로딩 스피너 제어). V2는 `.load`에서 **세 `Task`를 동시에**(피드 상세 / 댓글 / 내 프로필 이미지) 띄운다.
  - V2: `Task { loadFeed() }` · `Task { loadComments() }` · `Task { loadCurrentUserProfileImage() }`. 관찰상 "본문·댓글·프로필을 함께 받아 그린다"는 같다.
  - 근거: V1 `FeedDetailViewModel.swift:184-231` · V2 `FeedDetailViewModel.swift:155-160`,`201-240`
- ✅ **Keep** (확정 2026-08-28: 의도적 설계) — V1은 `viewWillAppear`마다 다시 로드(수정 화면에서 돌아오면 최신 반영). V2는 `onAppear`의 `.load` 1회 — push 상세라 더 깊은 push에서 돌아올 때 재발화 여부(수정 반영)가 SwiftUI 생명주기에 달림.
  - 근거: V1 `FeedDetailViewController.swift:49-57` · V2 `FeedDetailView.swift:82-84`
- ✅ **Keep** — 로딩 중엔 로딩 뷰, 본문 도착 후 콘텐츠.
  - V2: `state.detail == nil && !detailLoadFailed`면 `LoadingView`.
  - 근거: V1 `FeedDetailViewModel.swift:209-211`(showLoadingView), `FeedDetailViewController.swift:545-550` · V2 `FeedDetailView.swift:47-62`

### 3.2 피드 본문·이미지·연결 작품

- ✅ **Keep** — 첨부 이미지 탭 → **전체화면 이미지 뷰어**(탭한 인덱스부터, 좌우 스와이프).
  - V2: `fullScreenCover(item: selectedImage)` → `FeedDetailImageViewer(imageURLs:initialIndex:)`.
  - 근거: V1 `FeedDetailViewModel.swift:283-288`, `FeedDetailViewController.swift:177-184` · V2 `FeedDetailView.swift:85-90`,`133-142`
- ✅ **Keep** — 연결 작품 블록 탭 → 작품 상세로 이동.
  - V2: `onNovelTapped(novel.basicInfo.id)` 콜백 위임(연결 작품이 있고 장르가 있을 때만 블록 표시).
  - 근거: V1 `FeedDetailViewModel.swift:291-297` · V2 `FeedDetailView.swift:144-162`
- 🔧 **Improve** — 연결 작품 블록의 전체 별점 오른쪽 끝에 작품 유형을 붙인다(`전체 ★4.3 · 웹툰`, 회색, 별점·점·유형 사이 간격 2). 작성자 별점이 있어도 유형은 항상 맨 오른쪽이다. 웹툰 확장, #329.
- ✅ **Keep** — 좋아요 토글은 **낙관 반영 + 실패 롤백**.
  - V2: `FeedDetail.toggleLike()` 낙관 → 실패 시 재토글. (V1은 좋아요에 `debounce(200ms)` + 햅틱; V2는 디바운스·햅틱 없음.)
  - 근거: V1 `FeedDetailViewModel.swift:242-270` · V2 `FeedDetailViewModel.swift:341-358`

### 3.3 피드 드롭다운·신고·삭제 (상세)

- ✅ **Keep** — 상세 우상단 threedots → 내 글이면 수정/삭제, 남의 글이면 스포일러/부적절 신고.
  - V2: `feedDropdownItems()`가 `isMyFeed`로 분기. 신고는 확인→완료 2단 알럿, 삭제는 확인 알럿→`dismiss`.
  - 근거: V1 `FeedDetailViewModel.swift:423-440`, `FeedDetailViewController.swift:302-403` · V2 `FeedDetailView.swift:295-337`, `FeedDetailViewModel.swift:250-299`
- 🔧 **Improve** — **"존재하지 않는/접근 불가 피드" 처리**. V1은 서버 에러 코드 `FEED-001/005/006`이면 "알 수 없는 피드" 별도 화면(`FeedDetailUnknownFeedErrorViewController`)을, 그 외엔 네트워크 에러 뷰를 띄웠다.
  - V2: `RepositoryError.notFound`(404)·`.forbidden`(403 숨김·차단)을 하나의 **`feedUnavailable` 알럿**("이미 삭제된 피드")로 뭉뚱그리고 확인 시 `dismiss`. 그 외 로드 실패는 **전면 `NetworkErrorView`+재시도**(`detailLoadFailed`).
  - 근거: V1 `FeedDetailViewModel.swift:678-700`(alertCodes) , `FeedDetailViewController.swift:559-564` · V2 `FeedDetailViewModel.swift:201-217`,`242-246`, `FeedDetailView.swift:57-58`
- ✅ **Keep** — 삭제 성공 시 상세를 벗어난다(pop/dismiss).
  - V2: `didDeleteFeed` → `dismiss()`.
  - 근거: V1 `FeedDetailViewController.swift:395-402` · V2 `FeedDetailView.swift:459-468`

### 3.4 댓글 작성/수정/삭제

- ✅ **Keep** — 댓글 작성/수정 후 **댓글 목록을 다시 받아 갱신**하고 입력창을 비운다.
  - V2: `submitComment` 성공 후 `state.commentText=""`, `editingCommentID=nil`, `Task { loadComments() }`.
  - 근거: V1 `FeedDetailViewModel.swift:342-419` · V2 `FeedDetailViewModel.swift:165-176`,`301-339`
- ✅ **Keep** — 댓글 수정은 대상 댓글 본문을 입력창에 채우고 수정 모드로 진입(같은 입력창 재사용).
  - V2: `beginEditingComment`가 `editingCommentID`+`commentText` 세팅, 전송 시 editing이면 `editComment`.
  - 근거: V1 `FeedDetailViewModel.swift:483-516`(commentDropdownDidTap top,true) · V2 `FeedDetailViewModel.swift:312-318`, `FeedDetailView.swift:342-355`
- ✅ **Keep** — 댓글 삭제/신고: 남의 댓글은 스포일러·부적절 신고(확인→완료 2단), 내 댓글은 수정/삭제. 삭제 성공 시 목록에서 제거 + 댓글 수 감소.
  - V2: `commentDropdownItems()` `selectedCommentIsMine` 분기, `AlertType`에 댓글 삭제/신고 케이스. 삭제 시 `removeCommentCount`.
  - 근거: V1 `FeedDetailViewModel.swift:483-516`, `FeedDetailViewController.swift:426-523` · V2 `FeedDetailView.swift:341-387`, `FeedDetailViewModel.swift:264-271`,`320-329`
- 🔧 **복원 확정→TODO** (2026-08-28: V2 제한 없음 실측) — **댓글 500자 제한**. V1은 댓글 입력을 500자에서 하드 컷(`textView.deleteBackward()`).
  - V2: 입력바에 글자수 제한이 없다(`.lineLimit(5)`는 표시 줄 제한).
  - 근거: V1 `FeedDetailViewController.swift:24`,`599-604` · V2 `FeedDetailCommentInputBar.swift:53-59`
- 🔨 **회귀 확정→TODO** (2026-08-28: 빈 catch 4곳 실측) — **댓글 전송 실패 표현**. V1은 작성/수정 실패 시 "네트워크 지연" 토스트 + 전송 버튼 재활성. V2 `createComment`/`editComment`/`deleteComment`/`deleteFeed`의 `catch {}`가 **비어 조용히 삼킨다**.
  - 근거: V1 `FeedDetailViewModel.swift:407-419`, `FeedDetailViewController.swift:247-252` · V2 `FeedDetailViewModel.swift:301-339`
- 🔧 **복원 확정→TODO** (2026-08-28, 사소) — V1 전송 버튼 활성 조건: 내용이 비어있지 않고 **초기값과 다를 때만**(수정 시 무변경이면 비활성). V2 `submitComment`는 trim 후 비어있지 않으면 전송(무변경 재전송 가능) → V1처럼 초기값과 다를 때만 활성으로 복원.
  - 근거: V1 `FeedDetailViewModel.swift:307-319`(isNotChanged) · V2 `FeedDetailViewModel.swift:165-166`
- ✅ **Keep** — 스포일러 댓글은 본문 대신 "스포일러" 표시로 가리고 탭하면 펼친다(가시성 처리).
  - V2: `CommentRow(visibility:)`로 스포일러/숨김/차단 표현(`FeedComment.isSpoiler/isHidden/isBlocked`).
  - 근거: V1 `FeedDetailViewModel.swift:114`,`632-640`(commentSpoiler) · V2 `FeedDetailView.swift:199`, `CommentRow`

### 3.5 댓글 입력창·키보드

- ✅ **Keep** — 댓글 입력창에 **로그인 사용자 프로필 이미지** 표시, 입력 시 키보드에 맞춰 스크롤을 바닥으로 내림.
  - V2: `currentUserProfileImageURL`(부차 콘텐츠라 실패해도 기본 표시), 포커스 시 `scrollToBottom`. 전송 중엔 버튼이 `ProgressView`.
  - 근거: V1 `FeedDetailViewModel.swift:642-645`, `FeedDetailViewController.swift:207-234` · V2 `FeedDetailViewModel.swift:232-240`, `FeedDetailView.swift:233-263`, `FeedDetailCommentInputBar.swift`

### 3.6 상호작용·네비게이션 (상세)

- ✅ **Keep** — 뒤로가기 → pop/dismiss, 신고·삭제 알럿·드롭다운은 배경 탭으로 닫힘.
  - V2: 툴바 back → `dismiss()`, `.onTapGesture`로 드롭다운/포커스 해제.
  - 근거: V1 `FeedDetailViewController.swift:71-73`,`442-447` · V2 `FeedDetailView.swift:77-81`,`271-280`
- ✅ **구현 완료(#197 후속·#253)** — **프로필 탭 → 유저 페이지 / 탈퇴 유저 처리**. V1은 상세·댓글에서 프로필 탭 시 유저 페이지로 push(내 글이면 무시, `userId == -1`이면 "탈퇴 유저" 토스트).
  - V2: 상세·댓글 모두 `FeedDetailRoute.userProfile`로 App에 위임하고, 내 글이면 `isProfileTappable: false`, `Author.accessibleUserId == nil`(탈퇴 유저)이면 이동 대신 `WSSToastType.unknownUser` 토스트를 띄운다. 차단/숨김 댓글도 프로필 탭 비활성(사용자 확정).
  - 근거: V1 `FeedDetailViewModel.swift:272-281`,`451-465` · V2 `FeedDetailView`(`userProfileUnavailableTapped`·`isProfileTappable`), `CLAUDE.md`(탈퇴 유저 판정·CommentRow 항목)

---

## 4. 피드 작성/수정 (CreateFeed / FeedEdit)

원본: `…/FeedEdit/FeedEditViewModel/FeedEditViewModel.swift`, `…/FeedEdit/FeedEditViewController/FeedEditViewController.swift`

### 4.1 진입·prefill

- ✅ **Keep** — **작성/수정 겸용 화면**. 수정이면 대상 피드의 내용·스포일러·공개여부·연결작품·이미지를 채워 넣고 상단 타이틀이 "피드 수정"이 된다.
  - V2: `CreateFeedViewModel.Mode(create/edit(FeedID))`, `isEditing` → 타이틀 "피드 작성"/"피드 수정".
  - 근거: V1 `FeedEditViewModel.swift:60-72`,`112-152`, `FeedEditViewController` · V2 `CreateFeedViewModel.swift:19-24`,`62-66`, `CreateFeedView.swift:179-183`, `FeedFeatureFactory.swift:40-55`
- ✅ **구현 완료(#197 — V1과 같은 자기 로드 방식으로 수렴)** — **수정 prefill 방식**. V1은 `viewDidLoad`에서 `getSingleFeed`로 피드를 직접 받아 채우고, **기존 첨부 이미지를 Kingfisher로 내려받아** `selectedImages`에 넣었다.
  - V2도 `makeEditFeedView(feedID:...)`로 대상만 받고 **수정 화면 자신이 `LoadFeedDetailUseCase`로 로드**해 draft를 채우며, 첨부 이미지는 URL만 와서 `URLSession`으로 내려받아 `attachedImageDatas`를 채운다(`loadForEdit` — 서버 수정 API가 전체 교체 방식이라 필요). 로드 중엔 `isLoadingForEdit` 오버레이로 편집을 막는다. 한때 검토했던 `initialDraft`(App이 미리 채워 주입) 계약은 폐기됐다.
  - 근거: V1 `FeedEditViewModel.swift:112-152`(getSingleFeed + Kingfisher) · V2 `FeedFeatureFactory.makeEditFeedView`, `CreateFeedViewModel.loadForEdit`, `CLAUDE.md`(수정 모드 자기 로드 항목)

### 4.2 입력·검증·컨트롤

- ✅ **Keep** — 본문 **최대 2000자**, 첨부 이미지 **최대 5장**, 초과 시 토스트로 알린다.
  - V2: `FeedDraft.maxContentCount = 2000`, `maxImageCount = 5`. 이미지 초과·작품 중복 연결은 `showToast`(`limitAddImage`/`novelAlreadyConnected`). 본문 초과는 도메인 `updateContent`가 throw하나 토스트는 안 띄움(카운터로만 표현).
  - 근거: V1 `FeedEditViewModel.swift:23`,`217-233`, `StringLiterals+Feed.swift:11`(imageMaxCount 5) · V2 `FeedDraft.swift:53-54`,`46-95`, `CreateFeedView.swift:151-162`,`284-286`
- ✅ **Keep** — **스포일러 토글 / 공개여부(나만 보는 기록) 토글**.
  - V2: `toggleSpoiler`/`togglePrivate`(도메인 `FeedDraft` mutating). "나만 보는 기록" = isPrivate.
  - 근거: V1 `FeedEditViewModel.swift:199-215` · V2 `CreateFeedView.swift:203-238`, `CreateFeedViewModel.swift:146-150`
- ✅ **Keep** — **작품 연결**: 이미 연결돼 있으면 검색을 다시 열지 않고 "이미 연결됨" 토스트, 연결/해제 가능.
  - V2: `connectNovelTapped`에서 VM이 판단 — 연결 있으면 `connectedNovelOverLimit` 토스트, 없으면 검색 시트(#317에서 View 분기를 VM으로 이동). `removeConnectedNovel`로 해제.
  - 근거: V1 `FeedEditViewModel.swift:247-274` · V2 `CreateFeedView.swift:443-445`, `CreateFeedViewModel.swift:230-236`
- ✅ **Keep** — 사진 선택 시 남은 장수만큼만 고를 수 있게 제한(5장 - 현재 장수).
  - V2: `photosPicker(maxSelectionCount: max(1, maxImageCount - 현재장수))`.
  - 근거: V1 `FeedEditViewController.swift:230-236`(초과 시 토스트) · V2 `CreateFeedView.swift:85-90`

### 4.3 작성/수정 완료·저장

- 🔧 **Improve (수단)** — **저장 중 중복/이탈 방지**. V1은 완료·뒤로 버튼에 `throttle(3s)`를 걸고, 완료 시 로딩 뷰 + 완료/뒤로 버튼 비활성으로 재진입을 막았다.
  - V2: `canSubmit`(내용 있고 제출 중 아님) + `isSubmitting` 동안 **`allowsHitTesting(false)` + opacity 0.5**로 draft 편집·재제출을 차단, 완료 버튼은 `ProgressView`.
  - 근거: V1 `FeedEditViewModel.swift:161-197` · V2 `CreateFeedView.swift:73-74`,`185-199`, `CreateFeedViewModel.swift:53-60`,`245-281`
- ✅ **Keep** — 뒤로가기 시 **"작성 중단" 확인 알럿**을 띄운다.
  - V2: back 탭 → `showDismissAlert`(`.stopWritingFeed`), 확인 시 `dismiss`.
  - 근거: V1 `FeedEditViewModel.swift:160-165`,`276-280`(stopEditButton) · V2 `CreateFeedView.swift:174-176`,`139-146`
- ✅ **앱 리뷰 요청: 구현 완료 (#221)** — **작성/수정 성공 후 처리**. V1은 성공마다 무조건 `AppReviewManager.requestReview()`를 호출했다(작성+수정, 앱측 억제 없음).
  - V2: `submit()` 성공 시 `AppReviewRequestUseCase`(감상평과 공유, **참여 임계치+버전 게이트**)를 통과하면 `CreateFeedView`가 `@Environment(\.requestReview)`(StoreKit)로 프롬프트를 dismiss 직전에 띄운다. "무분별 호출 금지"로 V1의 매번 호출을 게이트로 대체. 목록 갱신은 #256부터 발화 지점별로 갈린다 — 피드 탭 연필 작성만 복귀 시 피드 탭 두 목록을 처음부터 다시 채우고(탭 Root 로컬 Binding 신호), 작품 상세 경유 작성은 그 작품 상세가 자기 피드 섹션을 리셋한다(V1 `NotificationName.feedEdited` 전역 알림 → 2026-09-03 앱 전역 카운터 → #256 지역 신호로 좁혀온 것), dismiss는 `.submitted` onChange가 이미 처리(#197).
  - 근거: V1 `FeedEditViewModel.swift:188-197` · V2 `CreateFeedViewModel.swift`(submit 성공 → `recordEngagementAndGateReview`), `CreateFeedView.swift`(submitState onChange: requestReview→dismiss)
- 🔧 **복원 확정→TODO** (2026-08-28: 무변경 재저장 차단) — **수정 "변경 감지" 게이트**. V1 수정 모드는 내용·스포일러·공개·연결작품·이미지 중 **하나라도 바뀌어야** 완료 버튼 활성(`isInitialFeedChanged`). V2 `canSubmit`은 "내용 비어있지 않음"만 봐 무변경 재저장이 가능하다 → V1처럼 실제 변경 시만 활성으로 복원(불필요 PUT·이미지 재업로드 방지).
  - 근거: V1 `FeedEditViewModel.swift:322-330` · V2 `CreateFeedViewModel.swift:53-56`

### 4.4 작품 연결 검색 (Connect Novel)

- ✅ **Keep** — 작품 제목/작가 검색 → 결과 리스트에서 선택 → 확인 시 연결. 무한 스크롤로 다음 페이지.
  - V2: `CreateFeedConnectNovelSheet`. 검색은 `WSSSearchBar.onSearch`(제출 시), 타이핑은 `updateConnectedNovelSearchText`로 즉시 반영, 결과 영역은 `hasSearchedNovel` 플래그로 가른다(응답 받은 뒤에만 켜짐). 무한 스크롤은 정수 `page`(0부터).
  - 근거: V1 `FeedNovelConnectModalViewModel.swift:42-46`, `FeedNovelConnectModalViewController.swift` · V2 `CreateFeedViewModel.swift:177-238`,`283-322`, `CLAUDE.md`(hasSearchedNovel·searchNovelTask 함정)
- 🔧 **Improve (수단)** — 검색 페이지네이션 방식이 V1은 커서/`reachedBottom`, V2는 정수 page(`SearchFeature`/`AddNovelViewModel`과 동일 관례).
  - 근거: V1 `FeedNovelConnectModalViewModel.swift:44`(reachedBottom) · V2 `CreateFeedViewModel.swift:104-106`,`307-322`

---

## 5. 부수 작업 (V1이 피드에서 하던 것들)

- 🗑 **Delete** — **Amplitude 이벤트 트래킹**. V1은 피드 탭 진입(`feedAll`), 작성 플로팅 버튼(`feedWriteFloatingButton`), 좋아요(`feedLike`/`feedDetailLike`), 신고 확인(`alertFeedSpoiler`/`alertFeedAbuse`/`alertComment*`), 작성 완료(`writeFeed`), 상세 진입(`feedDetail`) 등에 이벤트를 심었다.
  - V2엔 트래킹 코드가 전혀 없다(홈과 동일 — 분석 인프라 미이식으로 보이나 확인 필요).
  - 근거: V1 `FeedViewController.swift:48`,`125`, `FeedPageContentViewModel.swift:205`, `FeedDetailViewController.swift:66`,`328`,`359`,`465`,`501`, `FeedEditViewModel.swift:175` · V2 (트래킹 없음)
- 🗑 **Delete** — **크로스-스크린 알림 토스트**. V1 피드 탭은 `NotificationName.feedEdited`(작성/수정 완료 → "수정됨" 토스트)와 `"BlockUser"`(유저 차단 → "{닉네임} 차단" 토스트)를 `NotificationCenter`로 받아 처리했다.
  - V2엔 이 알림 배관이 없다.
  - 근거: V1 `FeedViewController.swift:130-143` · V2 (알림 관찰 없음)
- 🔧 **미배선(크로스스크린 배관·App)** — **피드 상세 pop 알림**. V1은 `NotificationName.popFeedDetailViewController`를 받아 상세를 스스로 pop했다(예: 차단·삭제 후 외부에서 닫기).
  - V2엔 이 신호가 없다(상세는 자체 back/삭제로만 닫힘).
  - 근거: V1 `FeedDetailViewModel.swift:534-538`, `FeedDetailViewController.swift:135` · V2 (해당 신호 없음)

---

## 부록 A. 서버 요청 파라미터 매핑 (C2 비교 재료)

### 내 피드 목록 (`getUserFeed` → `GET /users/{id}/feeds`)

V1 `UserInfoRepository.getUserFeed` → `UserFeedListQuery`. V2 `DefaultFeedRepository.fetchMyFeeds` → `GetUserFeedsQuery`.

| 파라미터 | V1 전송 규칙 | V2 전송 규칙 | 상태 |
|---|---|---|---|
| `lastFeedId` | 커서(첫 페이지 0) | 커서(첫 페이지 `FeedID(0)`) | ✅ Keep |
| `size` | `size ?? 20` | `20` | ✅ Keep |
| `sortCriteria` | `SortType.queryText` = **`RECENT`/`OLD`**(대문자) | `option.sortType.rawValue.uppercased()` = **`RECENT`/`OLD`**(case명 소문자를 대문자화) | 🟢 **실측 무해**(C2 2026-08-28, 서버 대소문자 무관 확정 — `recent`==`RECENT`) → **대문자 통일 완료**(`DefaultFeedRepository:188` `.uppercased()`, CollectionData 패턴). [C2 3-2](../../../docs/V1_PARAM_MAPPING_C2.md) |
| `isVisible` | **항상** `visibilityOptions.contains(.public)` (Bool) | `visibilityFlags`(all이면 **nil**) | 🔧 Improve — V1은 all일 때도 두 Bool을 실어 보냄, V2는 all이면 둘 다 생략 |
| `isUnVisible` | **항상** `visibilityOptions.contains(.private)` (Bool) | `visibilityFlags`(all이면 **nil**) | 🔧 Improve (동상) |
| `genreNames` | `genres.map(rawValue)` **항상**(콤마 join, 기본 10개 전부) | `genres.isEmpty ? nil : genres`(빈 배열 = 무필터로 생략) + 미분류면 `"etc"` 추가 | 🔧 Improve — 2.2 |

- 근거: V1 `UserInfoRepository.swift:117-130`, `UserFeedListQuery.swift:19-37` · V2 `DefaultFeedRepository.swift:170-189`, `FeedData/CLAUDE.md`(visibilityFlags·genres.isEmpty=무필터)
- `userId`: V1은 `UserDefaults userId`(내 피드), V2는 `storage.get(.userID)`. ✅ Keep.

### 소소피드 목록 (`getFeedList` → `GET /feeds`)

| 파라미터 | V1 전송 규칙 | V2 전송 규칙 | 상태 |
|---|---|---|---|
| `lastFeedId` | 커서(첫 0) | 커서(첫 0) | ✅ Keep |
| `size` | `size ?? 20` | `pageSize` | ✅ Keep (값 확인 권장) |
| `feedsOption` | `SosoFeedTab.rawValue`(`ALL`/`RECOMMENDED`) | `SosoFeedOption.rawValue`(동일 문자열) | ✅ Keep |

- 근거: V1 `FeedService.swift:19-48`, `FeedTab.swift:22-32` · V2 `DefaultFeedRepository.swift:113-119`, `SosoFeedOption.swift`

### 작성/수정 (`postFeed`/`putFeed` → `POST/PUT /feeds`)

- V1은 `FeedContentRequest`(feedContent/novelId?/isSpoiler/isPublic) + 멀티파트 이미지(`compressImages`). V2는 `SubmitFeedRequest`(content/categories/novelId?/isSpoiler/isPublic) + 이미지 Data.
- 본문 2000자·이미지 5장 상한은 양쪽 동일(4.2). ✅ Keep. 이미지 압축·멀티파트 조립은 Data 레이어(범위 밖).
- 근거: V1 `FeedService.swift:50-129` · V2 `FeedData/CLAUDE.md`(SubmitFeedRequest·멀티파트)
