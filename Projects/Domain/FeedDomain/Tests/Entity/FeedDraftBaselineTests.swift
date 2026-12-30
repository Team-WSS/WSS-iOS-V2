//
//  FeedDraftBaselineTests.swift
//  FeedDomain
//
//  Created by YunHak Lee on 12/6/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation
import Testing

import BaseDomain
import FeedDomain

private let romanceCollection = ConnectedCollection(id: CollectionID(22), name: "로판 입문용", novelCount: 5)

@Suite("글 작성·수정의 저장할 변경")
struct FeedDraftBaselineTests {

    @Suite("새 글 작성")
    struct Creating {

        @Test("아무것도 바꾸지 않으면 저장할 변경이 없다")
        func noChangesWhenUntouched() {
            let empty = makeDraft(content: "")
            let baseline = FeedDraftBaseline(original: empty)

            #expect(baseline.hasChanges(empty) == false)
        }

        @Test("내용을 쓰면 저장할 변경이 있다")
        func hasChangesAfterWriting() throws {
            let empty = makeDraft(content: "")
            let baseline = FeedDraftBaseline(original: empty)
            var written = empty
            try written.updateContent("재밌게 읽었어요")

            #expect(baseline.hasChanges(written))
        }
    }

    @Suite("글 수정")
    struct Editing {

        @Test("아무것도 바꾸지 않으면 저장할 변경이 없다")
        func noChangesWhenUntouched() {
            let detail = makeDetail(connectedCollection: .notConnected)
            let original = makeDraft(content: "본문")
            let baseline = FeedDraftBaseline(editing: detail, original: original)

            #expect(baseline.hasChanges(original) == false)
        }

        @Test("사용 불가 컬렉션이 붙은 글은 아무것도 바꾸지 않아도 저장할 변경이 있다")
        func hasChangesWhenUnavailableCollectionDropped() {
            let detail = makeDetail(connectedCollection: .unavailable)
            let original = makeDraft(content: "본문", connectedCollection: detail.reconnectableCollection)
            let baseline = FeedDraftBaseline(editing: detail, original: original)

            #expect(baseline.hasChanges(original))
        }

        @Test("사용할 수 있는 컬렉션이 붙은 글은 아무것도 바꾸지 않으면 저장할 변경이 없다")
        func noChangesWhenAvailableCollectionKept() {
            let detail = makeDetail(connectedCollection: .available(makeCollectionDetail(romanceCollection)))
            let original = makeDraft(content: "본문", connectedCollection: detail.reconnectableCollection)
            let baseline = FeedDraftBaseline(editing: detail, original: original)

            #expect(baseline.hasChanges(original) == false)
        }
    }
}

// MARK: - 준비

private func makeDraft(content: String, connectedCollection: ConnectedCollection? = nil) -> FeedDraft {
    FeedDraft(
        content: content,
        isSpoiler: false,
        isPrivate: false,
        connectedCollection: connectedCollection,
        attachedImages: []
    )
}

private func makeCollectionDetail(_ collection: ConnectedCollection) -> ConnectedCollectionDetail {
    ConnectedCollectionDetail(
        basicInfo: collection,
        description: "설명",
        novelImageURLs: [URL(string: "https://example.com/cover.png")]
    )
}

private func makeDetail(connectedCollection: CollectionConnection<ConnectedCollectionDetail>) -> FeedDetail {
    FeedDetail(
        id: FeedID(1),
        author: Author(userId: UserID(10), nickname: "작성자", profileImage: nil),
        createdDate: "2026-12-06",
        isModified: false,
        feedContent: "본문",
        feedImageURLs: [],
        connectedCollection: connectedCollection,
        likeCount: 0,
        isLiked: false,
        commentCount: 0,
        isSpoiler: false,
        isPublic: true
    )
}
