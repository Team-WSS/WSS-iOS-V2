//
//  FeedDetailAssembly.swift
//  WSS-iOS
//
//  Created by Guryss on 8/19/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import SwiftUI

import BaseData
import BaseDomain
import CollectionDomain
import CommentDomain
import FeedDomain
import FeedFeature
import ProfileDomain
import SearchDomain
import SocialDomain

/// 피드 상세(`FeedFeatureFactory.makeFeedDetailView`) 조립 — 홈/피드/서재/My 4탭이 전부 같은 방식으로
/// push해서(#196) 공용으로 뽑았다. 화면 전환은 `onRoute`(`FeedDetailRoute` exhaustive switch, #253)로 받고 호출자별로 다르다(각 탭 Root가
/// 자기 `Destination` enum에 맞게 push해야 해서). 내 글 "수정" 드롭다운도 `makeEditFeedView`로 여기서
/// 같이 조립한다 — 수정 화면 자신이 `feedID`로 대상 피드를 불러오므로(#197) App은 UseCase만 물리면 된다.
///
/// ⚠️ **유저 프로필 탭(`.userProfile`)은 처음엔 `FeedDetailView`가 콜백 자체를 노출하지 않아 프로필 탭이
/// `print`만 찍는 죽은 버튼이었다(#197 뒤늦게 발견, 2026-08-28)** — `SosoFeedView`의 동명 콜백과 달리
/// 이 화면엔 애초에 파라미터가 없었다. `FeedDetailView`/`FeedFeatureFactory.makeFeedDetailView`까지
/// 함께 열어야 여기서 받을 수 있다 — 이 Assembly만 고쳐서 될 일이 아니었다.
@MainActor
enum FeedDetailAssembly {
    /// 로그인한 본인 글인지(수정/삭제 노출) 판단용. 로그인 직후 `syncUserBasicInfo()`가 채워두는 로컬
    /// 캐시를 그대로 읽는다(`OnboardingRootView.syncProfileThenFinish` 참고) — 별도 서버 호출 없음.
    static var currentUserID: Int? {
        UserDefaultsStorage().get(.userID)
    }

    static func makeView(
        feedID: FeedID,
        dependencies: AppDependencies,
        onRoute: @escaping (FeedDetailRoute) -> Void,
        onAuthenticationRequired: @escaping () -> Void = {}
    ) -> some View {
        FeedFeatureFactory.makeFeedDetailView(
            feedID: feedID,
            currentUserID: currentUserID,
            loadFeedDetailUseCase: DefaultLoadFeedUseCase(feedRepository: dependencies.feedRepository),
            feedLikeUseCase: DefaultLikeUseCase(feedRepository: dependencies.feedRepository),
            deleteFeedUseCase: DefaultDeleteFeedUseCase(repository: dependencies.feedRepository),
            loadCommentsUseCase: DefaultLoadCommentsUseCase(repository: dependencies.commentRepository),
            createCommentUseCase: DefaultCreateCommentUseCase(repository: dependencies.commentRepository),
            deleteCommentUseCase: DefaultDeleteCommentUseCase(repository: dependencies.commentRepository),
            editCommentUseCase: DefaultEditCommentUseCase(repository: dependencies.commentRepository),
            reportSpoilerFeedUseCase: DefaultReportSpoilerFeedUseCase(repository: dependencies.socialRepository),
            reportImproperFeedUseCase: DefaultReportImproperFeedUseCase(repository: dependencies.socialRepository),
            reportSpoilerCommentUseCase: DefaultReportSpoilerCommentUseCase(repository: dependencies.socialRepository),
            reportImproperCommentUseCase: DefaultReportImproperCommentUseCase(repository: dependencies.socialRepository),
            loadProfileUseCase: DefaultLoadProfileUseCase(profileRepository: dependencies.profileRepository),
            logger: dependencies.logger,
            analyticsTracker: dependencies.analyticsTracker,
            onRoute: onRoute,
            onAuthenticationRequired: onAuthenticationRequired
        )
    }

    /// `feedID`만 받아 수정 화면(`makeEditFeedView`)을 조립한다 — 대상 피드 로드는 그 화면 자신이 하므로
    /// App은 UseCase만 물리면 된다(#197, 빠른 화면 전환 우선 — 이전 화면에서 미리 준비해두지 않는다).
    /// - Parameter onSubmitted: 수정 제출 **성공**으로 닫힐 때 dismiss 직전 발화(#236) — 호출자(탭 Root)가
    ///   크로스스크린 피드백 채널로 "작성 완료" 토스트를 복귀 화면 위에 띄운다.
    static func makeEditFeedView(
        feedID: FeedID,
        dependencies: AppDependencies,
        onSubmitted: @escaping () -> Void
    ) -> some View {
        FeedFeatureFactory.makeEditFeedView(
            feedID: feedID,
            editFeedUseCase: DefaultEditFeedUseCase(repository: dependencies.feedRepository),
            searchNovelUseCase: DefaultSearchNovelUseCase(searchNovelRepository: dependencies.searchRepository),
            loadFeedDetailUseCase: DefaultLoadFeedUseCase(feedRepository: dependencies.feedRepository),
            appReviewUseCase: DefaultAppReviewRequestUseCase(repository: dependencies.appReviewRequestRepository),
            currentUserID: FeedDetailAssembly.currentUserID.map { UserID($0) },
            loadCollectionsUseCase: DefaultLoadCollectionsUseCase(collectionRepository: dependencies.collectionRepository),
            loadLikedCollectionsUseCase: DefaultLoadLikedCollectionsUseCase(collectionRepository: dependencies.collectionRepository),
            loadPublicCollectionsUseCase: DefaultLoadPublicCollectionsUseCase(collectionRepository: dependencies.collectionRepository),
            analyticsTracker: dependencies.analyticsTracker,
            onSubmitted: onSubmitted
        )
    }
}
