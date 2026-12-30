//
//  FeedDraftBaseline.swift
//  FeedDomain
//
//  Created by YunHak Lee on 12/6/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation

/// 글 작성·수정을 시작한 시점의 기준 — "저장할 변경이 있는가"를 판단한다(작성 화면의 '완료' 활성).
public struct FeedDraftBaseline: Equatable, Sendable {

    private let original: FeedDraft
    /// 서버엔 사용 불가 컬렉션이 연결돼 있지만 수정 화면은 비운 채 시작했는가(`FeedDetail.reconnectableCollection`).
    private let dropsUnavailableCollection: Bool

    /// 새 글 작성 — 빈 draft가 기준.
    public init(original: FeedDraft) {
        self.original = original
        self.dropsUnavailableCollection = false
    }

    /// 글 수정 — 불러온 글(`detail`)과, 그 글로 채운 draft(`original`)가 기준.
    public init(editing detail: FeedDetail, original: FeedDraft) {
        self.original = original
        self.dropsUnavailableCollection = detail.connectedCollection == .unavailable
    }

    /// 저장할 변경이 있는가.
    ///
    /// 사용 불가 컬렉션을 비우고 시작한 글은 화면상 그대로여도 변경으로 친다 — 저장해야 서버 연결이 풀리고,
    /// 그 전까진 상세에 "찾을 수 없어요" 배너가 남는다(#317 사용자 확정).
    public func hasChanges(_ current: FeedDraft) -> Bool {
        current != original || dropsUnavailableCollection
    }
}
