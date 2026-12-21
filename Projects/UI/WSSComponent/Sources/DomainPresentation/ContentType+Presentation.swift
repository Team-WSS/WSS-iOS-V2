//
//  ContentType+Presentation.swift
//  WSSComponent
//
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import BaseDomain

public extension ContentType {
    var displayName: String {
        switch self {
        case .webnovel: "웹소설"
        case .webtoon:  "웹툰"
        }
    }
}
