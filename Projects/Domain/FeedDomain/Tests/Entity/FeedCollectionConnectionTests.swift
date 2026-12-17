//
//  FeedCollectionConnectionTests.swift
//  FeedDomain
//
//  Created by YunHak Lee on 12/5/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation
import Testing

import BaseDomain
import FeedDomain

private let romanceCollection = ConnectedCollection(id: CollectionID(22), name: "로판 입문용", novelCount: 5)
private let horrorCollection = ConnectedCollection(id: CollectionID(31), name: "밤에 읽으면 안 되는 괴담", novelCount: 12)
private let connectedNovel = ConnectedNovel(id: NovelID(1), title: "괴담에 떨어져도 출근을 해야 하는구나", genre: .modernFantasy)

@Suite("피드 컬렉션 연결")
struct FeedCollectionConnectionTests {

    @Suite("글 작성")
    struct Writing {

        @Test("컬렉션을 고르면 글에 연결된다")
        func connectsCollection() throws {
            var draft = makeDraft()

            try draft.setConnectedCollection(romanceCollection)

            #expect(draft.connectedCollection == romanceCollection)
        }

        @Test("이미 컬렉션이 연결된 글에 다른 컬렉션을 연결하려 하면 연결할 수 없다는 오류가 난다")
        func throwsWhenCollectionAlreadyConnected() {
            var draft = makeDraft(connectedCollection: romanceCollection)

            #expect(throws: FeedDraft.ValidationError.connectedCollectionOverLimit) {
                try draft.setConnectedCollection(horrorCollection)
            }
        }

        @Test("이미 연결된 글에 다른 컬렉션을 연결하려 하면 기존 컬렉션이 그대로 남는다")
        func keepsConnectedCollectionWhenOverLimit() {
            var draft = makeDraft(connectedCollection: romanceCollection)

            try? draft.setConnectedCollection(horrorCollection)

            #expect(draft.connectedCollection == romanceCollection)
        }

        @Test("연결된 컬렉션을 해제하면 연결이 사라진다")
        func removesConnectedCollection() {
            var draft = makeDraft(connectedCollection: romanceCollection)

            draft.removeConnectedCollection()

            #expect(draft.connectedCollection == nil)
        }

        @Test("연결을 해제한 글에는 다른 컬렉션을 연결할 수 있다")
        func connectsAnotherCollectionAfterRemoving() throws {
            var draft = makeDraft(connectedCollection: romanceCollection)
            draft.removeConnectedCollection()

            try draft.setConnectedCollection(horrorCollection)

            #expect(draft.connectedCollection == horrorCollection)
        }

        @Test("작품이 연결된 글에 컬렉션을 연결해도 작품은 그대로 남는다")
        func keepsNovelWhenConnectingCollection() throws {
            var draft = makeDraft(connectedNovel: connectedNovel)

            try draft.setConnectedCollection(romanceCollection)

            #expect(draft.connectedNovel == connectedNovel)
            #expect(draft.connectedCollection == romanceCollection)
        }

        @Test("컬렉션이 연결된 글에도 작품을 연결할 수 있다")
        func connectsNovelWhenCollectionConnected() throws {
            var draft = makeDraft(connectedCollection: romanceCollection)

            try draft.setConnectedNovel(connectedNovel)

            #expect(draft.connectedNovel == connectedNovel)
            #expect(draft.connectedCollection == romanceCollection)
        }

        @Test("컬렉션을 해제해도 연결된 작품은 남는다")
        func keepsNovelWhenRemovingCollection() {
            var draft = makeDraft(connectedNovel: connectedNovel, connectedCollection: romanceCollection)

            draft.removeConnectedCollection()

            #expect(draft.connectedNovel == connectedNovel)
        }

