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
        Window("Cove",id:"main") {
            MainView(model:model)
        }
        .defaultSize(width:1160,height:740)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing:.newItem) {
                Group {
                    Button("新建标签页") { model.add() }.keyboardShortcut("t")
                    Button("新建文件夹…") { model.create() }.keyboardShortcut("n",modifiers:[.command,.shift])
                    Button("在终端中打开") { model.terminal(model.active.folder) }.keyboardShortcut("t",modifiers:[.command,.control])
                    Button("打开所选项目") { model.open(model.active) }.keyboardShortcut(.downArrow,modifiers:.command)
                    Button("快速查看") { model.quickLook() }
                    Button("重新命名…") { model.rename() }
                    Button("移到废纸篓…") { model.trash() }.keyboardShortcut(.delete,modifiers:.command)
                }.disabled(model.analyzing)
            }
            CommandGroup(after:.pasteboard) {
                Group {
                    Button("复制路径") { model.copy(paths:true) }.keyboardShortcut("c",modifiers:[.option,.command])
                    Button("将项目移到这里") { model.paste(move:true) }.keyboardShortcut("v",modifiers:[.option,.command])
                    Button("搜索") { model.searchFocus = UUID() }.keyboardShortcut("f")
                }.disabled(model.analyzing)
            }
            CommandMenu("浏览") {
                Group {
                    Button("分析当前文件夹…") { model.analyzing = true }.keyboardShortcut("d",modifiers:[.command,.shift])
                        .disabled(model.analyzing || model.job != nil)
                    Button("后退") { model.active.previous() }.keyboardShortcut("[")
                    Button("前进") { model.active.next() }.keyboardShortcut("]")
                    Button("上一级") { model.active.visit(model.active.folder.deletingLastPathComponent()) }.keyboardShortcut(.upArrow,modifiers:.command)
                    Button("前往文件夹…") { model.go() }.keyboardShortcut("g",modifiers:[.command,.shift])
                    Button("刷新") { model.active.load() }.keyboardShortcut("r")
                    Divider()
                    Button("图标视图") { model.active.grid = true; model.save() }.keyboardShortcut("1")
                    Button("列表视图") { model.active.grid = false; model.save() }.keyboardShortcut("2")
                    Button("切换双栏") { model.split() }.keyboardShortcut("\\")
                    Button("切换侧边栏") { model.sidebar.toggle() }.keyboardShortcut("s",modifiers:[.command,.control])
                    Button("切换隐藏文件") { model.hidden() }.keyboardShortcut(".",modifiers:[.command,.shift])
                }.disabled(model.analyzing)
            }
        }
    }
}
