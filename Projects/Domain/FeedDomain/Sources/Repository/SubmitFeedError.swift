//
//  SubmitFeedError.swift
//  FeedDomain
//
//  Created by YunHak Lee on 12/7/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation

import BaseDomain

/// 글 작성·수정(저장) 전용 에러.
///
/// 저장에만 있는 실패 이유는 공용 `RepositoryError`에 넣지 않고 여기 둔다 — 공용 에러가 화면마다의 사정으로
/// 불어나지 않게(#317). 그 밖의 실패는 `.repository`로 감싸 그대로 전달해, 세션 만료·네트워크 오류 같은
/// 공용 처리가 깨지지 않게 한다.
public enum SubmitFeedError: Error, Equatable, Sendable {
    /// 연결한 컬렉션을 쓸 수 없어 저장이 거부됨 — 고른 뒤 저장 전에 컬렉션이 비공개로 바뀌었거나,
    /// 작성자와 차단 관계가 생겼거나, 삭제된 경우.
    case unavailableCollection
    /// 그 밖의 저장 실패.
    case repository(RepositoryError)
}
