//
//  FeedDetailResponse.swift
//  FeedData
//
//  Created by Lee Wonsun on 4/23/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

struct FeedDetailResponse: Decodable {
    let feedId: Int
    let userId: Int
    let nickname: String
    let avatarImage: String
    let createdDate: String
    let feedContent: String
    let likeCount: Int
    let isLiked: Bool
    let commentCount: Int
    let novelId: Int?
    let title: String?
    let novelRatingCount: Int?
    let novelRating: Float?
    let relevantCategories: [String]?
    let isSpoiler: Bool
    let isModified: Bool
    let isMyFeed: Bool
    let isPublic: Bool
    let images: [String]
    let novelThumbnailImage: String?
    let novelGenre: String?
    let novelAuthor: String?
    let novelContentType: String?
    let feedWriterNovelRating: Float?
    let novelDescription: String?
    /// 연결한 컬렉션. 연결하지 않았으면 `null`(#317).
    let collection: FeedDetailCollectionResponse?
}
