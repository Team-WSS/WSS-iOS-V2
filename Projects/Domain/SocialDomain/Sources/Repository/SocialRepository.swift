//
//  SocialRepository.swift
//  SocialDomain
//
//  Created by YunhakLee on 2/26/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation

import BaseDomain

public protocol SocialRepository: Sendable {
    
    // MARK: - Block
    
    func blockUser(id: UserID) async throws(RepositoryError)
    func unblockUser(id: BlockID) async throws(RepositoryError)
    func loadBlockedUsers() async throws(RepositoryError) -> [BlockedUser]
    
    // MARK: - Report
    
    func reportSpoilerFeed(id: FeedID) async throws(ReportError)
    func reportImproperFeed(id: FeedID) async throws(ReportError)
    func reportSpoilerComment(feedID: FeedID, commentID: CommentID) async throws(ReportError)
    func reportImproperComment(feedID: FeedID, commentID: CommentID) async throws(ReportError)
}
