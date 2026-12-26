import SwiftUI
import QuickLook

let accent = Color(nsColor:amber)
let surface = Color(nsColor:NSColor(name:nil) { traits in
    traits.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua ? NSColor(srgbRed:0.115,green:0.119,blue:0.132,alpha:1) : NSColor.white
})
let rail = Color(nsColor:NSColor(name:nil) { traits in
    traits.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua ? NSColor(srgbRed:0.087,green:0.09,blue:0.102,alpha:1) : NSColor(srgbRed:0.964,green:0.96,blue:0.945,alpha:1)
})
let line = Color.primary.opacity(0.09)
struct Tool: View {
    let icon: String
    let tip: String
    var on = false
    var action: () -> Void
    @Environment(\.isEnabled) var enabled
    @State var hover = false
    init(_ icon:String,_ tip:String,on:Bool = false,_ action:@escaping () -> Void) {
        self.icon = icon; self.tip = tip; self.on = on; self.action = action
    }
    var body: some View {
        Button(action:action) {
            Image(systemName:icon).font(.system(size:14,weight:.medium))
                .frame(width:29,height:28)
                .foregroundStyle(on ? accent : Color.primary.opacity(enabled ? 0.78 : 0.24))
                .background(on ? accent.opacity(0.11) : hover && enabled ? Color.primary.opacity(0.06) : .clear,in:RoundedRectangle(cornerRadius:7))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).help(tip).accessibilityLabel(tip).onHover { hover = $0 }
    }
}

