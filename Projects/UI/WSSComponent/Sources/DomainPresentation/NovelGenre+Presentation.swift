//
//  NovelGenre+Presentation.swift
//  WSSComponent
//
//  Created by YunhakLee on 5/18/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import BaseDomain
import SwiftUI
import DesignSystem

public extension NovelGenre {
    var displayName: String {
        switch self {
        case .fantasy:          "판타지"
        case .modernFantasy:    "현판"
        case .wuxia:            "무협"
        case .drama:            "드라마"
        case .mystery:          "미스터리"
        case .lightNovel:       "라노벨"
        case .romance:          "로맨스"
        case .romanceFantasy:   "로판"
        case .BL:               "BL"
        case .action:           "액션"
        case .daily:            "일상"
        case .comedy:           "개그"
        case .sports:           "스포츠"
        case .GL:               "GL"
        }
    }
    
    var iconImage: Image {
        switch self {
        case .fantasy:          WSSImage.icGenreF.swiftUIImage
        case .modernFantasy:    WSSImage.icGenreHF.swiftUIImage
        case .wuxia:            WSSImage.icGenreMH.swiftUIImage
        case .drama:            WSSImage.icGenreD.swiftUIImage
        case .mystery:          WSSImage.icGenreMT.swiftUIImage
        case .lightNovel:       WSSImage.icGenreLN.swiftUIImage
        case .romance:          WSSImage.icGenreR.swiftUIImage
        case .romanceFantasy:   WSSImage.icGenreRF.swiftUIImage
        case .BL:               WSSImage.icGenreBL.swiftUIImage
        case .action:           WSSImage.icGenreA.swiftUIImage
        case .daily:            WSSImage.icGenreL.swiftUIImage
        case .comedy:           WSSImage.icGenreC.swiftUIImage
        case .sports:           WSSImage.icGenreS.swiftUIImage
        case .GL:               WSSImage.icGenreGL.swiftUIImage
        }
    }
    
    var markImage: Image {
        switch self {
        case .fantasy:          WSSImage.icGenremarkF.swiftUIImage
        case .modernFantasy:    WSSImage.icGenremarkHF.swiftUIImage
        case .wuxia:            WSSImage.icGenremarkMH.swiftUIImage
        case .drama:            WSSImage.icGenremarkD.swiftUIImage
        case .mystery:          WSSImage.icGenremarkMT.swiftUIImage
        case .lightNovel:       WSSImage.icGenremarkLN.swiftUIImage
        case .romance:          WSSImage.icGenremarkR.swiftUIImage
        case .romanceFantasy:   WSSImage.icGenremarkRF.swiftUIImage
        case .BL:               WSSImage.icGenremarkBL.swiftUIImage
        case .action:           WSSImage.icGenremarkA.swiftUIImage
        case .daily:            WSSImage.icGenremarkL.swiftUIImage
        case .comedy:           WSSImage.icGenremarkC.swiftUIImage
        case .sports:           WSSImage.icGenremarkS.swiftUIImage
        case .GL:               WSSImage.icGenremarkGL.swiftUIImage
        }
    }
    
    var linkColor: Color {
        switch self {
        case .romance:          WSSColor.romanceLink.swiftUIColor
        case .romanceFantasy:   WSSColor.rofanLink.swiftUIColor
        case .fantasy:          WSSColor.fantasyLink.swiftUIColor
        case .modernFantasy:    WSSColor.modernLink.swiftUIColor
        case .wuxia:            WSSColor.wuxiaLink.swiftUIColor
        case .mystery:          WSSColor.mysteryLink.swiftUIColor
        case .drama:            WSSColor.dramaLink.swiftUIColor
        case .lightNovel:       WSSColor.lightLink.swiftUIColor
        case .BL:               WSSColor.blLink.swiftUIColor
        case .action:           WSSColor.actionLink.swiftUIColor
        case .daily:            WSSColor.dailyLink.swiftUIColor
        case .comedy:           WSSColor.comedyLink.swiftUIColor
        case .sports:           WSSColor.sportsLink.swiftUIColor
        case .GL:               WSSColor.glLink.swiftUIColor
        }
    }
    
    var blockColor: Color {
        switch self {
        case .romance:          WSSColor.romanceBlock.swiftUIColor
        case .romanceFantasy:   WSSColor.rofanBlock.swiftUIColor
        case .fantasy:          WSSColor.fantasyBlock.swiftUIColor
        case .modernFantasy:    WSSColor.modernBlock.swiftUIColor
        case .wuxia:            WSSColor.wuxiaBlock.swiftUIColor
        case .mystery:          WSSColor.mysteryBlock.swiftUIColor
        case .drama:            WSSColor.dramaBlock.swiftUIColor
        case .lightNovel:       WSSColor.lightBlock.swiftUIColor
        case .BL:               WSSColor.blBlock.swiftUIColor
        case .action:           WSSColor.actionBlock.swiftUIColor
        case .daily:            WSSColor.dailyBlock.swiftUIColor
        case .comedy:           WSSColor.comedyBlock.swiftUIColor
        case .sports:           WSSColor.sportsBlock.swiftUIColor
        case .GL:               WSSColor.glBlock.swiftUIColor
        }
    }
}

public extension NovelGenre {
    static let myFeedFilter: [NovelGenre] = [
        .fantasy, .modernFantasy, .wuxia, .romance, .romanceFantasy, .BL,
        .daily, .drama, .action, .sports, .comedy, .lightNovel, .mystery, .GL
    ]

    static let searchGenre: [NovelGenre] = [
        .fantasy, .modernFantasy, .wuxia, .romance, .romanceFantasy, .BL,
        .daily, .drama, .action, .sports, .comedy, .lightNovel, .mystery, .GL
    ]

    /// 프로필 편집 화면(마이페이지) 장르 선택 전용 순서 — 다른 목록들과 의도적으로 다른 별개 목록.
    static let profileEditGenre: [NovelGenre] = [
        .fantasy, .modernFantasy, .wuxia, .romance, .romanceFantasy, .BL,
        .daily, .drama, .action, .sports, .comedy, .lightNovel, .mystery, .GL
    ]

    /// 온보딩 장르 선택 화면(3열 배지 그리드) 전용 순서 — 다른 목록들과 의도적으로 다른 별개 목록.
    static let onboardingGenre: [NovelGenre] = [
        .fantasy, .modernFantasy, .wuxia, .romance, .romanceFantasy, .BL,
        .daily, .drama, .action, .sports, .comedy, .lightNovel, .mystery, .GL
    ]

    /// 서재 필터 시트 장르 탭 전용 순서.
    static let libraryFilterGenre: [NovelGenre] = [
        .fantasy, .modernFantasy, .wuxia, .romance, .romanceFantasy, .BL,
        .daily, .drama, .action, .sports, .comedy, .lightNovel, .mystery, .GL
    ]

    /// 상세탐색 필터(정보 탭) 장르 그리드 전용 순서.
    static let detailSearchGenre: [NovelGenre] = [
        .fantasy, .modernFantasy, .wuxia, .romance, .romanceFantasy, .BL,
        .daily, .drama, .action, .sports, .comedy, .lightNovel, .mystery, .GL
    ]
}