        @Test("작품을 해제해도 연결된 컬렉션은 남는다")
        func keepsCollectionWhenRemovingNovel() {
            var draft = makeDraft(connectedNovel: connectedNovel, connectedCollection: romanceCollection)

            draft.removeConnectedNovel()

            #expect(draft.connectedCollection == romanceCollection)
        }
    }

    @Suite("글 수정 진입")
    struct EditingEntry {

        @Test("사용할 수 있는 컬렉션은 수정할 때 그대로 연결된다")
        func keepsAvailableCollectionForEditing() {
            let detail = makeDetail(connectedCollection: .available(makeCollectionDetail(romanceCollection)))

            let collection = detail.reconnectableCollection

            #expect(collection == romanceCollection)
        }

        @Test("사용할 수 없는 컬렉션은 수정할 때 연결이 해제된 상태로 시작한다")
        func dropsUnavailableCollectionForEditing() {
            let detail = makeDetail(connectedCollection: .unavailable)

            let collection = detail.reconnectableCollection

            #expect(collection == nil)
        }

        @Test("컬렉션을 연결하지 않은 글은 수정할 때도 연결이 없다")
        func noCollectionForEditingWhenNotConnected() {
            let detail = makeDetail(connectedCollection: .notConnected)

            let collection = detail.reconnectableCollection

            #expect(collection == nil)
        }
    }

    @Suite("목록 셀 갱신")
    struct ListRefresh {

        @Test("상세로 갱신하면 연결 컬렉션이 상세의 컬렉션으로 바뀐다")
        func refreshesCollectionFromDetail() {
            let local = makeTotalFeed(connectedCollection: .available(romanceCollection))
            let detail = makeDetail(connectedCollection: .available(makeCollectionDetail(horrorCollection)))

            let refreshed = local.updated(from: detail)

            #expect(refreshed.connectedCollection == .available(horrorCollection))
        }

        @Test("상세에서 컬렉션을 사용할 수 없게 됐으면 목록도 사용 불가로 바뀐다")
        func refreshesToUnavailable() {
            let local = makeTotalFeed(connectedCollection: .available(romanceCollection))
            let detail = makeDetail(connectedCollection: .unavailable)

            let refreshed = local.updated(from: detail)

            #expect(refreshed.connectedCollection == .unavailable)
        }

        @Test("상세에서 컬렉션 연결이 사라졌으면 목록에서도 사라진다")
        func refreshesToNotConnected() {
            let local = makeTotalFeed(connectedCollection: .available(romanceCollection))
            let detail = makeDetail(connectedCollection: .notConnected)

            let refreshed = local.updated(from: detail)

            #expect(refreshed.connectedCollection == .notConnected)
        }

        @Test("재조회 병합은 연결 컬렉션을 서버 값으로 유지한다")
        func preservingLikeStateKeepsServerCollection() {
            let server = makeTotalFeed(connectedCollection: .available(horrorCollection))
            let local = makeTotalFeed(connectedCollection: .available(romanceCollection))

            let merged = server.preservingLikeState(of: local)

            #expect(merged.connectedCollection == .available(horrorCollection))
        }

        @Test("작성자 정보를 채워 넣어도 연결 컬렉션은 그대로 남는다")
        func replacingAuthorKeepsCollection() {
            let feed = makeTotalFeed(connectedCollection: .available(horrorCollection))
            let me = Author(userId: UserID(10), nickname: "웹소소", profileImage: URL(string: "https://image.websoso/avatar/1.png"))

            let filled = feed.replacingAuthor(me)

            #expect(filled.author.nickname == "웹소소")
            #expect(filled.connectedCollection == .available(horrorCollection))
        }
    }
}

// MARK: - 준비

private func makeDraft(
    connectedNovel: ConnectedNovel? = nil,
    connectedCollection: ConnectedCollection? = nil
) -> FeedDraft {
    FeedDraft(
        content: "본문",
        isSpoiler: false,
        isPrivate: false,
        connectedNovel: connectedNovel,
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
        createdDate: "2026-12-05",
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

private func makeTotalFeed(connectedCollection: CollectionConnection<ConnectedCollection>) -> TotalFeed {
    TotalFeed(
        feedId: FeedID(1),
        createdDate: "2026-12-05",
        content: "본문",
        author: Author(userId: UserID(10), nickname: "작성자", profileImage: nil),
        likeCount: 0,
        isLiked: false,
        commentCount: 0,
        connectedCollection: connectedCollection,
        isSpoiler: false,
        isModified: false,
        isPublic: true,
        isMyFeed: false,
        imageCount: 0
    )
}
