//
//  CollectionPickerView.swift
//  FeedFeature
//
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import SwiftUI

import BaseDomain
import CollectionDomain
import FeedDomain
import DesignSystem
import WSSComponent

/// 피드 작성 › 컬렉션 불러오기(#317). 작성 화면 위에 push된다(Figma 그대로, 사용자 확정).
/// 완료 없이 뒤로 가면 고른 것을 버린다. 동작 규칙은 `CollectionPickerViewModel` 참고.
struct CollectionPickerView: View {

    @State private var viewModel: CollectionPickerViewModel

    @Environment(\.dismiss) private var dismiss

    /// 완료로 닫힐 때만 발화 — 작성 화면이 연결하고 이 화면을 닫는다.
    private let onComplete: (ConnectedCollection) -> Void

    init(viewModel: CollectionPickerViewModel, onComplete: @escaping (ConnectedCollection) -> Void) {
        self._viewModel = State(initialValue: viewModel)
        self.onComplete = onComplete
    }

    var body: some View {
        VStack(spacing: 0) {
            WSSNavigationBar(title: "컬렉션 불러오기") {
                dismiss()
            } trailing: {
                completeButton
            }

            tabBar

            content
        }
        .wssCustomNavigationBar()
        .onAppear { viewModel.handle(.load) }
        .onDisappear { viewModel.handle(.close) }
        .showWSSToast(
            isPresented: Binding(
                get: { viewModel.state.isPrivateToastPresented },
                set: { if !$0 { viewModel.handle(.dismissPrivateToast) } }
            ),
            type: .privateCollectionNotConnectable
        )
    }
}

// MARK: - Toolbar

private extension CollectionPickerView {

    var completeButton: some View {
        Button {
            guard let collection = viewModel.selectedConnectedCollection else { return }
            onComplete(collection)
        } label: {
            Text("완료")
                .applyWSSFont(.title2, color: viewModel.canComplete ? .wssPrimary100 : .wssGray100)
        }
        .disabled(!viewModel.canComplete)
    }
}

// MARK: - Sections

private extension CollectionPickerView {

    var tabBar: some View {
        ZStack(alignment: .bottom) {
            Rectangle()
                .fill(Color.wssGray70)
                .frame(height: 1)

            HStack(spacing: 0) {
                ForEach(CollectionPickerTab.allCases, id: \.self) { tab in
                    tabButton(tab)
                }
            }
        }
    }

    func tabButton(_ tab: CollectionPickerTab) -> some View {
        let isSelected = tab == viewModel.state.selectedTab
        return Button {
            viewModel.handle(.selectTab(tab))
        } label: {
            VStack(spacing: 0) {
                Text(title(for: tab))
                    .applyWSSFont(.title2, color: isSelected ? .wssBlack : .wssGray100)
                    .lineLimit(1)
                    .padding(.vertical, 12)

                Rectangle()
                    .fill(isSelected ? Color.wssBlack : Color.clear)
                    .frame(height: 2)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .animation(.easeInOut(duration: 0.1), value: isSelected)
        }
        .buttonStyle(.plain)
    }

    /// 탭 이름 — Figma 기준 '전체 컬렉션'(기획 PDF의 '모든 컬렉션' 아님, #317).
    func title(for tab: CollectionPickerTab) -> String {
        switch tab {
        case .mine: "내 컬렉션"
        case .liked: "좋아요한 컬렉션"
        case .all: "전체 컬렉션"
        }
    }

    // 세 탭을 동시에 띄워 두고 보이는 쪽만 켠다 — 한 스크롤 뷰에서 내용만 갈아끼우면 스크롤 위치가 탭끼리
    // 공유된다(`CollectionFeature.CollectionListView`와 같은 함정·같은 해법).
    var content: some View {
        ZStack {
            ForEach(CollectionPickerTab.allCases, id: \.self) { tab in
                let isVisible = tab == viewModel.state.selectedTab
                tabContent(tab)
                    .opacity(isVisible ? 1 : 0)
                    .allowsHitTesting(isVisible)
                    .accessibilityHidden(!isVisible)
            }
        }
        .frame(maxHeight: .infinity)
    }

    @ViewBuilder
    func tabContent(_ tab: CollectionPickerTab) -> some View {
        let content = viewModel.content(for: tab)
        if let error = content.loadError {
            NetworkErrorView(error: error) { viewModel.handle(.retry(tab)) }
        } else if content.showsInitialLoading {
            LoadingView()
        } else if content.items.isEmpty {
            emptyView(tab)
        } else {
            collectionList(tab, content)
        }
    }

    @ViewBuilder
    func emptyView(_ tab: CollectionPickerTab) -> some View {
        switch tab {
        case .mine: WSSEmptyView(type: .collectionMine)
        case .liked: WSSEmptyView(type: .collectionLike)
        // 공개 컬렉션이 하나도 없는 경우 — 시안이 없고 사실상 생기지 않아 빈 화면으로 둔다.
        case .all: Color.clear
        }
    }

    func collectionList(_ tab: CollectionPickerTab, _ content: CollectionPickerViewModel.TabContent) -> some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                ForEach(content.items, id: \.id) { card in
                    collectionCard(card)
                        .onAppear {
                            if card.id == content.items.last?.id {
                                viewModel.handle(.loadMore(tab))
                            }
                        }
                }

                if content.showsLoadingMore {
                    ProgressView()
                        .padding(.vertical, 16)
                }
            }
            .padding(16)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
    }

    func collectionCard(_ card: CollectionCard) -> some View {
        Button {
            viewModel.handle(.select(card))
        } label: {
            WSSCollectionCard(
                name: card.name,
                description: card.description,
                novelCount: card.novelCount,
                coverURLs: card.recentNovels.map(\.thumbnailImage),
                accessory: .selection(isSelected: viewModel.state.selectedCollection?.id == card.id)
            ) {
                if card.isPrivate {
                    WSSCollectionPrivateLabel()
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        CollectionPickerView(
            viewModel: CollectionPickerViewModel(dependencies: .stub),
            onComplete: { _ in }
        )
    }
}
