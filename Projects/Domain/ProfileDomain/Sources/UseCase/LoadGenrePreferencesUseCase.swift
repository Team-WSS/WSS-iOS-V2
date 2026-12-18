//
//  LoadGenrePreferencesUseCase.swift
//  ProfileDomain
//
//  Created by Seoyeon Choi on 2/25/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation

import BaseDomain

public protocol LoadGenrePreferencesUseCase: Sendable {
    func execute(_ target: ProfileTarget) async throws(ProfileAccessError) -> [GenrePreference]
}

public final class DefaultLoadGenrePreferencesUseCase: LoadGenrePreferencesUseCase {
    
    private let profileRepository: ProfileRepository
    
    public init(profileRepository: ProfileRepository) {
        self.profileRepository = profileRepository
    }
    
    public func execute(_ target: ProfileTarget) async throws(ProfileAccessError) -> [GenrePreference] {
        try await profileRepository.fetchGenrePreferences(target)
    }
}
