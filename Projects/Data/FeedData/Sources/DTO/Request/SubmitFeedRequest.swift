//
//  SubmitFeedRequest.swift
//  FeedData
//
//  Created by Lee Wonsun on 4/23/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation

/// 글 저장(작성·수정) multipart 요청에 담을 값.
///
/// 이미지가 `feed` 파트 JSON에 섞이지 않도록 일부러 `Encodable`을 채택하지 않는다(#318).
struct SubmitFeedRequest {
    let feed: SubmitFeedPayload
    /// `images` 파트로 보낸다. 서버는 첫 번째 이미지를 썸네일로 쓴다.
    let imageDatas: [Data]
}

/// `feed` 파트에 JSON으로 싣는 글 정보. 서버가 받는 필드만 둔다.
struct SubmitFeedPayload: Encodable {
    let feedContent: String
    let novelId: Int?
    /// 연결할 컬렉션. `nil`이면 키를 싣지 않고, 서버는 이를 "연결 안 함"(수정이면 연결 해제)으로 본다(#317).
    let collectionId: Int?
    let isSpoiler: Bool
    let isPublic: Bool
}
