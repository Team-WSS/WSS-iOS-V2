//
//  DefaultFeedRepository.swift
//  FeedData
//
//  Created by Lee Wonsun on 4/23/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation
import FeedDomain
import BaseDomain
import BaseData
import Networking

struct DefaultFeedRepository: FeedRepository {
    private let service: FeedService
    private let logger: DataLogger?
    private let storage: AppStorage
    private let imageCompressor: ImageCompressor
    private let pageSize = 20

    init(
        service: FeedService,
        logger: DataLogger? = nil,
        storage: AppStorage = UserDefaultsStorage(),
        imageCompressor: ImageCompressor = ImageCompressor()
    ) {
        self.service = service
        self.logger = logger
        self.storage = storage
        self.imageCompressor = imageCompressor
    }

    public func submitFeed(_ draft: FeedDraft, imageDatas: [Data]) async throws(SubmitFeedError) {
        let action = FeedAction.submitFeed

        let compressedImageDatas = await imageCompressor.compress(imageDatas)
        let request = SubmitFeedRequest(
            feed: SubmitFeedPayload(
                feedContent: draft.content,
                novelId: draft.connectedNovel?.id.value,
                collectionId: draft.connectedCollection?.id.value,
                isSpoiler: draft.isSpoiler,
                isPublic: !draft.isPrivate
            ),
            imageDatas: compressedImageDatas
        )
        do {
            _ = try await service.postFeed(request: request)
            logger?.logSuccess(action: action.name)
        } catch let error as NetworkingError {
            logger?.logNetworkError(action: action.name, error: error)
            throw Self.submitFeedError(from: error, connectsCollection: draft.connectedCollection != nil)
        } catch {
            logger?.logUnknownError(action: action.name, error: error)
            throw .repository(.unknown)
        }
    }

    public func editFeed(id: FeedID, draft: FeedDraft, imageDatas: [Data]) async throws(SubmitFeedError) {
        let action = FeedAction.editFeed

        let compressedImageDatas = await imageCompressor.compress(imageDatas)
        let request = SubmitFeedRequest(
            feed: SubmitFeedPayload(
                feedContent: draft.content,
                novelId: draft.connectedNovel?.id.value,
                collectionId: draft.connectedCollection?.id.value,
                isSpoiler: draft.isSpoiler,
                isPublic: !draft.isPrivate
            ),
            imageDatas: compressedImageDatas
        )
        do {
            _ = try await service.patchFeed(feedID: id.value, request: request)
            logger?.logSuccess(action: action.name)
        } catch let error as NetworkingError {
            logger?.logNetworkError(action: action.name, error: error)
            throw Self.submitFeedError(from: error, connectsCollection: draft.connectedCollection != nil)
        } catch {
            logger?.logUnknownError(action: action.name, error: error)
            throw .repository(.unknown)
        }
    }

    /// 저장(작성·수정) 실패 변환. 연결 컬렉션을 서버가 거부한 경우만 따로 가른다 — 상태 코드가 제각각(400·403·404)이라
    /// 응답 바디의 비즈니스 코드로 식별한다(`docs/CONVENTIONS.md` 주의사항, #317). 컬렉션을 연결하지 않은 글이면
    /// 같은 코드가 와도 컬렉션 탓이 아니므로 공용 변환을 따른다.
    private static let collectionRejectionCodes: Set<String> = ["FEED-006", "BLOCK-007", "COLLECTION-001"]

    private static func submitFeedError(from error: NetworkingError, connectsCollection: Bool) -> SubmitFeedError {
        if connectsCollection,
           case .responseFailure(_, let body) = error,
           let code = body?.code,
           collectionRejectionCodes.contains(code) {
            return .unavailableCollection
        }
        return .repository(error.toRepositoryError())
    }

    public func deleteFeed(id: FeedID) async throws(RepositoryError) {
        let action = FeedAction.deleteFeed
        do {
            try await service.deleteFeed(feedID: id.value)
            logger?.logSuccess(action: action.name)
        } catch let error as NetworkingError {
            logger?.logNetworkError(action: action.name, error: error)
            throw error.toRepositoryError()
        } catch {
            logger?.logUnknownError(action: action.name, error: error)
            throw .unknown
        }
    }

    public func fetchFeedDetail(id: FeedID) async throws(RepositoryError) -> FeedDetail {
        let action = FeedAction.fetchFeedDetail
        do {
            let response = try await service.getFeedDetail(feedID: id.value)
            let result = try FeedMapper.feedDetail(id: id, from: response)
            logger?.logSuccess(action: action.name)
            return result
        } catch let error as NetworkingError {
            logger?.logNetworkError(action: action.name, error: error)
            throw error.toRepositoryError()
        } catch let error as MappingError {
            logger?.logMappingError(action: action.name, error: error)
            throw .invalidData
        } catch {
            logger?.logUnknownError(action: action.name, error: error)
            throw .unknown
        }
    }

    public func fetchSosoFeeds(option: SosoFeedOption, lastFeedID: FeedID) async throws(RepositoryError) -> Paginated<TotalFeed> {
        let action = FeedAction.fetchSosoFeeds
        let query = GetSosoFeedsQuery(
            lastFeedId: lastFeedID.value,
            size: pageSize,
            feedsOption: option.rawValue
        )
        do {
            let response = try await service.getSosoFeeds(query: query)
            let result = FeedMapper.totalFeeds(from: response)
            logger?.logSuccess(action: action.name)
            return result
        } catch let error as NetworkingError {
            logger?.logNetworkError(action: action.name, error: error)
            throw error.toRepositoryError()
        } catch {
            logger?.logUnknownError(action: action.name, error: error)
            throw .unknown
        }
    }

