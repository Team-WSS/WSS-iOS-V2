//
//  FeedDetail.swift
//  FeedDomain
//
//  Created by Seoyeon Choi on 1/29/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation
import BaseDomain

public struct FeedDetail: Sendable {
    
    public let id: FeedID
    public let author: Author
    public let createdDate: String
    
    public private(set) var isModified: Bool
    
    public private(set) var feedContent: String
    public private(set) var feedImageURLs: [URL?]
    
    public private(set) var connectedNovel: ConnectedNovelDetail?
    public private(set) var connectedCollection: CollectionConnection<ConnectedCollectionDetail>
    
    public private(set) var likeCount: Int
    public private(set) var isLiked: Bool
    public private(set) var commentCount: Int
    
    public let isSpoiler: Bool
    public let isPublic: Bool
    
    public init(
        id: FeedID,
        author: Author,
        createdDate: String,
        isModified: Bool,
        feedContent: String,
        feedImageURLs: [URL?],
        connectedNovel: ConnectedNovelDetail? = nil,
        connectedCollection: CollectionConnection<ConnectedCollectionDetail> = .notConnected,
        likeCount: Int,
        isLiked: Bool,
        commentCount: Int,
        isSpoiler: Bool,
        isPublic: Bool
    ) {
        self.id = id
        self.author = author
        self.createdDate = createdDate
        self.isModified = isModified
        self.feedContent = feedContent
        self.feedImageURLs = feedImageURLs
        self.connectedNovel = connectedNovel
        self.connectedCollection = connectedCollection
        self.likeCount = likeCount
        self.isLiked = isLiked
        self.commentCount = commentCount
        self.isSpoiler = isSpoiler
        self.isPublic = isPublic
    }
    
    // MARK: - Policy

    /// 글을 수정할 때 다시 연결해 둘 컬렉션.
    ///
    /// 사용 불가(삭제·비공개·차단)인 컬렉션은 다시 연결할 수 없으므로 연결 해제된 상태로 시작한다 —
    /// 그대로 저장하면 서버에서도 연결이 풀린다(#317 기획 전달사항).
    public var reconnectableCollection: ConnectedCollection? {
        connectedCollection.availableInfo?.basicInfo
    }

    public enum PolicyError: Error, Equatable {
        case negativeLikeCount
    }
    
    public mutating func toggleLike() throws {
        if isLiked {
            guard likeCount > 0 else {
                throw PolicyError.negativeLikeCount
            }
            likeCount -= 1
        } else {
            likeCount += 1
        }
        isLiked.toggle()
    }

    public mutating func addCommentCount() {
        commentCount += 1
    }

    public mutating func removeCommentCount() {
        guard commentCount > 0 else { return }
        commentCount -= 1
    }
}
