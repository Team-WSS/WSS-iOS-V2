//
//  WSSToastType.swift
//  WSSComponent
//
//  Created by Seoyeon Choi on 5/4/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation
import SwiftUI
import DesignSystem

public enum WSSToastType {
    case blockUser(nickname: String)
    case unknownUser
    case deleteBlockUser(nickname: String)
    /// 타유저 프로필의 컬렉션 섹션 — 컬렉션이 0개인 상대의 타이틀 행을 탭했을 때 안내
    /// (`UserPageFeature`, 사용자 확정).
    case noCollections
    /// 이미 신고한 피드에 같은 종류(스포일러/부적절)의 신고를 다시 시도했을 때(#255 QA —
    /// 서버 `REPORT-002` → `RepositoryError.alreadyReported`).
    case alreadyReportedFeed
    /// 이미 신고한 댓글에 같은 종류의 신고를 다시 시도했을 때(#255 QA — 서버 `REPORT-004` →
    /// `RepositoryError.alreadyReported`). 피드/댓글 문구를 분리해달라는 요청으로 `alreadyReportedFeed`와 나뉜다.
    case alreadyReportedComment

    case novelAlreadyConnected
    /// 피드 작성 — 이미 컬렉션이 연결된 글에서 '컬렉션 불러오기'를 눌렀을 때(#317, 작품과 같은 1개 제한).
    case collectionAlreadyConnected
    /// 피드 작성의 컬렉션 불러오기 — 내 비공개('나만 보는') 컬렉션을 골랐을 때. 선택되지 않는다(#317).
    case privateCollectionNotConnectable
    /// 피드 저장 — 연결한 컬렉션을 서버가 거부했을 때(고른 뒤 비공개 전환·차단 관계·삭제). 연결은 자동 해제된다(#317).
    case unavailableCollection
    case selectionOverLimit(count: Int)
    case limitAddImage(limitCount: Int)
    case novelReviewed
    case novelReviewDeleted
    case feedEdited
    
    case changePublic
    case changePrivate
    case changeInfo
    case editProfile
    
    case networkDelay
    case unknownError
}
