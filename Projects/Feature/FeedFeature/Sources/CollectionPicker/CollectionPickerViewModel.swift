//
//  CollectionPickerViewModel.swift
//  FeedFeature
//
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation
import Observation

import BaseDomain
import CollectionDomain
import FeedDomain

/// 컬렉션 불러오기 화면의 탭. 탭 이름 문구는 View(`CollectionPickerView.title(for:)`)가 정한다.
enum CollectionPickerTab: CaseIterable, Hashable {
    case mine
    case liked
    case all
}

/// 불러오기 화면이 쓰는 컬렉션 목록 조회 3종 + 로그인 사용자 ID — Factory가 받아 작성 화면을 거쳐 내려준다.
struct CollectionPickerDependencies {
    /// "내 컬렉션" 조회 대상. nil이면(로그인 정보 없음) 그 탭은 빈 목록으로 둔다.
    let currentUserID: UserID?
    let loadCollectionsUseCase: LoadCollectionsUseCase
    let loadLikedCollectionsUseCase: LoadLikedCollectionsUseCase
    let loadPublicCollectionsUseCase: LoadPublicCollectionsUseCase
}

/// 피드 작성의 컬렉션 불러오기(#317) — 세 탭에서 컬렉션 **하나**를 고른다.
///
/// - 선택은 탭과 무관하게 하나만 유지된다(탭을 바꿔도 남는다).
/// - 내 비공개 컬렉션은 고를 수 없다 — 누르면 토스트만 띄운다. 이 규칙은 FeedDomain이 `CollectionCard`를
///   몰라서 여기 있다(`FeedDomain/CLAUDE.md`).
/// - 차단 관계 컬렉션은 서버가 걸러 준다 — 클라이언트에서 거르지 않는다(사용자 확정).
@MainActor
@Observable
final class CollectionPickerViewModel {

    // MARK: - State

    struct State {
        var selectedTab: CollectionPickerTab = .mine
        var tabs: [CollectionPickerTab: TabContent] = Dictionary(
            uniqueKeysWithValues: CollectionPickerTab.allCases.map { ($0, TabContent()) }
        )
        var selectedCollection: CollectionCard?
        var isPrivateToastPresented = false
    }

    /// 탭 하나의 목록과 로드 상태. **로딩 표시는 저장하지 않고 계산한다** — 걸린 작업(`inFlight`)과 결과
    /// (`hasLoaded`·`loadError`)만 들고, 화면은 거기서 파생된 값만 읽는다. 표시를 따로 켜고 끄던 시절엔
    /// 취소 경로가 표시를 안 맞춰 "작업은 없는데 로딩 중"에 갇혔다(#317 2라운드 리뷰).
    struct TabContent {
        var items: [CollectionCard] = []
        /// 첫 페이지를 받았는지 — 받기 전엔(시작 전·진행 중·닫혀서 끊김 모두) 로딩 화면이 보인다.
        var hasLoaded = false
        /// 첫 페이지든 더보기든 실패하면 그 탭 자리를 실패 뷰로 덮는다(`Feature/CLAUDE.md` 로드 실패 표현 계약).
        var loadError: RepositoryError?
        /// 지금 걸린 로드. 끝나든 실패하든 취소되든 `nil`로 돌리는 것 하나로 표시가 따라온다.
        var inFlight: InFlightLoad?

        /// 첫 로딩 화면 — 첫 페이지를 아직 못 받았고 실패도 아님.
        var showsInitialLoading: Bool { !hasLoaded && loadError == nil }
        /// 하단 더보기 스피너 — 지금 걸린 로드가 더보기일 때만.
        var showsLoadingMore: Bool { inFlight?.kind == .more }
    }

    /// 걸린 로드의 종류와 핸들 — 둘을 한 값으로 묶어 종류(표시)와 작업이 따로 놀 수 없게 한다.
    struct InFlightLoad {
        enum Kind { case firstPage, more }
        let kind: Kind
        let task: Task<Void, Never>
    }

    // MARK: - Derived

    var canComplete: Bool {
        state.selectedCollection != nil
    }

    func content(for tab: CollectionPickerTab) -> TabContent {
        state.tabs[tab] ?? TabContent()
    }

    /// 완료 시 작성 화면에 넘길 값 — 선택이 없으면 nil.
    var selectedConnectedCollection: ConnectedCollection? {
        guard let card = state.selectedCollection else { return nil }
        return ConnectedCollection(id: card.id, name: card.name, novelCount: card.novelCount)
    }

    // MARK: - Action

    enum Action {
        case load
        case selectTab(CollectionPickerTab)
        case loadMore(CollectionPickerTab)
        case retry(CollectionPickerTab)
        case select(CollectionCard)
        case dismissPrivateToast
        /// 화면을 떠날 때 — 진행 중인 로드를 모두 끊는다(VM을 붙잡고 있는 Task를 놓아준다). 끊긴 탭은 계산상
        /// 다시 받을 수 있는 상태라, 같은 VM으로 다시 나타나더라도 첫 페이지는 다음 `.load`/`.selectTab`이 받고
        /// 끊긴 더보기는 마지막 카드가 다시 실현될 때(스크롤) 이어진다. 실측상 이 화면은 탭바가 숨고 위로 화면이
        /// 쌓이면 SwiftUI가 닫아 버려, 같은 VM 재등장 경로 자체가 아직 없다.
        case close
    }

