//
//  ConnectedNovelDetail.swift
//  FeedDomain
//
//  Created by Seoyeon Choi on 1/29/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation
import BaseDomain

public struct ConnectedNovelDetail: Sendable {

    public let contentType: ContentType
    public let basicInfo: ConnectedNovel
    public let thumbnailImageURL: URL?
    public let descirption: String
    public private(set) var feedWriterRating: Float?

    public init(
        contentType: ContentType = .webnovel,
        basicInfo: ConnectedNovel,
        thumbnailImageURL: URL?,
        descirption: String,
        feedWriterRating: Float? = nil
    ) {
        self.contentType = contentType
        self.basicInfo = basicInfo
        self.thumbnailImageURL = thumbnailImageURL
        self.descirption = descirption
        self.feedWriterRating = feedWriterRating
    }
}
