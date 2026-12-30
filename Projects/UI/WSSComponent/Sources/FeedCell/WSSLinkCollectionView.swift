//
//  WSSLinkCollectionView.swift
//  WSSComponent
//
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import SwiftUI

import DesignSystem

// MARK: - Link Collection 구조체

/// 피드 셀에 연결된 컬렉션 행의 표시 값(#317). 사용 불가 컬렉션은 셀에서 행을 그리지 않으므로
/// (기획 문의 중 임시 처리, 사용자 확정) 이 값은 "보여줄 수 있는 컬렉션"일 때만 만든다.
public struct WSSLinkCollection {
    public let collectionName: String
    public let novelCount: Int
    public let linkCollectionTapped: () -> Void

    public init(collectionName: String, novelCount: Int, linkCollectionTapped: @escaping () -> Void) {
        self.collectionName = collectionName
        self.novelCount = novelCount
        self.linkCollectionTapped = linkCollectionTapped
    }
}

// MARK: - Link Collection 뷰

/// 피드 셀의 연결 컬렉션 행 — `컬렉션` 라벨 + 제목 + `N 작품` + 화살표. 연결 작품 행(`WSSLinkNovelView`)
/// 바로 아래에 같은 높이로 붙는다. 셀 컨테이너 탭(피드 상세 진입)보다 우선하도록 `Button`이다.
public struct WSSLinkCollectionView: View {

    let collectionName: String
    let novelCount: Int
    let linkCollectionTapped: () -> Void

    public init(collectionName: String, novelCount: Int, linkCollectionTapped: @escaping () -> Void) {
        self.collectionName = collectionName
        self.novelCount = novelCount
        self.linkCollectionTapped = linkCollectionTapped
    }

    public var body: some View {
        Button(action: linkCollectionTapped) {
            HStack(spacing: 0) {
                Text("컬렉션")
                    .applyWSSFont(.title3, color: .wssPrimary100)

                Spacer().frame(width: 6)

                Text(collectionName)
                    .applyWSSFont(.title3, color: .wssBlack)
                    .lineLimit(1)

                Spacer(minLength: 16)

                HStack(spacing: 2) {
                    Text("\(novelCount)")
                        .applyWSSFont(.label1, color: .wssPrimary100)
                    Text("작품")
                        .applyWSSFont(.label1, color: .wssGray300)
                }
                .fixedSize()

                Spacer().frame(width: 6)

                WSSImage.icNavigateRight.swiftUIImage
                    .renderingMode(.template)
                    .frame(width: 18, height: 18)
                    .foregroundStyle(Color.wssGray100)
            }
            .padding(.vertical, 13)
            .padding(.horizontal, 16)
            .background(Color.wssPrimary20)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    WSSLinkCollectionView(
        collectionName: "그림체 야르한 웹툰화 원작 이거 내 이모지양 아주 긴 제목",
        novelCount: 5,
        linkCollectionTapped: {}
    )
    .padding(16)
}
