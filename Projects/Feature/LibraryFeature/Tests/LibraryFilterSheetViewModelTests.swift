//
//  LibraryFilterSheetViewModelTests.swift
//  LibraryFeature
//
//  Created by Seoyeon Choi on 12/22/26.
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Testing

import BaseDomain
import NovelDomain
@testable import LibraryFeature

@MainActor
@Suite("서재 필터 시트")
struct LibraryFilterSheetViewModelTests {

    @Suite("작품 유형")
    @MainActor
    struct NovelFormatSelection {

        @Test("작품 유형을 바꾸면 이전 유형 칩은 사라지고 새 유형 칩만 남는다")
        func replacingFormatKeepsOnlyNewChip() {
            let sut = makeViewModel(filter: MyLibraryFilter(novelFormat: .webtoon))

            sut.handle(.selectNovelFormat(.webnovel))

            #expect(sut.chips == [.novelFormat(.webnovel)])
        }

        @Test("선택된 작품 유형을 다시 선택하면 칩도 함께 사라진다")
        func reselectingFormatRemovesChip() {
            let sut = makeViewModel(filter: MyLibraryFilter(novelFormat: .webtoon))

            sut.handle(.selectNovelFormat(.webtoon))

            #expect(sut.chips.isEmpty)
        }

        @Test("작품 유형 칩을 지우면 유형 선택도 해제된다")
        func removingChipClearsFormat() {
            let sut = makeViewModel(filter: MyLibraryFilter(novelFormat: .webtoon))

            sut.handle(.removeChip(.novelFormat(.webtoon)))

            #expect(sut.state.filter.novelFormat == nil)
        }
    }
}

@MainActor
private func makeViewModel(filter: MyLibraryFilter) -> LibraryFilterSheetViewModel {
    LibraryFilterSheetViewModel(filter: filter, initialTab: .novelFormat)
}
