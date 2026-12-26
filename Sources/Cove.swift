// Copyright (C) 2026 DoubleYellow-key
// SPDX-License-Identifier: GPL-3.0-only

import SwiftUI

extension Browser {
    func installKeys() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching:.keyDown) { [weak self] e in
            guard let self, !self.analyzing, NSApp.modalWindow == nil, NSApp.keyWindow == NSApp.mainWindow,
                  NSApp.mainWindow?.attachedSheet == nil, self.preview == nil,
                  !(NSApp.keyWindow?.firstResponder is NSTextView) else { return e }
            let flags = e.modifierFlags.intersection([.command,.control,.option,.shift])
            switch (e.keyCode,flags) {
            case (49,[]): self.quickLook()
            case (36,[]), (76,[]): self.rename()
            case (8,.command): self.copy()
            case (9,.command): self.paste(move:false)
            case (0,.command): self.active.selection = Set(self.active.listing.items.map(\.id))
            case (13,.command): self.close(self.active)
            case (53,[]): self.active.selection = []
            case (48,[]) where self.right != nil: if let other = self.other { self.focus(other) }
            default: return e
            }
            return nil
        }
    }
}

@main struct CoveApp: App {
    @State private var model = Browser()
    var body: some Scene {
        let language = model.language
        Window("Cove",id:"main") {
            MainView(model:model)
                .environment(\.locale,language.locale)
                .id(language)
        }
        .defaultSize(width:1160,height:740)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(after:.appInfo) {
                Button(tr("View License…")) {
                    if let url = Bundle.main.url(forResource:"LICENSE",withExtension:"txt") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
            CommandGroup(replacing:.newItem) {
                Group {
                    Button(tr("New Tab")) { model.add() }.keyboardShortcut("t")
                    Button(tr("New Folder…")) { model.create() }.keyboardShortcut("n",modifiers:[.command,.shift])
                    Button(tr("Open in Terminal")) { model.terminal(model.active.folder) }.keyboardShortcut("t",modifiers:[.command,.control])
                    Button(tr("Open Selection")) { model.open(model.active) }.keyboardShortcut(.downArrow,modifiers:.command)
                    Button(tr("Quick Look")) { model.quickLook() }
                    Button(tr("Rename…")) { model.rename() }
                    Button(tr("Move to Trash…")) { model.trash() }.keyboardShortcut(.delete,modifiers:.command)
                }.disabled(model.analyzing)
            }
            CommandGroup(after:.pasteboard) {
                Group {
                    Button(tr("Copy Path")) { model.copy(paths:true) }.keyboardShortcut("c",modifiers:[.option,.command])
                    Button(tr("Move Items Here")) { model.paste(move:true) }.keyboardShortcut("v",modifiers:[.option,.command])
                    Button(tr("Search")) { model.searchFocus = UUID() }.keyboardShortcut("f")
                }.disabled(model.analyzing)
            }
            CommandMenu(tr("Browse")) {
                Group {
                    Button(tr("Analyze Current Folder…")) { model.analyzing = true }.keyboardShortcut("d",modifiers:[.command,.shift])
                        .disabled(model.analyzing || model.job != nil)
                    Button(tr("Back")) { model.active.previous() }.keyboardShortcut("[")
                    Button(tr("Forward")) { model.active.next() }.keyboardShortcut("]")
                    Button(tr("Enclosing Folder")) { model.active.visit(model.active.folder.deletingLastPathComponent()) }.keyboardShortcut(.upArrow,modifiers:.command)
                    Button(tr("Go to Folder…")) { model.go() }.keyboardShortcut("g",modifiers:[.command,.shift])
                    Button(tr("Refresh")) { model.active.load() }.keyboardShortcut("r")
                    Divider()
                    Button(tr("As Icons")) { model.active.grid = true; model.save() }.keyboardShortcut("1")
                    Button(tr("As List")) { model.active.grid = false; model.save() }.keyboardShortcut("2")
                    Button(tr("Toggle Split View")) { model.split() }.keyboardShortcut("\\")
                    Button(tr("Toggle Sidebar")) { model.sidebar.toggle() }.keyboardShortcut("s",modifiers:[.command,.control])
                    Button(tr("Toggle Hidden Files")) { model.hidden() }.keyboardShortcut(".",modifiers:[.command,.shift])
                }.disabled(model.analyzing)
            }
        }
    }
}