struct SideRow: View {
    let name:String
    let icon:String
    let selected:Bool
    var tab = false
    var close:(() -> Void)? = nil
    let action:() -> Void
    @State private var hover = false
    var body: some View {
        HStack(spacing:0) {
            Button(action:action) {
                HStack(spacing:10) {
                    Image(systemName:icon).font(.system(size:14,weight:.medium)).frame(width:18)
                        .foregroundStyle(selected || !tab ? accent : Color.secondary)
                    Text(name).font(.system(size:13,weight:selected ? .semibold : .regular))
                        .lineLimit(1).truncationMode(.middle)
                    Spacer(minLength:0)
                }.padding(.leading,11).frame(height:33).contentShape(Rectangle())
            }.buttonStyle(.plain)
            if let close, hover {
                Button(action:close) { Image(systemName:"xmark").font(.system(size:10,weight:.semibold)).frame(width:28,height:28) }.buttonStyle(.plain)
            }
        }.padding(.trailing,4)
        .foregroundStyle(selected ? accent : Color.primary.opacity(0.88))
        .background(selected ? accent.opacity(0.125) : hover ? Color.primary.opacity(0.05) : .clear,in:RoundedRectangle(cornerRadius:8))
        .onHover { hover = $0 }
    }
}
struct Sidebar: View {
    let model: Browser
    func section(_ label:String,_ action:(() -> Void)? = nil) -> some View {
        HStack {
            Text(label).font(.system(size:11,weight:.semibold)).foregroundStyle(.secondary)
            Spacer()
            if let action {
                Button(action:action) { Image(systemName:"plus").font(.system(size:12,weight:.medium)).frame(width:20,height:20) }
                    .buttonStyle(.plain).foregroundStyle(.secondary).help(label == "标签页" ? "新建标签页 ⌘T" : "收藏当前文件夹")
            }
        }.padding(.horizontal,10).frame(height:23).padding(.top,15).padding(.bottom,2)
    }
    func pathRow(_ url:URL,_ name:String,_ icon:String, pin:Bool = false) -> some View {
        SideRow(name:name,icon:icon,selected:model.active.folder.path == url.path,close:pin ? {model.pin(url)} : nil) { model.active.visit(url) }
        .help(url.path)
        .contextMenu {
            Button("在新标签页打开") { model.add(url) }
            Button(model.favorites.contains(where:{$0.path == url.path}) ? "取消收藏" : "收藏") { model.pin(url) }
        }
    }
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:7) {
                if let image = NSImage(named:"Mark") {
                    Image(nsImage:image).resizable().frame(width:38,height:38)
                }
                Text("Cove").font(.system(size:23,weight:.bold,design:.monospaced)).tracking(-0.7)
                Spacer()
                Tool("sidebar.left","隐藏侧边栏 ⌃⌘S") { model.sidebar = false }
            }.padding(.horizontal,16).padding(.top,39)
            ScrollView {
                VStack(spacing:2) {
                    section("标签页") { model.add() }
                    ForEach(model.tabs) { p in
                        SideRow(name:title(p.folder),icon:p === model.active ? "folder.fill" : p === model.other ? "rectangle.split.2x1" : "folder",
                                selected:p === model.active,tab:true,close:model.tabs.count > 1 ? { model.close(p) } : nil) { model.focus(p) }
                            .help(p.folder.path)
                    }
                    section("常用位置")
                    ForEach(locations.indices,id:\.self) { i in
                        pathRow(locations[i].2,locations[i].0,locations[i].1)
                    }
                    section("收藏") {
                        if !model.favorites.contains(where:{$0.path == model.active.folder.path}) { model.pin(model.active.folder) }
                    }
                    if model.favorites.isEmpty {
                        Text("点 + 收藏当前文件夹").font(.system(size:12)).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading).padding(.leading,11)
                    }
                    ForEach(model.favorites,id:\.path) { pathRow($0,title($0),"star",pin:true) }
                    section("设备")
                    ForEach(model.drives,id:\.path) { url in
                        pathRow(url,title(url),url.path == "/" ? "internaldrive" : "externaldrive")
                    }
                }.padding(.horizontal,11).padding(.bottom,14)
            }
            SideRow(name:"空间分析",icon:"chart.pie.fill",selected:model.analyzing) { model.analyzing = true }
                .padding(.horizontal,11).padding(.vertical,5).help("分析当前文件夹 ⇧⌘D").disabled(model.job != nil)
            if let total = model.active.total, let free = model.active.free, total > 0 {
                VStack(alignment:.leading,spacing:9) {
                    HStack {
                        Image(systemName:"internaldrive").foregroundStyle(accent)
                        Text("磁盘空间").fontWeight(.medium)
                        Spacer()
                        Text("\(Int(100 * Double(total-free)/Double(total)))%").foregroundStyle(.secondary)
                    }.font(.system(size:12))
                    GeometryReader { geo in
                        Capsule().fill(.primary.opacity(0.09)).overlay(alignment:.leading) {
                            Capsule().fill(accent).frame(width:geo.size.width * max(0,min(1,Double(total-free)/Double(total))))
                        }
                    }.frame(height:5)
                    Text("\(storage(free)) 可用，共 \(storage(total))").foregroundStyle(.secondary).font(.system(size:11)).lineLimit(1)
                }.padding(.horizontal,21).padding(.vertical,18).overlay(alignment:.top) { line.frame(height:1) }
            }
        }.frame(width:211).background(rail)
    }
}
struct TopBar: View {
    let model: Browser
    @FocusState private var search:Bool
    var p:Pane { model.active }
    var crumbs:[URL] {
        var url = p.folder
        var urls = [url]
        while url.path != "/" && url.path != home.path && urls.count < 4 {
            url = url.deletingLastPathComponent()
            urls.insert(url,at:0)
        }
        return urls
    }
    var body: some View {
        HStack(spacing:4) {
            if !model.sidebar { Tool("sidebar.left","显示侧边栏") { model.sidebar = true }.padding(.leading,76) }
            Tool("chevron.left","后退 ⌘[") { p.previous() }.disabled(p.back.isEmpty)
            Tool("chevron.right","前进 ⌘]") { p.next() }.disabled(p.forward.isEmpty)
            Tool("arrow.up","上一级 ⌘↑") { p.visit(p.folder.deletingLastPathComponent()) }.disabled(p.folder.path == "/")
            line.frame(width:1,height:16).padding(.horizontal,6)
            HStack(spacing:7) {
                ForEach(crumbs,id:\.path) { url in
                    if url.path != crumbs.first?.path {
                        Image(systemName:"chevron.right").font(.system(size:9,weight:.semibold)).foregroundStyle(.tertiary)
                    }
                    Button { p.visit(url) } label: {
                        HStack(spacing:5) {
                            if url.path == crumbs.first?.path {
                                Image(systemName:url.path == home.path ? "house" : url.path == "/" ? "internaldrive" : "folder")
                            }
                            Text(title(url)).fontDesign(.monospaced).lineLimit(1).truncationMode(.middle)
                        }
                    }.buttonStyle(.plain).foregroundStyle(url.path == p.folder.path ? Color.primary : Color.secondary).help(url.path)
                }
            }.font(.system(size:12.5,weight:.medium))
            Spacer(minLength:4)
            HStack(spacing:6) {
                Image(systemName:"magnifyingglass").foregroundStyle(.secondary)
                TextField("搜索文件",text:Binding(get:{p.query.text},set:{ p.query.text = $0; p.load(debounce:true) }))
                    .textFieldStyle(.plain).focused($search)
                    .onExitCommand { p.query.text = ""; p.load(); search = false }
                if !p.query.text.isEmpty {
                    Button { p.query.text = ""; p.load(); search = false } label: { Image(systemName:"xmark.circle.fill").foregroundStyle(.secondary) }.buttonStyle(.plain)
                } else {
                    Text("⌘F").foregroundStyle(.secondary).font(.system(size:11))
                }
            }.padding(.horizontal,10).frame(width:185,height:31)
                .background(.primary.opacity(0.045),in:RoundedRectangle(cornerRadius:9))
                .overlay { RoundedRectangle(cornerRadius:9).stroke(search ? accent : line,lineWidth:1) }
                .padding(.trailing,8)
            Tool("terminal","在终端中打开 ⌃⌘T") { model.terminal(p.folder) }
            Tool("rectangle.split.2x1","切换双栏 ⌘\\",on:model.right != nil) { model.split() }
            Menu {
                Button("空间分析…") { model.analyzing = true }.disabled(model.job != nil)
                Button("新建标签页") { model.add() }
                Button(model.light ? "切换深色外观" : "切换浅色外观") { model.light.toggle() }
                Button("前往文件夹…") { model.go() }
                Button("在访达中显示") { model.reveal() }
                Divider()
                Button(p.query.hidden ? "隐藏不可见文件" : "显示隐藏文件") { model.hidden() }
                Button("刷新") { p.load() }
            } label: { Image(systemName:"ellipsis.circle").font(.system(size:16)).frame(width:29,height:28) }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("更多操作")
        }.padding(.horizontal,18).frame(height:62).background(WindowDrag()).overlay(alignment:.bottom) { line.frame(height:1) }
        .onChange(of:model.searchFocus) { search = true }
    }
}
struct WindowDrag: NSViewRepresentable {
    class Drag:NSView {
        override var mouseDownCanMoveWindow:Bool { true }
        override func mouseDown(with event:NSEvent) {
            if event.clickCount == 2 { window?.zoom(nil) } else { window?.performDrag(with:event) }
        }
    }
    func makeNSView(context:Context) -> NSView { Drag() }
    func updateNSView(_ nsView:NSView,context:Context) {}
}
struct PaneView: View {
    let model: Browser
    let p: Pane
    var active:Bool { model.active === p }
    func activate() { if !active { model.focus(p) } }
    func sort(_ order:Sort) {
        activate()
        p.query.reverse = p.query.order == order ? !p.query.reverse : false
        p.query.order = order; p.load()
    }
    func header(_ order:Sort) -> some View {
        Button { sort(order) } label: {
            HStack(spacing:5) {
                Text(order.rawValue)
                if order == p.query.order {
                    Image(systemName:(p.query.reverse != (order == .size || order == .date)) ? "chevron.down" : "chevron.up").font(.system(size:9,weight:.bold))
                }
            }
        }.buttonStyle(.plain).foregroundStyle(order == p.query.order ? accent : .secondary)
    }
    var heading:some View {
        HStack(spacing:5) {
            if model.right != nil { Circle().fill(active ? accent : Color.secondary.opacity(0.25)).frame(width:7,height:7).padding(.trailing,3) }
            Text(title(p.folder)).font(.system(size:model.right == nil ? 25 : 20,weight:.semibold,design:.monospaced)).lineLimit(1).truncationMode(.middle).help(p.folder.path)
            let pinned = model.favorites.contains { $0.path == p.folder.path }
            Tool(pinned ? "star.fill" : "star",pinned ? "取消收藏" : "收藏文件夹") { model.pin(p.folder) }
            Spacer(minLength:0)
            Tool("folder.badge.plus","新建文件夹 ⇧⌘N") { activate(); model.create() }
            Menu {
                ForEach(Sort.allCases,id:\.self) { mode in
                    Button { sort(mode) } label: {
                        if mode == p.query.order { Label(mode.rawValue,systemImage:"checkmark") }
                        else { Text(mode.rawValue) }
                    }
                }
                Divider()
                Button("反向排序") { sort(p.query.order) }
            } label: { Image(systemName:"arrow.up.arrow.down").font(.system(size:14,weight:.medium)).frame(width:27,height:28) }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("排序")
            HStack(spacing:2) {
                Tool("list.bullet","列表 ⌘2",on:!p.grid) { activate(); p.grid = false; model.save() }
                Tool("square.grid.2x2","图标 ⌘1",on:p.grid) { activate(); p.grid = true; model.save() }
            }.padding(2).background(.primary.opacity(0.045),in:RoundedRectangle(cornerRadius:9)).padding(.leading,5)
        }.padding(.horizontal,21).frame(height:68).contentShape(Rectangle()).onTapGesture { activate() }
    }
    var body: some View {
        VStack(spacing:0) {
            heading
            if !p.query.text.isEmpty {
                HStack {
                    Text("搜索范围").foregroundStyle(.secondary)
                    Picker("",selection:Binding(get:{p.query.deep},set:{p.query.deep = $0; p.load()})) {
                        Text("当前文件夹").tag(false)
                        Text("含子文件夹").tag(true)
                    }.labelsHidden().pickerStyle(.segmented).fixedSize()
                    if p.loading { ProgressView().controlSize(.small) }
                    Spacer()
                }.font(.system(size:12)).padding(.horizontal,20).padding(.bottom,11)
            }
            GeometryReader { geo in
                let w = max(1,geo.size.width-24)
                VStack(spacing:3) {
                    if !p.grid {
                        HStack(spacing:0) {
                            header(.name).padding(.leading,14)
                            Spacer()
                            if w > 590 { header(.kind).frame(width:kindWidth,alignment:.leading) }
                            if w > 450 { header(.date).frame(width:dateWidth,alignment:.leading) }
                            header(.size).padding(.trailing,10).frame(width:sizeWidth,alignment:.trailing)
                        }.font(.system(size:11.5,weight:.medium))
                            .frame(width:w,height:29).background(.primary.opacity(0.038),in:RoundedRectangle(cornerRadius:7))
                    }
                    ZStack {
                        FileList(pane:p,browser:model,listing:p.listing,grid:p.grid,selection:p.selection,scroll:p.scroll,width:w,deep:p.query.deep && !p.query.text.isEmpty)
                            .frame(maxWidth:.infinity,maxHeight:.infinity)
                        if p.listing.items.isEmpty {
                            if p.loading { ProgressView().controlSize(.small) }
                            else if let error = p.error {
                                VStack(spacing:12) {
                                    Image(systemName:"folder.badge.questionmark").font(.system(size:38)).foregroundStyle(accent)
                                    Text("无法打开文件夹").font(.headline)
                                    Text(error).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                                    Button("重新加载") { p.load() }
                                }.padding(30)
                            } else {
                                VStack(spacing:12) {
                                    Image(systemName:p.query.text.isEmpty ? "folder" : "magnifyingglass").font(.system(size:40,weight:.light)).foregroundStyle(accent)
                                    Text(p.query.text.isEmpty ? "空文件夹" : "没有匹配的文件").foregroundStyle(.secondary)
                                }.allowsHitTesting(false)
                            }
                        }
                    }
                }.frame(width:w).padding(.horizontal,12)
            }
            HStack(spacing:9) {
                if p.loading { ProgressView().controlSize(.mini) }
                Text(p.selection.isEmpty ? "\(p.listing.items.count) 个项目" : "选中 \(p.selection.count) / \(p.listing.items.count) 项")
                if p.listing.limited { Text("仅显示前 10,000 项") }
                if p.listing.skipped > 0 { Text("已跳过 \(p.listing.skipped) 处") }
                if let job = model.job, active { ProgressView().controlSize(.mini); Text(job) }
                Spacer()
                if !p.selection.isEmpty {
                    Tool("eye","快速查看（空格）") { activate(); model.quickLook() }
                    if let dest = (p === model.left ? model.right : model.left) {
                        Tool(p === model.left ? "arrow.right.to.line" : "arrow.left.to.line","复制到另一栏") { model.transfer(p.selected,into:dest,move:false) }
                    }
                }
                Tool(p.query.hidden ? "eye.fill" : "eye.slash","切换隐藏文件 ⇧⌘.",on:p.query.hidden) { activate(); model.hidden() }
                Tool("arrow.clockwise","刷新 ⌘R") { p.load() }
            }.font(.system(size:11.5)).foregroundStyle(.secondary).lineLimit(1).padding(.horizontal,17).frame(height:38)
                .overlay(alignment:.top) { line.frame(height:1) }
        }.frame(minWidth:330,maxWidth:.infinity)
        .overlay(alignment:.top) { if model.right != nil && active { accent.frame(height:2) } }
    }
}

