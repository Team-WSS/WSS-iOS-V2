//
//  GenreSelectionAnalyticsEvent.swift
//  OnboardingFeature
//
//  Created by Claude on 9/7/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import BaseDomain
import Analytics

/// 온보딩 선호장르 선택 이벤트(#249). 장르마다 별도 이벤트.
enum GenreSelectionAnalyticsEvent: String, AnalyticsEvent {
    case romanceSelected = "onboding_prefer_R"
    case romanceFantasySelected = "onboding_prefer_RF"
    case fantasySelected = "onboding_prefer_F"
    case modernFantasySelected = "onboding_prefer_HF"
    case wuxiaSelected = "onboding_prefer_MH"
    case blSelected = "onboding_prefer_BL"
    case dramaSelected = "onboding_prefer_D"
    case mysterySelected = "onboding_prefer_M"
    case lightNovelSelected = "onboding_prefer_LN"
    case actionSelected = "onboding_prefer_AC"
    case dailySelected = "onboding_prefer_DA"
    case comedySelected = "onboding_prefer_CO"
    case sportsSelected = "onboding_prefer_SP"
    case glSelected = "onboding_prefer_GL"

    init(genre: NovelGenre) {
        switch genre {
        case .romance:         self = .romanceSelected
        case .romanceFantasy:  self = .romanceFantasySelected
        case .fantasy:         self = .fantasySelected
        case .modernFantasy:   self = .modernFantasySelected
        case .wuxia:           self = .wuxiaSelected
        case .BL:               self = .blSelected
        case .drama:            self = .dramaSelected
        case .mystery:          self = .mysterySelected
        case .lightNovel:       self = .lightNovelSelected
        case .action:           self = .actionSelected
        case .daily:            self = .dailySelected
        case .comedy:           self = .comedySelected
        case .sports:           self = .sportsSelected
        case .GL:               self = .glSelected
        }
    }
}
