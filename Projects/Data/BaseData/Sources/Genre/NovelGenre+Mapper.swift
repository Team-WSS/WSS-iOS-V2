//
//  NovelGenre+Mapper.swift
//  BaseData
//
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation

import BaseDomain

/// 서버 장르 문자열 ↔ `NovelGenre` 변환의 **단일 진실 소스**.
///
/// 서버는 같은 장르를 두 형식으로 보낸다(서버 `GenreName`의 `label`/`koreanLabel`).
/// - **영문 서버 값**(`"romanceFantasy"`): 홈 추천·피드·프로필·검색/서재 필터 쿼리 등 대부분
/// - **한글 이름**(`"로판"`): 작품 상세 basic의 `novelGenres`(`"로맨스/로판"`처럼 `/`로 이어짐)
///
/// 모르는 문자열이면 `nil`을 돌려준다 — **throw하지 않는다.** 서버가 앱보다 먼저 장르를 늘려도
/// 매핑 실패가 화면 전체 실패로 번지지 않게, 각 매퍼가 그 항목만 건너뛰게 한다.
/// 읽을 때 앞뒤 공백·줄바꿈은 무시한다 — 공백 하나로 장르가 조용히 빠지지 않게.
public extension NovelGenre {

    /// 영문 서버 값으로 만든다. 앞뒤 공백은 무시한다. 모르는 값이면 `nil`.
    init?(serverKey: String) {
        let key = serverKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let genre = Self.allCases.first(where: { $0.serverKey == key }) else { return nil }
        self = genre
    }

    /// 서버 한글 이름으로 만든다. 앞뒤 공백은 무시한다. 모르는 이름이면 `nil`.
    init?(koreanName: String) {
        let name = koreanName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let genre = Self.allCases.first(where: { $0.koreanName == name }) else { return nil }
        self = genre
    }

    /// 서버로 보낼 때 쓰는 영문 서버 값.
    var serverKey: String {
        switch self {
        case .lightNovel:      "lightNovel"
        case .wuxia:           "wuxia"
        case .fantasy:         "fantasy"
        case .romance:         "romance"
        case .BL:              "BL"
        case .romanceFantasy:  "romanceFantasy"
        case .modernFantasy:   "modernFantasy"
        case .drama:           "drama"
        case .mystery:         "mystery"
        case .action:          "action"
        case .daily:           "daily"
        case .comedy:          "comedy"
        case .sports:          "sports"
        case .GL:              "GL"
        }
    }

    /// 서버 한글 이름. ⚠️ 화면 표기(`WSSComponent`의 `displayName`)와 **용도가 다르다**(`lightNovel`은 화면이 "라이트노벨", 서버가 "라노벨") —
    /// 이건 서버 계약이라 화면 문구가 바뀌어도 그대로 둔다.
    private var koreanName: String {
        switch self {
        case .lightNovel:      "라노벨"
        case .wuxia:           "무협"
        case .fantasy:         "판타지"
        case .romance:         "로맨스"
        case .BL:              "BL"
        case .romanceFantasy:  "로판"
        case .modernFantasy:   "현판"
        case .drama:           "드라마"
        case .mystery:         "미스터리"
        case .action:          "액션"
        case .daily:           "일상"
        case .comedy:          "개그"
        case .sports:          "스포츠"
        case .GL:              "GL"
        }
    }
}
