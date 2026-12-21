//
//  ContentTypeMapperTests.swift
//  BaseDataTests
//
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Testing

import BaseData
import BaseDomain

@Suite("서버가 보낸 작품 유형")
struct ContentTypeMapperTests {

    @Test("서버가 보낸 작품 유형을 웹소설과 웹툰으로 구분해 읽는다", arguments: [
        ("NOVEL", ContentType.webnovel),
        ("WEBTOON", .webtoon)
    ])
    func readsServerValue(value: String, expected: ContentType) {
        let contentType = ContentType(serverKey: value)

        #expect(contentType == expected)
    }

    @Test("작품 유형이 없거나 앱이 모르는 유형이면 웹소설로 읽는다", arguments: [
        nil,           // 서버가 아직 유형을 보내지 않는 경우
        "AUDIOBOOK"    // 서버가 앱보다 먼저 유형을 늘린 경우
    ])
    func readsMissingOrUnknownValueAsWebnovel(value: String?) {
        let contentType = ContentType(serverKey: value)

        #expect(contentType == .webnovel)
    }
}
