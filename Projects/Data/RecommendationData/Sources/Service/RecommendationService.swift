//
//  RecommendationService.swift
//  RecommendationData
//
//  Created by Seoyeon Choi on 3/18/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation
import Networking

protocol RecommendationService: Sendable {
    func getTodayDiscovery(query: RecommendationQuery) async throws -> TodayDiscoveryNovelsResponse
    func getTrendingFeeds() async throws -> TrendingFeedsResponse
    func getInterestFeeds() async throws -> InterestFeedsResponse
    func getPreferenceGenreNovels(query: RecommendationQuery) async throws -> PreferenceGenreNovelsResponse
    func getSosopickNovels(query: RecommendationQuery) async throws -> SosopickNovelsResponse
}
