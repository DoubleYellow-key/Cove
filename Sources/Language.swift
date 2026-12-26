// Copyright (C) 2026 DoubleYellow-key
// SPDX-License-Identifier: GPL-3.0-only

import Foundation
import os

enum AppLanguage: String, CaseIterable {
    case system, english = "en", chinese = "zh-Hans"

    static let preferenceKey = "CoveLanguage"
    static var saved: AppLanguage {
        AppLanguage(rawValue: UserDefaults.standard.string(forKey: preferenceKey) ?? "") ?? .system
    }
    func resolved(preferences: [String] = Locale.preferredLanguages) -> AppLanguage {
        guard self == .system else { return self }
        for language in preferences {
            switch language.prefix(2).lowercased() {
            case "zh": return .chinese
            case "en": return .english
            default: continue
            }
        }
        return .english
    }
    var locale: Locale { Locale(identifier: resolved().rawValue) }
}

// SwiftUI, AppKit and background file operations use the same language snapshot.
enum Strings {
    private static let current = OSAllocatedUnfairLock(initialState: AppLanguage.saved.resolved())
    private static let resources: [AppLanguage: Bundle] = {
        var result = [AppLanguage: Bundle]()
        for language in [AppLanguage.english, .chinese] {
            if let path = Bundle.main.path(forResource: language.rawValue, ofType: "lproj") {
                result[language] = Bundle(path: path)
            }
        }
        return result
    }()

    static func use(_ language: AppLanguage) {
        let choice = language.resolved()
        current.withLock { $0 = choice }
    }

    static func value(_ key: String) -> String {
        let language = current.withLock { $0 }
        return resources[language]?.localizedString(forKey: key, value: key, table: nil) ?? key
    }
}

func tr(_ key: String, _ arguments: CustomStringConvertible...) -> String {
    let text = Strings.value(key)
    guard !arguments.isEmpty else { return text }
    return String(format: text, arguments: arguments.map { $0.description as NSString })
}

func itemCount(_ count: Int) -> String {
    count == 1 ? tr("1 item") : tr("%@ items", count)
}
