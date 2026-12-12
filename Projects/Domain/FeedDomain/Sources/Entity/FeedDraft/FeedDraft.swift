//
//  FeedDraft.swift
//  FeedDomain
//
//  Created by Seoyeon Choi on 1/28/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation
import BaseDomain

public struct FeedDraft: Sendable, Equatable {
    
    public private(set) var content: String
    public private(set) var isSpoiler: Bool
    public private(set) var isPrivate: Bool
    public private(set) var connectedNovel: ConnectedNovel?
    /// 작품과 함께 연결할 수 있다(둘은 서로 막지 않는다).
    public private(set) var connectedCollection: ConnectedCollection?
    public private(set) var attachedImages: [AttachedImageID]

    // MARK: - init

    public init(
        content: String,
        isSpoiler: Bool,
        isPrivate: Bool,
        connectedNovel: ConnectedNovel? = nil,
        connectedCollection: ConnectedCollection? = nil,
        attachedImages: [AttachedImageID]
    ) {
        let limitedContent = String(content.prefix(Self.maxContentCount))
        let limitedImages = Array(attachedImages.prefix(Self.maxImageCount))
        
        self.content = limitedContent
        self.isSpoiler = isSpoiler
        self.isPrivate = isPrivate
        self.connectedNovel = connectedNovel
        self.connectedCollection = connectedCollection
        self.attachedImages = limitedImages
    }
    
    // MARK: - Policy
    
    public static let maxContentCount: Int = 2000
    public static let maxImageCount: Int = 5
    
    public enum ValidationError: Error, Equatable {
        case contentOverLimit(max: Int)
        case imageOverLimit(max: Int)
        case connectedNovelOverLimit
        case connectedCollectionOverLimit
        case emptyContent
    }
    
    public mutating func updateContent(_ newValue: String) throws {
        guard newValue.count <= Self.maxContentCount else {
            throw ValidationError.contentOverLimit(max: Self.maxContentCount)
        }
        
        content = newValue
    }
    
    public func remainsContentCount() -> Int {
        Self.maxContentCount - content.count
    }
    
    public mutating func togglePrivate() {
        isPrivate.toggle()
    }
    
    public mutating func toggleSpoiler() {
        isSpoiler.toggle()
    }
    
    public mutating func setConnectedNovel(_ newValue: ConnectedNovel) throws {
        guard connectedNovel == nil else {
            throw ValidationError.connectedNovelOverLimit
        }
        
        connectedNovel = newValue
    }
    
    public mutating func removeConnectedNovel() {
        connectedNovel = nil
    }

    /// 작품과 같이 컬렉션도 1개만 연결된다. 바꾸려면 먼저 해제해야 한다.
    public mutating func setConnectedCollection(_ newValue: ConnectedCollection) throws {
        guard connectedCollection == nil else {
            throw ValidationError.connectedCollectionOverLimit
        }

        connectedCollection = newValue
    }

    public mutating func removeConnectedCollection() {
        connectedCollection = nil
    }
    
    public mutating func addImage(_ image: AttachedImageID) throws {
        guard attachedImages.count < Self.maxImageCount else {
            throw ValidationError.imageOverLimit(max: Self.maxImageCount)
        }

        attachedImages.append(image)
    }

    public mutating func removeImage(_ image: AttachedImageID) {
        attachedImages.removeAll { $0 == image }
    }
}