struct MainView: View {
    @Bindable var model:Browser
    var body:some View {
        HStack(spacing:0) {
            if model.sidebar {
                Sidebar(model:model)
                line.frame(width:1)
            }
            VStack(spacing:0) {
                TopBar(model:model)
                HStack(spacing:0) {
                    PaneView(model:model,p:model.left).id(model.left.id)
                    if let right = model.right {
                        line.frame(width:1)
                        PaneView(model:model,p:right).id(right.id)
                    }
                }
            }.frame(maxWidth:.infinity)
        }.frame(minWidth:940,minHeight:575).background(surface).ignoresSafeArea().tint(accent)
        .preferredColorScheme(model.light ? .light : .dark)
        .sheet(isPresented:$model.analyzing,onDismiss:{ model.left.load(); model.right?.load() }) {
            SpaceView(folder:model.active.folder)
        }
        .quickLookPreview($model.preview)
        .alert("Cove",isPresented:Binding(get:{model.message != nil},set:{if !$0 {model.message = nil}})) {
            Button("好",role:.cancel) { model.message = nil }
        } message: { Text(model.message ?? "") }
        .onAppear { model.left.load(); model.right?.load(); model.installKeys() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for:NSWorkspace.didMountNotification)) { _ in model.volumes() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for:NSWorkspace.didUnmountNotification)) { _ in model.volumes() }
    }
}
