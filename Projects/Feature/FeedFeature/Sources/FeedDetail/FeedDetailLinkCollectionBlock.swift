//
//  FeedDetailLinkCollectionBlock.swift
//  FeedFeature
//
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import SwiftUI

import BaseDomain
import FeedDomain
import DesignSystem
import WSSComponent

/// 피드 상세의 연결 컬렉션(#317) — 사용 가능하면 컬렉션 카드(탭 → 컬렉션 상세), 사용 불가(삭제·비공개·차단)면
/// "해당 컬렉션을 찾을 수 없어요" 배너(탭 동작 없음). 원인은 구분하지 않는다 — 서버가 `isAvailable`만 준다.
struct FeedDetailLinkCollectionBlock: View {

    let connection: CollectionConnection<ConnectedCollectionDetail>
    let onCollectionTapped: (CollectionID) -> Void

    var body: some View {
        switch connection {
        case .available(let detail):
            Button {
                onCollectionTapped(detail.basicInfo.id)
            } label: {
                WSSCollectionCard(
                    name: detail.basicInfo.name,
                    description: detail.description,
                    novelCount: detail.basicInfo.novelCount,
                    coverURLs: detail.novelImageURLs
                )
            }
            .buttonStyle(.plain)

        case .unavailable:
            unavailableBanner

        case .notConnected:
            // 상세 화면이 연결 안 함이면 이 블록을 아예 그리지 않는다 — 여백까지 함께 빠져야 해서 판단은 그쪽에 있다.
            EmptyView()
        }
    }

    private var unavailableBanner: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("해당 컬렉션을 찾을 수 없어요")
                .applyWSSFont(.title2, color: .wssGray300)

            Spacer().frame(height: 4)

            Text("삭제되거나 비공개된 컬렉션이에요")
                .applyWSSFont(.label1, color: .wssGray200)

            Spacer().frame(height: 16)

            WSSImage.imgCollectionUnavailable.swiftUIImage
                .frame(width: 38.494, height: 48)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .background(Color.wssGray80)
                .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 17)
        .padding(.vertical, 16)
        .background(Color.wssPrimary20)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
