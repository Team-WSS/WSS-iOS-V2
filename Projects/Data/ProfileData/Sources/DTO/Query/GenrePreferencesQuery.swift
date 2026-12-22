//
//  GenrePreferencesQuery.swift
//  ProfileData
//
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import Foundation
import Networking

struct GenrePreferencesQuery: QueryItemConvertible {
    let contentType: String

    static let allContentTypes = GenrePreferencesQuery(contentType: "ALL")
}
