//
//  SubmitFeedMultipartTests.swift
//  FeedDataTests
//
//  Created by YunHak Lee on 12/26/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation
import Testing

import BaseDomain
import FeedDomain
import FeedData
import Networking

/// 글 저장 요청이 서버로 나가는 모양(#318).
///
/// 이미지가 JSON에 중복으로 실린 버그는 요청을 조립하는 단계에서 생겼다. 그래서 요청 DTO가 아니라
/// 네트워크 클라이언트에 실제로 넘어간 multipart 파트를 확인한다.
@Suite("글 저장 요청")
struct SubmitFeedMultipartTests {

    @Test("글 정보 JSON에는 서버가 받는 다섯 값만 실리고 첨부 이미지는 실리지 않는다", arguments: FeedSaving.allCases)
    func feedPartContainsOnlyServerFields(saving: FeedSaving) async throws {
        let client = MockNetworkingClient()

        try await saving.save(
            makeDraft(novelID: 7, collectionID: 31),
            imageDatas: [Data("첫 장".utf8), Data("둘째 장".utf8)],
            through: client
        )

        let feedJSON = try client.sentFeedJSON()
        #expect(feedJSON == [
            "feedContent": "피드 본문",
            "novelId": 7,
            "collectionId": 31,
            "isSpoiler": true,
            "isPublic": false
        ] as NSDictionary)
    }

    @Test("작품과 컬렉션을 연결하지 않은 글은 글 정보 JSON에 두 id의 키가 없다", arguments: FeedSaving.allCases)
    func feedPartOmitsKeysOfMissingConnections(saving: FeedSaving) async throws {
        let client = MockNetworkingClient()

        try await saving.save(makeDraft(), imageDatas: [], through: client)

        // 서버는 키 생략을 "연결 안 함"(수정이면 연결 해제)으로 본다.
        let feedJSON = try client.sentFeedJSON()
        #expect(feedJSON == [
            "feedContent": "피드 본문",
            "isSpoiler": true,
            "isPublic": false
        ] as NSDictionary)
    }

    @Test(
        "스포일러와 공개 여부는 글에서 고른 대로 실린다",
        arguments: FeedSaving.allCases,
        [
            (isSpoiler: false, isPrivate: false),
            (isSpoiler: false, isPrivate: true),
            (isSpoiler: true, isPrivate: false),
            (isSpoiler: true, isPrivate: true)
        ]
    )
    func feedPartKeepsChosenFlags(saving: FeedSaving, choice: (isSpoiler: Bool, isPrivate: Bool)) async throws {
        let client = MockNetworkingClient()
        let draft = makeDraft(isSpoiler: choice.isSpoiler, isPrivate: choice.isPrivate)

        try await saving.save(draft, imageDatas: [], through: client)

        let feedJSON = try client.sentFeedJSON()
        #expect(feedJSON["isSpoiler"] as? Bool == choice.isSpoiler)
        // 글은 "나만 보기"로 고르지만 서버는 반대 뜻인 "공개"로 받는다.
        #expect(feedJSON["isPublic"] as? Bool == !choice.isPrivate)
    }

    @Test("첨부 이미지는 이미지 파트에 첨부한 순서대로 한 번씩 실린다", arguments: FeedSaving.allCases)
    func imagePartsKeepAttachedOrder(saving: FeedSaving) async throws {
        let client = MockNetworkingClient()
        // 이미지로 디코딩되지 않는 데이터는 압축기가 원본을 그대로 돌려줘, 보낸 값을 그대로 비교할 수 있다.
        let imageDatas = [Data("첫 장".utf8), Data("둘째 장".utf8), Data("셋째 장".utf8)]

        try await saving.save(makeDraft(), imageDatas: imageDatas, through: client)

        // 서버는 첫 번째 이미지를 썸네일로 쓴다.
        #expect(try client.sentImages() == imageDatas)
    }
}

// MARK: - Fixtures

/// 같은 요청 모양을 쓰는 두 가지 저장.
enum FeedSaving: CaseIterable, CustomTestStringConvertible {
    case submit
    case edit

    var testDescription: String {
        switch self {
        case .submit: "작성"
        case .edit: "수정"
        }
    }

    fileprivate func save(
        _ draft: FeedDraft,
        imageDatas: [Data],
        through client: MockNetworkingClient
    ) async throws {
        let repository = FeedDataFactory.makeFeedRepository(client: client)
        switch self {
        case .submit: try await repository.submitFeed(draft, imageDatas: imageDatas)
        case .edit: try await repository.editFeed(id: FeedID(10), draft: draft, imageDatas: imageDatas)
        }
    }
}

/// 보낸 요청을 기록하고, 저장 성공 응답을 돌려준다.
private final class MockNetworkingClient: NetworkingRequestable, @unchecked Sendable {
    private var sentEndpoints: [Endpoint] = []

    func request(_ endPoint: Endpoint) async throws -> Data {
        sentEndpoints.append(endPoint)
        return Data(#"{"imagesCount":0,"imageUrls":[]}"#.utf8)
    }

    /// `feed` 파트를 네트워크 레이어와 같은 방식(기본 `JSONEncoder`)으로 인코딩한 JSON.
    func sentFeedJSON() throws -> NSDictionary {
        let values = try sentParts().compactMap { part -> (any Encodable)? in
            guard case .json(keyName: "feed", let value) = part else { return nil }
            return value
        }
        try #require(values.count == 1)
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(values[0]))
        return try #require(object as? NSDictionary)
    }

    func sentImages() throws -> [Data] {
        try sentParts().compactMap { part in
            guard case .imageData(keyName: "images", let data, _, _) = part else { return nil }
            return data
        }
    }

    private func sentParts() throws -> [MultipartFormDataPart] {
        try #require(sentEndpoints.count == 1)
        guard case .multipart(let formData) = sentEndpoints[0].body else {
            Issue.record("multipart 요청이 아니다")
            return []
        }
        return formData.parts
    }
}

private func makeDraft(
    novelID: Int? = nil,
    collectionID: Int? = nil,
    isSpoiler: Bool = true,
    isPrivate: Bool = true
) -> FeedDraft {
    FeedDraft(
        content: "피드 본문",
        isSpoiler: isSpoiler,
        isPrivate: isPrivate,
        connectedNovel: novelID.map { ConnectedNovel(id: NovelID($0), title: "연결 작품") },
        connectedCollection: collectionID.map {
            ConnectedCollection(id: CollectionID($0), name: "취향 저격 로판", novelCount: 12)
        },
        attachedImages: []
    )
}
