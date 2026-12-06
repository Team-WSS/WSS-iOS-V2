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

    struct TabContent {
        var items: [CollectionCard] = []
        /// 첫 페이지를 받기 전(또는 재시도 중) — 실패·빈 상태와 겹치지 않게 첫 로드에만 켠다.
        var isLoading = true
        var isLoadingMore = false
        /// 첫 페이지든 더보기든 실패하면 그 탭 자리를 실패 뷰로 덮는다(`Feature/CLAUDE.md` 로드 실패 표현 계약).
        var loadError: RepositoryError?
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
        /// 화면을 떠날 때 — 진행 중인 로드를 모두 취소하고 슬롯을 비운다. 이 화면 자신은 아무것도 push하지 않지만
        /// App이 딥링크 화면을 같은 스택 위에 push할 수 있어 `onDisappear` 뒤에 **같은 VM으로 다시 나타날 수 있다** —
        /// 그래서 취소만 하지 않고 다시 로드할 수 있는 상태로 되돌린다.
        case close
    }

    // MARK: - Output

    private(set) var state = State()

    // MARK: - Property

    private struct Bookkeeping {
        var nextCursor: String?
        var hasNext = false
        var hasLoaded = false
        var task: Task<Void, Never>?
    }
    @ObservationIgnored private var bookkeeping: [CollectionPickerTab: Bookkeeping] = [:]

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
            guard bookkeeping[tab]?.task == nil else { break }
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
            // 취소한 쪽이 슬롯까지 비운다 — 취소된 `loadPage`는 아무것도 정리하지 않고 빠지므로, 여기서 안 비우면
            // 같은 VM으로 화면이 다시 나타날 때(위에 딥링크 화면이 push됐다 pop된 경우 등) `task == nil` 가드에 막혀
            // 로딩에서 못 빠져나온다(#317 2라운드 리뷰). 첫 페이지가 끝나지 않은 탭은 `hasLoaded == false`라
            // 다음 `.load`/`.selectTab`이 처음부터 다시 받고, 더보기는 마지막 카드가 다시 보일 때 이어진다.
            for tab in CollectionPickerTab.allCases where bookkeeping[tab]?.task != nil {
                bookkeeping[tab]?.task?.cancel()
                bookkeeping[tab]?.task = nil
                updateContent(tab) { $0.isLoadingMore = false }
            }
        }
    }
}

// MARK: - Action Handling

private extension CollectionPickerViewModel {

    func loadIfNeeded(_ tab: CollectionPickerTab) {
        let book = bookkeeping[tab] ?? Bookkeeping()
        guard !book.hasLoaded, book.task == nil else { return }
        reload(tab)
    }

    func reload(_ tab: CollectionPickerTab) {
        bookkeeping[tab]?.task?.cancel()
        bookkeeping[tab] = Bookkeeping()
        updateContent(tab) {
            $0.items = []
            $0.isLoading = true
            $0.isLoadingMore = false
            $0.loadError = nil
        }
        bookkeeping[tab]?.task = Task { [weak self] in await self?.loadPage(tab: tab, cursor: nil) }
    }

    func loadMore(_ tab: CollectionPickerTab) {
        guard let book = bookkeeping[tab],
              book.hasNext, book.task == nil,
              let cursor = book.nextCursor,
              content(for: tab).loadError == nil else { return }
        updateContent(tab) { $0.isLoadingMore = true }
        bookkeeping[tab]?.task = Task { [weak self] in await self?.loadPage(tab: tab, cursor: cursor) }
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
            // 취소된 로드(재시도로 밀려남)는 아무것도 정리하지 않는다 — 자기를 밀어낸 새 로드의 슬롯을 지우지 않게.
            guard !Task.isCancelled else { return }
            updateContent(tab) { content in
                if cursor == nil {
                    content.items = page.items
                } else {
                    content.items.append(contentsOf: page.items)
                }
                content.isLoading = false
                content.isLoadingMore = false
            }
            bookkeeping[tab]?.nextCursor = page.nextCursor
            bookkeeping[tab]?.hasNext = page.hasNext
            bookkeeping[tab]?.hasLoaded = true
            bookkeeping[tab]?.task = nil
        } catch {
            guard !Task.isCancelled else { return }
            // 세션 종료(authenticationRequired)도 실패 뷰로 간다 — 작성 흐름 전체에 아직 로그인 이동 배선이 없어서다
            // (소소피드와 같은 예외, #319에서 함께 배선). 배선이 들어오면 여기서 먼저 걸러낼 것.
            updateContent(tab) {
                $0.isLoading = false
                $0.isLoadingMore = false
                $0.loadError = error
            }
            bookkeeping[tab]?.task = nil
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
