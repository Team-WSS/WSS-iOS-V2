//
//  FeedCollectionConnectionTests.swift
//  FeedDataTests
//
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation
import Testing
@testable import FeedData
@testable import FeedDataTesting
import FeedDomain
import BaseDomain
import Networking

/// 피드 글에 연결한 컬렉션을 서버와 주고받는 규칙(#317).
///
/// 응답 픽스처는 dev 서버 명세의 응답 예시 JSON 모양을 그대로 따른다 — 필드 이름이 서버와 어긋나면
/// 디코딩에서 바로 드러나게 하려고 DTO를 직접 만들지 않고 JSON을 디코딩한다.
@Suite("피드 컬렉션 연결")
struct FeedCollectionConnectionTests {

    // MARK: - 글 저장

    @Test("글을 작성할 때 연결한 컬렉션 id를 함께 보낸다")
    func submit_sendsConnectedCollectionID() async throws {
        let (sut, service) = makeRepository()

        try await sut.submitFeed(makeDraft(collectionID: 31), imageDatas: [])

        #expect(service.postedRequests.first?.collectionId == 31)
    }

    @Test("컬렉션을 연결하지 않은 글은 컬렉션 id 없이 보낸다")
    func submit_withoutCollection_sendsNoCollectionID() async throws {
        let (sut, service) = makeRepository()

        try await sut.submitFeed(makeDraft(collectionID: nil), imageDatas: [])

        #expect(service.postedRequests.first?.collectionId == nil)
    }

    @Test("글을 수정할 때 연결한 컬렉션 id를 함께 보낸다")
    func edit_sendsConnectedCollectionID() async throws {
        let (sut, service) = makeRepository()

        try await sut.editFeed(id: FeedID(10), draft: makeDraft(collectionID: 31), imageDatas: [])

        #expect(service.patchedRequests.first?.collectionId == 31)
    }

    @Test("수정에서 컬렉션을 해제한 글은 컬렉션 id 없이 보내 서버가 연결을 끊게 한다")
    func edit_afterRemovingCollection_sendsNoCollectionID() async throws {
        let (sut, service) = makeRepository()

        try await sut.editFeed(id: FeedID(10), draft: makeDraft(collectionID: nil), imageDatas: [])

        #expect(service.patchedRequests.first?.collectionId == nil)
    }

    // MARK: - 저장 거부

