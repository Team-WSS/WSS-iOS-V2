//
//  NovelFormat+Mapper.swift
//  BaseData
//
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import BaseDomain

public extension NovelFormat {

    /// 값이 없거나 모르는 유형이면 웹소설로 본다(서버 기본값과 같다).
    init(serverKey: String?) {
        switch serverKey {
        case "WEBTOON": self = .webtoon
        default:        self = .webnovel
        }
    }
}
