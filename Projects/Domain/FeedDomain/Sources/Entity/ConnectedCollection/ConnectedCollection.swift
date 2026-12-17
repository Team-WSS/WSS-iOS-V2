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

/// 연결 컬렉션 상태(`CollectionConnection`)에 담을 수 있는 정보 — 카드용(`ConnectedCollection`)과
/// 상세용(`ConnectedCollectionDetail`) 둘뿐이다. 컬렉션 정보가 아닌 타입이 상태에 들어가지 않게 막는다.
public protocol ConnectedCollectionInfo: Sendable, Hashable {
    /// 카드에 보이는 기본 정보(id·이름·작품 수).
    var basicInfo: ConnectedCollection { get }
}

extension ConnectedCollection: ConnectedCollectionInfo {
    public var basicInfo: ConnectedCollection { self }
}

extension ConnectedCollectionDetail: ConnectedCollectionInfo {}

/// 글에 연결된 컬렉션의 상태.
///
/// 컬렉션이 삭제·비공개되거나 작성자와 차단 관계가 되면 서버는 정보 없이 "사용 불가"만 알려준다.
/// 세 경우 모두 같은 배너를 보여주므로 원인은 구분하지 않는다.
public enum CollectionConnection<Info: ConnectedCollectionInfo>: Sendable, Hashable {
    /// 컬렉션을 연결하지 않은 글.
    case notConnected
    /// 연결했지만 삭제·비공개·차단으로 쓸 수 없다.
    case unavailable
    /// 연결했고 쓸 수 있다.
    case available(Info)

    /// 사용 가능할 때의 정보. 연결하지 않았거나 사용 불가면 `nil`.
    public var availableInfo: Info? {
        guard case .available(let info) = self else { return nil }
        return info
    }

    /// 카드용 상태로 줄인다 — 상세를 보고 돌아와 목록 셀을 맞출 때 쓴다. 상태는 그대로 두고 정보만 카드 정보로 바꾼다.
    public var basicConnection: CollectionConnection<ConnectedCollection> {
        switch self {
        case .notConnected: .notConnected
        case .unavailable: .unavailable
        case .available(let info): .available(info.basicInfo)
        }
    }
}
