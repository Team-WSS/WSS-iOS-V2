//
//  WSSCollectionCard.swift
//  WSSComponent
//
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import SwiftUI

import DesignSystem

/// 컬렉션 카드 — 제목(+ 우측 액세서리), "설명 · 작품 N" 부제, 표지 줄, 그 아래 화면별 꼬리(비공개 표시·작성자 등).
///
/// 컬렉션 목록·전체 컬렉션뷰(`CollectionFeature`)와 피드 작성의 컬렉션 불러오기(`FeedFeature`, #317)가 함께 쓴다
/// (#317에서 `CollectionFeature`의 `CollectionCardHeader`를 승격). 탭 동작은 호출부가 `Button` 등으로 감싼다.
/// 도메인 타입(`CollectionCard`)을 모르도록 표시 값만 받는다.
public struct WSSCollectionCard<Footer: View>: View {

    /// 제목 오른쪽에 붙는 것.
    public enum Accessory: Equatable {
        /// 상세로 들어가는 카드 — 오른쪽 화살표.
        case chevron
        /// 고르는 카드(컬렉션 불러오기) — 선택 체크.
        case selection(isSelected: Bool)
    }

    private let name: String
    private let description: String?
    private let novelCount: Int
    private let coverURLs: [URL?]
    private let coverSlotCount: Int
    private let accessory: Accessory
    private let footerSpacing: CGFloat
    private let footer: Footer

    /// - Parameters:
    ///   - coverSlotCount: 표지 슬롯 수(`WSSCollectionCoverStack` 참고).
    ///   - footerSpacing: 표지 줄과 꼬리 사이 간격. 화면마다 시안이 달라 호출부가 정한다.
    ///   - footer: 표지 아래에 붙는 것. 없으면 `EmptyView`를 쓰는 생성자를 쓴다.
    public init(
        name: String,
        description: String?,
        novelCount: Int,
        coverURLs: [URL?],
        coverSlotCount: Int = 5,
        accessory: Accessory = .chevron,
        footerSpacing: CGFloat = 8,
        @ViewBuilder footer: () -> Footer
    ) {
        self.name = name
        self.description = description
        self.novelCount = novelCount
        self.coverURLs = coverURLs
        self.coverSlotCount = coverSlotCount
        self.accessory = accessory
        self.footerSpacing = footerSpacing
        self.footer = footer()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            Spacer().frame(height: 16)

            // 꼬리 위 간격은 스택 spacing으로만 준다 — 꼬리가 `if`로 비면(`Optional` nil) 스택이 간격도 함께
            // 생략한다. 타입(`Footer.self != EmptyView.self`)으로 판단하면 조건부 꼬리가 비어도 간격이 남는다(#317 리뷰).
            VStack(alignment: .leading, spacing: footerSpacing) {
                WSSCollectionCoverStack(coverURLs: coverURLs, slotCount: coverSlotCount)

                footer
            }
        }
        .padding(.horizontal, 17)
        .padding(.vertical, 16)
        .background(Color.wssPrimary20)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .contentShape(Rectangle())
        // 카드를 한 장으로 합성한 뒤 눌림 흐림을 받게 한다 — 없으면 `Button`의 눌림 opacity가 겹쳐 놓인
        // 표지마다 따로 걸려, 아래 표지가 비쳐 보인다(#317 실측).
        .compositingGroup()
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 0) {
                Text(name)
                    .applyWSSFont(.title2, color: .wssGray300)
                    .lineLimit(1)

                Spacer()

                accessoryImage
                    .frame(width: 24, height: 24)
            }

            subtitle
        }
    }

    @ViewBuilder
    private var accessoryImage: some View {
        switch accessory {
        case .chevron:
            WSSImage.icNavigateRight.swiftUIImage
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .foregroundStyle(Color.wssGray300)
        case .selection(let isSelected):
            WSSSelectionCheckIcon(isSelected: isSelected, background: .tinted)
        }
    }

    private var subtitle: some View {
        HStack(spacing: 0) {
            if let description {
                Text(description)
                    .applyWSSFont(.label1, color: .wssGray300)
                    .lineLimit(1)

                Spacer().frame(width: 4)

                Circle()
                    .fill(Color.wssGray300)
                    .frame(width: 2, height: 2)

                Spacer().frame(width: 4)
            }

            HStack(spacing: 0) {
                Text("작품 ")
                    .applyWSSFont(.label1, color: .wssGray300)
                Text("\(novelCount)")
                    .applyWSSFont(.label1, color: .wssPrimary100)
            }

            Spacer().frame(width: 80)
        }
    }
}

public extension WSSCollectionCard where Footer == EmptyView {
    init(
        name: String,
        description: String?,
        novelCount: Int,
        coverURLs: [URL?],
        coverSlotCount: Int = 5,
        accessory: Accessory = .chevron
    ) {
        self.init(
            name: name,
            description: description,
            novelCount: novelCount,
            coverURLs: coverURLs,
            coverSlotCount: coverSlotCount,
            accessory: accessory,
            footer: { EmptyView() }
        )
    }
}

/// 내 비공개 컬렉션 표시("나만 보는 컬렉션") — 컬렉션 카드 꼬리에 붙는다.
public struct WSSCollectionPrivateLabel: View {

    public init() {}

    public var body: some View {
        HStack(spacing: 6) {
            WSSImage.icLock.swiftUIImage
                .resizable()
                .scaledToFit()
                .frame(width: 18, height: 18)

            Text("나만 보는 컬렉션")
                .applyWSSFont(.label1, color: .wssGray200)
        }
    }
}