    public func fetchUserFeeds(id: UserID, nickname: String, profileImage: URL?, lastFeedID: FeedID) async throws(LoadUserFeedsError) -> Paginated<TotalFeed> {
        let action = FeedAction.fetchUserFeeds
        let query = GetUserFeedsQuery(
            lastFeedId: lastFeedID.value,
            size: pageSize,
            isVisible: nil,
            isUnVisible: nil,
            genreNames: nil,
            sortCriteria: nil
        )
        do {
            let response = try await service.getUserFeeds(userID: id.value, query: query)
            // "내 피드"는 fetchMyFeeds로 별도 조회하므로 여기서는 항상 타 유저 피드다.
            let result = try FeedMapper.userFeeds(
                author: Author(userId: id, nickname: nickname, profileImage: profileImage),
                isMyFeed: false,
                from: response
            )
            logger?.logSuccess(action: action.name)
            return result
        } catch let error as NetworkingError {
            // 상대가 프로필을 비공개로 설정한 경우 — HTTP 상태 코드보다 서버 비즈니스 코드로 식별한다.
            if case .responseFailure(_, let body) = error, body?.code == "USER-015" {
                throw .privateProfile
            }
            logger?.logNetworkError(action: action.name, error: error)
            throw .repository(error.toRepositoryError())
        } catch let error as MappingError {
            logger?.logMappingError(action: action.name, error: error)
            throw .repository(.invalidData)
        } catch {
            logger?.logUnknownError(action: action.name, error: error)
            throw .repository(.unknown)
        }
    }

    public func fetchMyFeeds(option: MyFeedOption, lastFeedID: FeedID) async throws(RepositoryError) -> Paginated<TotalFeed> {
        let action = FeedAction.fetchMyFeeds
        let userID = storage.get(.userID) ?? 0
        // 연결 작품이 없는(장르 없는) 피드는 서버 장르 필터에서 그냥 빠지므로, 그런 피드도 포함하려면
        // genreNames에 "etc"를 명시적으로 함께 보내야 한다(서버 스펙 — 실제 NovelGenre 값이 아니라 서버 전용 sentinel).
        var genres = option.genres.map(\.serverKey)
        if option.includesUncategorized {
            genres.append("etc")
        }
        let (isVisible, isUnVisible) = FeedMapper.visibilityFlags(from: option.visibilityType)
        let query = GetUserFeedsQuery(
            lastFeedId: lastFeedID.value,
            size: 20,
            isVisible: isVisible,
            isUnVisible: isUnVisible,
            genreNames: genres.isEmpty ? nil : genres,
            // 서버는 RECENT/OLD 대문자를 받는다. 도메인 SortType의 rawValue는 소문자라 여기서 맞춘다
            // (CollectionDetailQuery와 동일 패턴). 서버 자체는 대소문자 무관이나 타 모듈과 표기 통일.
            sortCriteria: option.sortType.rawValue.uppercased()
        )
        do {
            let response = try await service.getMyFeeds(userID: userID, query: query)
            let result = try FeedMapper.userFeeds(
                author: Author(userId: UserID(userID), nickname: "", profileImage: nil),
                isMyFeed: true,
                from: response
            )
            logger?.logSuccess(action: action.name)
            return result
        } catch let error as NetworkingError {
            logger?.logNetworkError(action: action.name, error: error)
            throw error.toRepositoryError()
        } catch let error as MappingError {
            logger?.logMappingError(action: action.name, error: error)
            throw .invalidData
        } catch {
            logger?.logUnknownError(action: action.name, error: error)
            throw .unknown
        }
    }

    public func fetchNovelFeeds(id: NovelID, lastFeedID: FeedID, size: Int?) async throws(RepositoryError) -> Paginated<TotalFeed> {
        let action = FeedAction.fetchNovelFeeds
        do {
            let query = GetNovelFeedsQuery(lastFeedId: lastFeedID.value, size: size ?? pageSize)
            let response = try await service.getNovelFeeds(novelID: id.value, query: query)
            let result = try FeedMapper.novelFeeds(from: response)
            logger?.logSuccess(action: action.name)
            return result
        } catch let error as NetworkingError {
            logger?.logNetworkError(action: action.name, error: error)
            throw error.toRepositoryError()
        } catch let error as MappingError {
            logger?.logMappingError(action: action.name, error: error)
            throw .invalidData
        } catch {
            logger?.logUnknownError(action: action.name, error: error)
            throw .unknown
        }
    }

    public func addLike(id: FeedID) async throws(RepositoryError) {
        let action = FeedAction.addLike
        do {
            try await service.postLike(feedID: id.value)
            logger?.logSuccess(action: action.name)
        } catch let error as NetworkingError {
            logger?.logNetworkError(action: action.name, error: error)
            throw error.toRepositoryError()
        } catch {
            logger?.logUnknownError(action: action.name, error: error)
            throw .unknown
        }
    }

    public func deleteLike(id: FeedID) async throws(RepositoryError) {
        let action = FeedAction.deleteLike
        do {
            try await service.deleteLike(feedID: id.value)
            logger?.logSuccess(action: action.name)
        } catch let error as NetworkingError {
            logger?.logNetworkError(action: action.name, error: error)
            throw error.toRepositoryError()
        } catch {
            logger?.logUnknownError(action: action.name, error: error)
            throw .unknown
        }
    }
}