    // MARK: - Output

    private(set) var state = State()

    // MARK: - Property

    /// 다음 페이지 커서 — 화면에 보이지 않는 값이라 관찰하지 않는다.
    private struct Paging {
        var nextCursor: String?
        var hasNext = false
    }
    @ObservationIgnored private var paging: [CollectionPickerTab: Paging] = [:]

    private static let pageSize = 20

    // MARK: - Dependency

    private let dependencies: CollectionPickerDependencies

    // MARK: - Init

    init(dependencies: CollectionPickerDependencies) {
        self.dependencies = dependencies
    }

    // MARK: - handle

    func handle(_ action: Action) {
        switch action {
        case .load:
            loadIfNeeded(state.selectedTab)

        case .selectTab(let tab):
            state.selectedTab = tab
            loadIfNeeded(tab)

        case .loadMore(let tab):
            loadMore(tab)

        case .retry(let tab):
            guard content(for: tab).inFlight == nil else { break }
            reload(tab)

        case .select(let card):
            guard !card.isPrivate else {
                state.isPrivateToastPresented = true
                break
            }
            state.selectedCollection = card

        case .dismissPrivateToast:
            state.isPrivateToastPresented = false

        case .close:
            for tab in CollectionPickerTab.allCases where content(for: tab).inFlight != nil {
                cancelLoad(tab)
            }
        }
    }
}

// MARK: - Action Handling

private extension CollectionPickerViewModel {

    func loadIfNeeded(_ tab: CollectionPickerTab) {
        let content = content(for: tab)
        guard !content.hasLoaded, content.inFlight == nil else { return }
        reload(tab)
    }

    func reload(_ tab: CollectionPickerTab) {
        cancelLoad(tab)
        paging[tab] = Paging()
        updateContent(tab) { $0 = TabContent() }
        start(.firstPage, tab: tab, cursor: nil)
    }

    func loadMore(_ tab: CollectionPickerTab) {
        let content = content(for: tab)
        guard content.hasLoaded, content.inFlight == nil, content.loadError == nil,
              let paging = paging[tab], paging.hasNext, let cursor = paging.nextCursor else { return }
        start(.more, tab: tab, cursor: cursor)
    }

    func start(_ kind: InFlightLoad.Kind, tab: CollectionPickerTab, cursor: String?) {
        let task = Task { [weak self] in
            guard let self else { return }
            await loadPage(tab: tab, cursor: cursor)
        }
        updateContent(tab) { $0.inFlight = InFlightLoad(kind: kind, task: task) }
    }

    /// 로드를 끊는다 — 취소와 "걸린 작업 없음"이 한 번에. 표시는 계산값이라 따로 맞출 게 없다.
    /// 취소된 `loadPage`는 아무것도 건드리지 않으므로 **끊는 쪽이 여기서 정리한다**.
    func cancelLoad(_ tab: CollectionPickerTab) {
        content(for: tab).inFlight?.task.cancel()
        updateContent(tab) { $0.inFlight = nil }
    }

    func updateContent(_ tab: CollectionPickerTab, _ change: (inout TabContent) -> Void) {
        var content = state.tabs[tab] ?? TabContent()
        change(&content)
        state.tabs[tab] = content
    }
}

// MARK: - UseCase Handling

private extension CollectionPickerViewModel {

    func loadPage(tab: CollectionPickerTab, cursor: String?) async {
        do {
            let page = try await fetch(tab: tab, cursor: cursor)
            // 취소된 로드(재시도·닫기로 끊김)는 아무것도 건드리지 않는다 — 자기를 밀어낸 새 로드의 `inFlight`를
            // 지우지 않게. 정리는 끊은 쪽(`cancelLoad`)이 이미 했다.
            guard !Task.isCancelled else { return }
            paging[tab] = Paging(nextCursor: page.nextCursor, hasNext: page.hasNext)
            updateContent(tab) { content in
                if cursor == nil {
                    content.items = page.items
                } else {
                    content.items.append(contentsOf: page.items)
                }
                content.hasLoaded = true
                content.inFlight = nil
            }
        } catch {
            guard !Task.isCancelled else { return }
            // 세션 종료(authenticationRequired)도 실패 뷰로 간다 — 작성 흐름 전체에 아직 로그인 이동 배선이 없어서다
            // (소소피드와 같은 예외, #319에서 함께 배선). 배선이 들어오면 여기서 먼저 걸러낼 것.
            updateContent(tab) {
                $0.loadError = error
                $0.inFlight = nil
            }
        }
    }

    func fetch(tab: CollectionPickerTab, cursor: String?) async throws(RepositoryError) -> CursorPaginated<CollectionCard> {
        switch tab {
        case .mine:
            guard let userID = dependencies.currentUserID else {
                return CursorPaginated(items: [], hasNext: false, nextCursor: nil)
            }
            return try await dependencies.loadCollectionsUseCase
                .execute(userID: userID, cursor: cursor, size: Self.pageSize).0
        case .liked:
            return try await dependencies.loadLikedCollectionsUseCase
                .execute(cursor: cursor, size: Self.pageSize).0
        case .all:
            return try await dependencies.loadPublicCollectionsUseCase
                .execute(cursor: cursor, size: Self.pageSize)
        }
    }
}
