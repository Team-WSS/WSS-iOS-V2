//
//  NovelFormat+Presentation.swift
//  WSSComponent
//
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import BaseDomain

public extension NovelFormat {
    var displayName: String {
        switch self {
        case .webnovel: "웹소설"
        case .webtoon:  "웹툰"
        }
    }
}
