//
//  NovelFormat+Mapper.swift
//  BaseData
//
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import BaseDomain

public extension NovelFormat {

    /// 웹소설과 웹툰을 모두 요청할 때 서버로 보내는 값.
    static let allServerKey = "ALL"

    var serverKey: String {
        switch self {
        case .webnovel: "NOVEL"
        case .webtoon:  "WEBTOON"
        }
    }

    /// 값이 없거나 모르는 유형이면 웹소설로 본다(서버 기본값과 같다).
    init(serverKey: String?) {
        switch serverKey {
        case "WEBTOON": self = .webtoon
        default:        self = .webnovel
        }
    }
}
