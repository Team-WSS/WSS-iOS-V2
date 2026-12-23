//
//  DefaultRecommendationService.swift
//  RecommendationData
//
//  Created by Seoyeon Choi on 4/26/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation
import Networking

struct DefaultRecommendationService: RecommendationService {
    
    private let network: NetworkingRequestable
    
    public init(network: NetworkingRequestable) {
        self.network = network
    }
    
    public func getTodayDiscovery(query: RecommendationQuery) async throws -> TodayDiscoveryNovelsResponse {
        try await network.request(
            RecommendationEndpoint.getTodayDiscovery(query),
            decodeTo: TodayDiscoveryNovelsResponse.self
        )
    }
    
    public func getTrendingFeeds() async throws -> TrendingFeedsResponse {
        try await network.request(
            RecommendationEndpoint.getTrendingFeeds,
            decodeTo: TrendingFeedsResponse.self
        )
    }
    
    public func getInterestFeeds() async throws -> InterestFeedsResponse {
        try await network.request(
            RecommendationEndpoint.getInterestFeeds,
            decodeTo: InterestFeedsResponse.self
        )
    }
    
    public func getPreferenceGenreNovels(query: RecommendationQuery) async throws -> PreferenceGenreNovelsResponse {
        try await network.request(
            RecommendationEndpoint.getPreferenceGenreNovels(query),
            decodeTo: PreferenceGenreNovelsResponse.self
        )
    }
    
    public func getSosopickNovels(query: RecommendationQuery) async throws -> SosopickNovelsResponse {
        try await network.request(
            RecommendationEndpoint.sosopickNovels(query),
            decodeTo: SosopickNovelsResponse.self
        )
    }
}
