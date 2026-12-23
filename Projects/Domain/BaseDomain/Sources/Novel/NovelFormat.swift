//
//  NovelFormat.swift
//  BaseDomain
//
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

/// 작품 유형. 같은 원작이라도 웹소설과 웹툰은 서로 다른 작품이다.
public enum NovelFormat: Sendable, CaseIterable {
    case webtoon
    case webnovel
}
