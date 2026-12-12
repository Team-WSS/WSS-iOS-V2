//
//  FeedCollectionResponse.swift
//  FeedData
//
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

/// 피드 카드(소소피드·내 피드·작품 피드 탭)에 실린 연결 컬렉션(#317).
///
/// `isAvailable == false`면 삭제·비공개·차단으로 사용할 수 없는 컬렉션이고 나머지 값은 모두 `null`이다.
struct FeedCollectionResponse: Decodable {
    let isAvailable: Bool
    let collectionId: Int?
    let collectionName: String?
    let novelCount: Int?
}

/// 피드 상세에 실린 연결 컬렉션 — 카드 필드에 설명·표지(최대 5개)를 더한다(#317).
struct FeedDetailCollectionResponse: Decodable {
    let isAvailable: Bool
    let collectionId: Int?
    let collectionName: String?
    let novelCount: Int?
    let collectionDescription: String?
    let novelImages: [String]?
}
