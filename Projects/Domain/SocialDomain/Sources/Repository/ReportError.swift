//
//  ReportError.swift
//  SocialDomain
//
//  Created by YunHak Lee on 12/18/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation

import BaseDomain

/// 피드·댓글 신고 전용 에러.
///
/// 신고에만 있는 실패 이유는 공용 `RepositoryError`에 넣지 않고 여기 둔다 — 공용 에러는 ArchLint
/// `repository-error-frozen`이 고정한다(#321). 그 밖의 실패는 `.repository`로 감싸 그대로 전달해, 세션 만료·
/// 네트워크 오류 같은 공용 처리가 깨지지 않게 한다(`SubmitFeedError`와 같은 모양).
public enum ReportError: Error, Equatable, Sendable {
    /// 이미 신고한 피드/댓글에 같은 종류(스포일러/부적절)의 신고를 다시 시도함(서버 `REPORT-002`/`REPORT-004`).
    case alreadyReported
    /// 그 밖의 신고 실패.
    case repository(RepositoryError)
}