    @Test(
        "글을 작성할 때 서버가 연결한 컬렉션을 거부하면 연결할 수 없는 컬렉션 오류가 난다",
        arguments: Self.collectionRejections
    )
    func submit_rejectedCollection_throwsUnavailableCollection(rejection: CollectionRejection) async {
        let (sut, service) = makeRepository()
        service.postFeedResult = .failure(rejection.error)

        await #expect(throws: SubmitFeedError.unavailableCollection) {
            try await sut.submitFeed(makeDraft(collectionID: 31), imageDatas: [])
        }
    }

    @Test(
        "글을 수정할 때 서버가 연결한 컬렉션을 거부하면 연결할 수 없는 컬렉션 오류가 난다",
        arguments: Self.collectionRejections
    )
    func edit_rejectedCollection_throwsUnavailableCollection(rejection: CollectionRejection) async {
        let (sut, service) = makeRepository()
        service.patchFeedResult = .failure(rejection.error)

        await #expect(throws: SubmitFeedError.unavailableCollection) {
            try await sut.editFeed(id: FeedID(10), draft: makeDraft(collectionID: 31), imageDatas: [])
        }
    }

    @Test("컬렉션과 무관한 이유로 접근이 거부되면 기존처럼 접근 거부 오류가 난다")
    func submit_otherForbidden_throwsForbidden() async {
        let (sut, service) = makeRepository()
        service.postFeedResult = .failure(
            NetworkingError.responseFailure(code: 403, body: ErrorResponse(code: "FEED-999", message: "다른 이유"))
        )

        await #expect(throws: SubmitFeedError.repository(.forbidden)) {
            try await sut.submitFeed(makeDraft(collectionID: 31), imageDatas: [])
        }
    }

    @Test("컬렉션을 연결하지 않은 글은 같은 코드로 거부돼도 컬렉션 오류로 보지 않는다")
    func submit_withoutCollection_rejectionCode_followsCommonConversion() async {
        let (sut, service) = makeRepository()
        service.postFeedResult = .failure(
            NetworkingError.responseFailure(code: 404, body: ErrorResponse(code: "COLLECTION-001", message: "없음"))
        )

        await #expect(throws: SubmitFeedError.repository(.notFound)) {
            try await sut.submitFeed(makeDraft(collectionID: nil), imageDatas: [])
        }
    }

    @Test("서버로 가는 글 본문 JSON에 컬렉션 id가 collectionId 키로 실린다")
    func requestJSON_usesServerKeyForCollectionID() throws {
        let request = SubmitFeedRequest(
            feedContent: "피드 본문", novelId: nil, collectionId: 31,
            isSpoiler: false, isPublic: true, imageDatas: []
        )

        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any]

        #expect(json?["collectionId"] as? Int == 31)
    }

    @Test("연결 컬렉션이 없으면 글 본문 JSON에 collectionId 키를 아예 싣지 않는다")
    func requestJSON_omitsCollectionIDKeyWhenNotConnected() throws {
        let request = SubmitFeedRequest(
            feedContent: "피드 본문", novelId: nil, collectionId: nil,
            isSpoiler: false, isPublic: true, imageDatas: []
        )

        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any]

        // 서버는 키 생략을 "연결 안 함"(수정이면 연결 해제)으로 본다 — `null`을 싣는 구현으로 바뀌어도 이 계약은 지켜야 한다.
        #expect(json?.keys.contains("collectionId") == false)
    }

    // MARK: - 소소피드 목록

    @Test("소소피드에서 컬렉션을 연결하지 않은 글은 연결 컬렉션이 없다")
    func sosoFeed_nullCollection_hasNoConnection() async throws {
        let (sut, service) = makeRepository()
        service.getSosoFeedsResult = .success(try decodeFeedList(collection: "null"))

        let feed = try await sut.fetchSosoFeeds(option: .all, lastFeedID: FeedID(0)).items[0]

        #expect(feed.connectedCollection == .notConnected)
    }

    @Test("소소피드에서 사용할 수 있는 컬렉션은 id·제목·작품 수를 담는다")
    func sosoFeed_availableCollection_mapsInfo() async throws {
        let (sut, service) = makeRepository()
        service.getSosoFeedsResult = .success(try decodeFeedList(collection: Self.availableCardCollection))

        let feed = try await sut.fetchSosoFeeds(option: .all, lastFeedID: FeedID(0)).items[0]

        #expect(feed.connectedCollection == .available(
            ConnectedCollection(id: CollectionID(31), name: "취향 저격 로판", novelCount: 12)
        ))
    }

    @Test("소소피드에서 사용할 수 없는 컬렉션은 사용 불가로 표시한다")
    func sosoFeed_unavailableCollection_isUnavailable() async throws {
        let (sut, service) = makeRepository()
        service.getSosoFeedsResult = .success(try decodeFeedList(collection: Self.unavailableCardCollection))

        let feed = try await sut.fetchSosoFeeds(option: .all, lastFeedID: FeedID(0)).items[0]

        #expect(feed.connectedCollection == .unavailable)
    }

    @Test("사용할 수 있다면서 정보가 빠진 컬렉션은 목록을 깨뜨리지 않고 사용 불가로 표시한다")
    func sosoFeed_availableWithoutInfo_isUnavailable() async throws {
        let (sut, service) = makeRepository()
        let broken = #"{"isAvailable":true,"collectionId":null,"collectionName":null,"novelCount":null}"#
        service.getSosoFeedsResult = .success(try decodeFeedList(collection: broken))

        let feed = try await sut.fetchSosoFeeds(option: .all, lastFeedID: FeedID(0)).items[0]

        #expect(feed.connectedCollection == .unavailable)
    }

    // MARK: - 내 피드·작품 피드 탭 목록

    @Test("내 피드에서 사용할 수 있는 컬렉션은 id·제목·작품 수를 담는다")
    func myFeed_availableCollection_mapsInfo() async throws {
        let (sut, service) = makeRepository()
        service.getMyFeedsResult = .success(try decodeUserFeedList(collection: Self.availableCardCollection))
        let option = MyFeedOption(genres: [], includesUncategorized: true, visibilityType: .all, sortType: .recent)

        let feed = try await sut.fetchMyFeeds(option: option, lastFeedID: FeedID(0)).items[0]

        #expect(feed.connectedCollection.availableInfo?.id == CollectionID(31))
    }

    @Test("작품 피드 탭에서 사용할 수 있는 컬렉션은 id·제목·작품 수를 담는다")
    func novelFeed_availableCollection_mapsInfo() async throws {
        let (sut, service) = makeRepository()
        service.getNovelFeedsResult = .success(try decodeNovelFeedList(collection: Self.availableCardCollection))

        let feed = try await sut.fetchNovelFeeds(id: NovelID(7), lastFeedID: FeedID(0), size: nil).items[0]

        #expect(feed.connectedCollection.availableInfo?.id == CollectionID(31))
    }

    // MARK: - 피드 상세

    @Test("피드 상세에서 사용할 수 있는 컬렉션은 설명과 표지까지 담는다")
    func detail_availableCollection_mapsDescriptionAndCovers() async throws {
        let (sut, service) = makeRepository()
        let collection = #"""
        {"isAvailable":true,"collectionId":31,"collectionName":"취향 저격 로판","collectionDescription":"요즘 읽는 로판",
         "novelCount":12,"novelImages":["https://image.websoso/novel/1.png","https://image.websoso/novel/2.png"]}
        """#
        service.getFeedDetailResult = .success(try decodeFeedDetail(collection: collection))

        let detail = try await sut.fetchFeedDetail(id: FeedID(3))

        let info = try #require(detail.connectedCollection.availableInfo)
        #expect(info.basicInfo == ConnectedCollection(id: CollectionID(31), name: "취향 저격 로판", novelCount: 12))
        #expect(info.description == "요즘 읽는 로판")
        #expect(info.novelImageURLs == [
            URL(string: "https://image.websoso/novel/1.png"),
            URL(string: "https://image.websoso/novel/2.png")
        ])
    }

    @Test("피드 상세에서 설명이 없는 컬렉션은 설명 없이 담는다")
    func detail_collectionWithoutDescription_hasNoDescription() async throws {
        let (sut, service) = makeRepository()
        let collection = #"""
        {"isAvailable":true,"collectionId":31,"collectionName":"취향 저격 로판","collectionDescription":null,
         "novelCount":0,"novelImages":[]}
        """#
        service.getFeedDetailResult = .success(try decodeFeedDetail(collection: collection))

        let detail = try await sut.fetchFeedDetail(id: FeedID(3))

        #expect(detail.connectedCollection.availableInfo?.description == nil)
        #expect(detail.connectedCollection.availableInfo?.novelImageURLs == [])
    }

    @Test("피드 상세에서 사용할 수 없는 컬렉션은 사용 불가로 표시한다")
    func detail_unavailableCollection_isUnavailable() async throws {
        let (sut, service) = makeRepository()
        let collection = #"""
        {"isAvailable":false,"collectionId":null,"collectionName":null,"collectionDescription":null,
         "novelCount":null,"novelImages":null}
        """#
        service.getFeedDetailResult = .success(try decodeFeedDetail(collection: collection))

        let detail = try await sut.fetchFeedDetail(id: FeedID(3))

        #expect(detail.connectedCollection == .unavailable)
    }

    @Test("피드 상세에서 컬렉션을 연결하지 않은 글은 연결 컬렉션이 없다")
    func detail_nullCollection_hasNoConnection() async throws {
        let (sut, service) = makeRepository()
        service.getFeedDetailResult = .success(try decodeFeedDetail(collection: "null"))

        let detail = try await sut.fetchFeedDetail(id: FeedID(3))

        #expect(detail.connectedCollection == .notConnected)
    }
}

// MARK: - Fixtures

/// 서버가 저장 시점에 연결 컬렉션을 거부하는 세 경우 — 명세의 상태 코드·본문 그대로.
struct CollectionRejection: CustomTestStringConvertible, Sendable {
    let reason: String
    let status: Int
    let code: String

    var error: NetworkingError {
        .responseFailure(code: status, body: ErrorResponse(code: code, message: reason))
    }

    var testDescription: String { reason }
}

private extension FeedCollectionConnectionTests {

    static let collectionRejections = [
        CollectionRejection(reason: "컬렉션이 비공개로 바뀜", status: 400, code: "FEED-006"),
        CollectionRejection(reason: "컬렉션 작성자와 차단 관계", status: 403, code: "BLOCK-007"),
        CollectionRejection(reason: "컬렉션이 삭제됨", status: 404, code: "COLLECTION-001"),
    ]

    static let availableCardCollection =
        #"{"isAvailable":true,"collectionId":31,"collectionName":"취향 저격 로판","novelCount":12}"#
    static let unavailableCardCollection =
        #"{"isAvailable":false,"collectionId":null,"collectionName":null,"novelCount":null}"#

    func makeRepository() -> (DefaultFeedRepository, MockFeedService) {
        let service = MockFeedService()
        return (DefaultFeedRepository(service: service), service)
    }

    func makeDraft(collectionID: Int?) -> FeedDraft {
        FeedDraft(
            content: "피드 본문",
            isSpoiler: false,
            isPrivate: false,
            connectedNovel: nil,
            connectedCollection: collectionID.map {
                ConnectedCollection(id: CollectionID($0), name: "취향 저격 로판", novelCount: 12)
            },
            attachedImages: []
        )
    }

    /// 소소피드·작품 피드 탭 카드 — 명세 응답 예시의 카드 하나에 `collection`만 바꿔 끼운다.
    func feedCardJSON(collection: String) -> String {
        #"""
        {"feedId":3,"userId":7,"nickname":"웹소소","avatarImage":"https://image.websoso/avatar/1.png",
         "createdDate":"3일 전","feedContent":"피드 본문","likeCount":3,"isLiked":false,"commentCount":2,
         "novelId":null,"title":null,"novelRatingCount":null,"novelRating":null,"isSpoiler":false,
         "isModified":false,"isMyFeed":false,"isPublic":true,"thumbnailUrl":null,"imageCount":0,
         "genreName":null,"userNovelRating":null,"feedWriterNovelRating":null,"collection":
        """# + collection + "}"
    }

    func decodeFeedList(collection: String) throws -> FeedListResponse {
        try decode(#"{"isLoadable":false,"feeds":["# + feedCardJSON(collection: collection) + "]}")
    }

    func decodeNovelFeedList(collection: String) throws -> NovelFeedListResponse {
        try decode(#"{"isLoadable":false,"feeds":["# + feedCardJSON(collection: collection) + "]}")
    }

    func decodeUserFeedList(collection: String) throws -> UserFeedListResponse {
        let card = #"""
        {"feedId":3,"feedContent":"피드 본문","createdDate":"3일 전","isSpoiler":false,"isModified":false,
         "isLiked":false,"likeCount":3,"commentCount":2,"novelId":null,"title":null,"novelRating":null,
         "novelRatingCount":null,"isPublic":true,"genre":null,"userNovelRating":null,"thumbnailUrl":null,
         "imageCount":0,"feedWriterNovelRating":null,"collection":
        """# + collection + "}"
        return try decode(#"{"isLoadable":false,"feedsCount":1,"feeds":["# + card + "]}")
    }

    func decodeFeedDetail(collection: String) throws -> FeedDetailResponse {
        try decode(#"""
        {"feedId":3,"userId":7,"nickname":"웹소소","avatarImage":"https://image.websoso/avatar/1.png",
         "createdDate":"3일 전","feedContent":"피드 본문","likeCount":3,"isLiked":false,"commentCount":2,
         "novelId":null,"title":null,"novelRatingCount":null,"novelRating":null,"relevantCategories":[],
         "isSpoiler":false,"isModified":false,"isMyFeed":false,"isPublic":true,"images":[],
         "novelThumbnailImage":null,"novelGenre":null,"novelAuthor":null,"feedWriterNovelRating":null,
         "novelDescription":null,"collection":
        """# + collection + "}")
    }

    func decode<T: Decodable>(_ json: String) throws -> T {
        try JSONDecoder().decode(T.self, from: Data(json.utf8))
    }
}
