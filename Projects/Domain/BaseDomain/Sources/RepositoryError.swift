//
//  RepositoryError.swift
//  BaseDomain
//
//  Created by Seoyeon Choi on 2/8/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation

/// 모든 저장소에 공통인 실패만 둔다. 케이스 목록은 ArchLint `repository-error-frozen`이 고정한다(#321) —
/// 기능 하나에만 있는 실패 이유는 그 기능 도메인에 전용 에러를 만든다
/// (`SubmitFeedError`·`ReportError`·`ProfileAccessError`·`LoadUserFeedsError`: 기능 케이스 + `.repository(RepositoryError)`).
public enum RepositoryError: Error, Equatable, Sendable {
    case networkUnavailable
    case authenticationRequired
    case serverUnavailable
    case invalidData
    case notFound
    /// 리소스는 존재하나 접근이 거부됨(HTTP 403 — 숨김 처리, 차단 등).
    case forbidden
    case unknown
}
