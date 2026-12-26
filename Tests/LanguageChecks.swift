// Copyright (C) 2026 DoubleYellow-key
// SPDX-License-Identifier: GPL-3.0-only

import Foundation

@main struct LanguageChecks {
    static func main() throws {
        func table(_ code: String, _ table: String) throws -> [String:String] {
            let dir = Bundle.main.bundleURL.appendingPathComponent("\(code).lproj")
            let data = try Data(contentsOf:dir.appendingPathComponent(table + ".strings"))
            return try PropertyListSerialization.propertyList(from:data,options:[],format:nil) as! [String:String]
        }
        for name in ["Localizable","InfoPlist"] {
            let english = try table("en",name)
            let chinese = try table("zh-Hans",name)
            precondition(!english.isEmpty && english.keys == chinese.keys)
            for (key, value) in english {
                let translation = chinese[key]!
                precondition(!value.isEmpty && !translation.isEmpty)
                precondition(value.components(separatedBy:"%@").count == translation.components(separatedBy:"%@").count)
            }
            print("PASS",name,english.count,"matching keys and format placeholders")
        }

        precondition(AppLanguage.system.resolved(preferences:["zh-Hans-CN","en-US"]) == .chinese)
        precondition(AppLanguage.system.resolved(preferences:["en-GB","zh-CN"]) == .english)
        precondition(AppLanguage.system.resolved(preferences:["fr"]) == .english)
        let prefs = UserDefaults.standard
        let original = prefs.string(forKey:AppLanguage.preferenceKey)
        defer { prefs.set(original,forKey:AppLanguage.preferenceKey) }
        let browser = Browser()
        let tab = browser.active
        let entry = home.appendingPathComponent("100%_项目.swift").path
        tab.selection = [entry]
        tab.query.text = "项目"
        let folders = browser.tabs.map(\.folder)
        for language in [AppLanguage.chinese, .english, .chinese] {
            browser.language = language
            let zh = language == .chinese
            precondition(AppLanguage.saved == language)
            precondition(browser.active === tab && browser.tabs.map(\.folder) == folders)
            precondition(tab.query.text == "项目" && tab.selection == [entry])
            precondition(tr("View License…") == (zh ? "查看许可证…" : "View License…"))
            precondition(tr("New Tab") == (zh ? "新建标签页" : "New Tab"))
            precondition(tr(Sort.date.rawValue) == (zh ? "修改时间" : "Date Modified"))
            precondition(tr(SpaceTab.duplicates.rawValue) == (zh ? "重复文件" : "Duplicates"))
            precondition(title(home.appendingPathComponent("Downloads")) == (zh ? "下载" : "Downloads"))
            precondition(itemCount(1) == (zh ? "1 个项目" : "1 item"))
            precondition(itemCount(2) == (zh ? "2 个项目" : "2 items"))
            precondition(tr("Move “%@” to Trash?", "100%_项目.swift") ==
                         (zh ? "将“100%_项目.swift”移到废纸篓？" : "Move “100%_项目.swift” to Trash?"))
            precondition(Entry(home).kind == (zh ? "文件夹" : "Folder"))
        }
        print("PASS language switching, persistence, file labels, view state and formatting")
    }
}
