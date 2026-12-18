//
//  ProfileAccessError.swift
//  ProfileDomain
//
//  Created by YunHak Lee on 12/18/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation

import BaseDomain

/// 다른 사람의 프로필 정보(장르·작품 취향) 조회 전용 에러.
///
/// 프로필 조회에만 있는 실패 이유는 공용 `RepositoryError`에 넣지 않고 여기 둔다 — 공용 에러는 ArchLint
/// `repository-error-frozen`이 고정한다(#321). 그 밖의 실패는 `.repository`로 감싸 그대로 전달해, 세션 만료·
/// 네트워크 오류 같은 공용 처리가 깨지지 않게 한다(`SubmitFeedError`와 같은 모양).
/// 같은 실패가 유저 피드 조회에도 있지만 그쪽은 FeedDomain의 `LoadUserFeedsError`가 따로 표현한다
/// — 도메인끼리 의존을 만들지 않으려고 각자 둔다.
public enum ProfileAccessError: Error, Equatable, Sendable {
    /// 상대가 프로필을 비공개로 설정해 볼 수 없음(서버 `USER-015`).
    /// 내 세션 문제(`authenticationRequired`)와 원인이 달라 재로그인으로 해결되지 않는다.
    case privateProfile
    /// 그 밖의 조회 실패.
    case repository(RepositoryError)
}
