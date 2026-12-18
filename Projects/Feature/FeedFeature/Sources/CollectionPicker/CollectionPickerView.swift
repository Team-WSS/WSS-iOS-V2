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

/// 피드 작성 › 컬렉션 불러오기(#317). 작성 화면 위에 **시트**로 뜬다(Figma `35037:48125`, 작품 연결 시트와 같은 방식).
/// 하단 '해당 컬렉션 연결' 버튼은 작품 연결 시트처럼 컬렉션을 골랐을 때만 나타난다(사용자 확정).
/// 연결 없이 X로 닫으면 고른 것을 버린다. 동작 규칙은 `CollectionPickerViewModel` 참고.
struct CollectionPickerView: View {

    @State private var viewModel: CollectionPickerViewModel

    /// '해당 컬렉션 연결'을 눌렀을 때만 발화 — 작성 화면이 연결하고 이 시트를 닫는다.
    private let onComplete: (ConnectedCollection) -> Void
    /// X를 눌렀을 때 — 작성 화면(VM)이 시트를 닫는다.
    private let onClose: () -> Void

    init(
        viewModel: CollectionPickerViewModel,
        onComplete: @escaping (ConnectedCollection) -> Void,
        onClose: @escaping () -> Void
    ) {
        self._viewModel = State(initialValue: viewModel)
        self.onComplete = onComplete
        self.onClose = onClose
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            tabBar

            content
                // 토스트는 목록 영역에 건다 — 시트 전체에 걸면 하단 연결 버튼을 덮는다(Figma는 버튼 위에 뜬다).
                .showWSSToast(
                    isPresented: Binding(
                        get: { viewModel.state.isPrivateToastPresented },
                        set: { if !$0 { viewModel.handle(.dismissPrivateToast) } }
                    ),
                    type: .privateCollectionNotConnectable
                )

            if viewModel.canComplete {
                connectButton
            }
        }
        .background(Color.wssWhite)
        .onAppear { viewModel.handle(.load) }
        .onDisappear { viewModel.handle(.close) }
    }
}

// MARK: - Header & CTA

private extension CollectionPickerView {

    var header: some View {
        HStack(alignment: .bottom, spacing: 0) {
            Text("컬렉션 불러오기")
                .applyWSSFont(.title1, color: .wssBlack)
                .padding(.leading, 5)
                .padding(.top, 10)
                .padding(.bottom, 15)

            Spacer()

            Button(action: onClose) {
                WSSImage.icCancelModal.swiftUIImage
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            // 터치 영역은 44, 시안의 65 틀은 버튼 바깥 여백으로 유지 — 여백은 버튼 영역이 아니다.
            // 65 전체가 버튼이던 시절엔 바로 아래 '전체 컬렉션' 탭을 누를 때 X가 같이 눌렸다(#328)
            .padding(10.5)
        }
        .padding(.leading, 20)
    }

    var connectButton: some View {
        WSSCTAButton(title: "해당 컬렉션 연결", titleSize: .medium) {
            guard let collection = viewModel.selectedConnectedCollection else { return }
            onComplete(collection)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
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
        // 공개 컬렉션이 하나도 없을 때 — 시안이 없어 다른 두 탭과 같은 빈 화면에 문구만 맞췄다(사용자 확정).
        case .all: WSSEmptyView(type: .collectionAll)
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
    CollectionPickerView(
        viewModel: CollectionPickerViewModel(dependencies: .stub),
        onComplete: { _ in },
        onClose: { }
    )
}
