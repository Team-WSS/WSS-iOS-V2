//
//  ConnectedCollection.swift
//  FeedDomain
//
//  Created by YunHak Lee on 12/5/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation
import BaseDomain

/// 피드 글에 연결한 컬렉션 — 작성 화면 칩·피드 카드가 보여주는 만큼만 담는다.
public struct ConnectedCollection: Sendable, Hashable {

    public let id: CollectionID
    public let name: String
    public let novelCount: Int

    public init(id: CollectionID, name: String, novelCount: Int) {
        self.id = id
        self.name = name
        self.novelCount = novelCount
    }
}

/// 피드 상세가 보여주는 연결 컬렉션 — 카드 정보에 설명·표지를 더한다.
public struct ConnectedCollectionDetail: Sendable, Hashable {

    public let basicInfo: ConnectedCollection
    public let description: String?
    /// 컬렉션에 담긴 작품 표지. 서버가 준 순서 그대로다.
    public let novelImageURLs: [URL?]

    public init(basicInfo: ConnectedCollection, description: String?, novelImageURLs: [URL?]) {
        self.basicInfo = basicInfo
        self.description = description
        self.novelImageURLs = novelImageURLs
    }
}

/// 글에 연결된 컬렉션의 상태. 연결하지 않은 글은 이 값 자체가 `nil`이다.
///
/// 컬렉션이 삭제·비공개되거나 작성자와 차단 관계가 되면 서버는 정보 없이 "사용 불가"만 알려준다.
/// 세 경우 모두 같은 배너를 보여주므로 원인은 구분하지 않는다.
public enum CollectionConnection<Info: Sendable>: Sendable {
    case available(Info)
    case unavailable

    /// 사용 가능할 때의 정보. 사용 불가면 `nil`.
    public var availableInfo: Info? {
        guard case .available(let info) = self else { return nil }
        return info
    }

    /// 사용 가능할 때의 정보만 바꾸고, 사용 불가는 그대로 둔다.
    public func map<NewInfo: Sendable>(_ transform: (Info) -> NewInfo) -> CollectionConnection<NewInfo> {
        switch self {
        case .available(let info): .available(transform(info))
        case .unavailable: .unavailable
        }
    }
}

extension CollectionConnection: Equatable where Info: Equatable {}
extension CollectionConnection: Hashable where Info: Hashable {}
