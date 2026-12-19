//
//  NovelGenreMapperTests.swift
//  BaseDataTests
//
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Testing

import BaseData
import BaseDomain

@Suite("서버와 주고받는 장르")
struct NovelGenreMapperTests {

    @Suite("서버로 보내기")
    struct Sending {

        // 서버 장르 목록의 영문 값과 글자 하나까지 같아야 한다 — 다르면 서버가 그 장르를 못 알아듣는다.
        @Test("장르를 서버로 보낼 때 정해진 영문 서버 값으로 보낸다", arguments: [
            (NovelGenre.lightNovel, "lightNovel"),
            (.wuxia, "wuxia"),
            (.fantasy, "fantasy"),
            (.romance, "romance"),
            (.BL, "BL"),
            (.romanceFantasy, "romanceFantasy"),
            (.modernFantasy, "modernFantasy"),
            (.drama, "drama"),
            (.mystery, "mystery"),
            (.action, "action"),
            (.daily, "daily"),
            (.comedy, "comedy"),
            (.sports, "sports"),
            (.GL, "GL")
        ])
        func sendsGenreAsServerValue(genre: NovelGenre, expected: String) {
            let value = genre.serverKey

            #expect(value == expected)
        }
    }

    @Suite("영문 서버 값 읽기")
    struct ReadingServerValue {

        // 홈 추천·피드·프로필 등 대부분의 응답이 이 값으로 장르를 보낸다.
        @Test("서버가 보낸 영문 서버 값을 그 장르로 읽는다", arguments: [
            ("lightNovel", NovelGenre.lightNovel),
            ("wuxia", .wuxia),
            ("fantasy", .fantasy),
            ("romance", .romance),
            ("BL", .BL),
            ("romanceFantasy", .romanceFantasy),
            ("modernFantasy", .modernFantasy),
            ("drama", .drama),
            ("mystery", .mystery),
            ("action", .action),
            ("daily", .daily),
            ("comedy", .comedy),
            ("sports", .sports),
            ("GL", .GL)
        ])
        func readsServerValue(value: String, expected: NovelGenre) {
            let genre = NovelGenre(serverKey: value)

            #expect(genre == expected)
        }

        @Test("영문 서버 값 앞뒤의 공백은 무시하고 읽는다", arguments: [
            " romance",   // 앞에 공백
            "romance ",   // 뒤에 공백
            "romance\n"   // 줄바꿈도 공백으로 본다
        ])
        func ignoresWhitespaceAroundServerValue(value: String) {
            let genre = NovelGenre(serverKey: value)

            #expect(genre == .romance)
        }

        @Test("앱이 모르는 영문 서버 값은 어떤 장르로도 읽지 않는다", arguments: [
            "horror",   // 서버가 앱보다 먼저 장르를 늘린 경우
            "로판"       // 한글 이름은 영문 서버 값이 아니다
        ])
        func doesNotReadUnknownServerValue(value: String) {
            let genre = NovelGenre(serverKey: value)

            #expect(genre == nil)
        }
    }

    @Suite("작품 상세의 한글 이름 읽기")
    struct ReadingKoreanName {

        // 작품 상세만 장르를 한글 이름으로 보낸다("로맨스/로판"을 '/'로 쪼갠 조각 하나하나).
        @Test("작품 상세가 보낸 한글 장르 이름을 그 장르로 읽는다", arguments: [
            ("라노벨", NovelGenre.lightNovel),
            ("무협", .wuxia),
            ("판타지", .fantasy),
            ("로맨스", .romance),
            ("BL", .BL),
            ("로판", .romanceFantasy),
            ("현판", .modernFantasy),
            ("드라마", .drama),
            ("미스터리", .mystery),
            ("액션", .action),
            ("일상", .daily),
            ("개그", .comedy),
            ("스포츠", .sports),
            ("GL", .GL)
        ])
        func readsKoreanName(name: String, expected: NovelGenre) {
            let genre = NovelGenre(koreanName: name)

            #expect(genre == expected)
        }

        @Test("한글 장르 이름 앞뒤의 공백은 무시하고 읽는다", arguments: [
            " 로판",   // 앞에 공백
            "로판 "    // 뒤에 공백
        ])
        func ignoresWhitespaceAroundKoreanName(name: String) {
            let genre = NovelGenre(koreanName: name)

            #expect(genre == .romanceFantasy)
        }

        @Test("앱이 모르는 한글 장르 이름은 어떤 장르로도 읽지 않는다")
        func doesNotReadUnknownKoreanName() {
            let genre = NovelGenre(koreanName: "공포")

            #expect(genre == nil)
        }
    }
}
