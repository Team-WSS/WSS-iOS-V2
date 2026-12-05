//
//  CollectionPickerDependencies+Stub.swift
//  FeedFeature
//
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation

import BaseDomain
import CollectionDomain

extension CollectionPickerDependencies {
    /// 프리뷰·네트워크 없는 진입점용 — 세 탭 모두 빈 목록을 돌려준다.
    static let stub = CollectionPickerDependencies(
        currentUserID: nil,
        loadCollectionsUseCase: StubLoadCollectionsUseCase(),
        loadLikedCollectionsUseCase: StubLoadLikedCollectionsUseCase(),
        loadPublicCollectionsUseCase: StubLoadPublicCollectionsUseCase()
    )
}

private struct StubLoadCollectionsUseCase: LoadCollectionsUseCase {
    func execute(userID: UserID, cursor: String?, size: Int) async throws(RepositoryError) -> (CursorPaginated<CollectionCard>, Int) {
        (CursorPaginated(items: [], hasNext: false, nextCursor: nil), 0)
    }
}

private struct StubLoadLikedCollectionsUseCase: LoadLikedCollectionsUseCase {
    func execute(cursor: String?, size: Int) async throws(RepositoryError) -> (CursorPaginated<CollectionCard>, Int) {
        (CursorPaginated(items: [], hasNext: false, nextCursor: nil), 0)
    }
}

private struct StubLoadPublicCollectionsUseCase: LoadPublicCollectionsUseCase {
    func execute(cursor: String?, size: Int) async throws(RepositoryError) -> CursorPaginated<CollectionCard> {
        CursorPaginated(items: [], hasNext: false, nextCursor: nil)
    }
}
