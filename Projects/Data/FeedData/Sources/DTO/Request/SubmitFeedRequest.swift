//
//  SubmitFeedRequest.swift
//  FeedData
//
//  Created by Lee Wonsun on 4/23/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation

struct SubmitFeedRequest: Encodable {
    let feedContent: String
    let novelId: Int?
    /// 연결할 컬렉션. `nil`이면 키를 싣지 않고, 서버는 이를 "연결 안 함"(수정이면 연결 해제)으로 본다(#317).
    let collectionId: Int?
    let isSpoiler: Bool
    let isPublic: Bool
    let imageDatas: [Data]
}
