import SwiftUI

private let palette:[Color] = [
    Color(red:1,green:0.79,blue:0.25),Color(red:1,green:0.62,blue:0.31),
    Color(red:0.54,green:0.78,blue:0.78),Color(red:0.52,green:0.69,blue:0.92),
    Color(red:0.76,green:0.71,blue:0.93),Color(red:0.94,green:0.61,blue:0.58),
    Color(red:0.62,green:0.81,blue:0.58),Color(red:0.86,green:0.80,blue:0.62),
    Color(red:0.67,green:0.72,blue:0.78)
]
private struct Block:Identifiable {
    var id:Int
    var item:DiskItem?
    var size:UInt64
    var rect = CGRect.zero
    var tint:Color { palette[min(id,8)] }
}
private func mapBlocks(_ report:Report, _ size:CGSize) -> [Block] {
    var blocks = report.entries.prefix(8).filter { $0.size>0 }.enumerated().map { Block(id:$0.offset,item:$0.element,size:$0.element.size) }
    let other = report.info.bytes - blocks.reduce(UInt64(0)) { $0+$1.size }
    if other>0 { blocks.append(Block(id:8,size:other)) }
    func place(_ range:Range<Int>, _ frame:CGRect) {
        guard range.count>1 else { if let i=range.first { blocks[i].rect=frame }; return }
        let total = range.reduce(0.0) { $0+Double(blocks[$1].size) }
        var split = range.lowerBound+1
        var sum = Double(blocks[range.lowerBound].size)
        while split < range.upperBound-1 {
            let next = sum + Double(blocks[split].size)
            if abs(total/2-sum) <= abs(total/2-next) { break }
            sum = next; split += 1
        }
        let wide = frame.width > frame.height
        let (first,second) = frame.divided(atDistance:(wide ? frame.width : frame.height)*sum/total, from:wide ? .minXEdge : .minYEdge)
        place(range.lowerBound..<split,first)
        place(split..<range.upperBound,second)
    }
    place(blocks.indices,CGRect(origin:.zero,size:size))
    return blocks
}

@MainActor
private struct SpaceMap:View {
    let model:SpaceModel
    let report:Report
    @State var hover:String?
    func open(_ item:DiskItem) {
        if item.kind == 2 { model.navigate(to:item.url) }
        else { model.reveal(item) }
    }
    func tile(_ block:Block) -> some View {
        let name = block.item?.name ?? "其他项目"
        let rect = block.rect
        return Button {
            if let item = block.item { open(item) }
        } label: {
            ZStack(alignment:.bottomLeading) {
                RoundedRectangle(cornerRadius:8).fill(block.tint)
                if rect.width > 65 && rect.height > 37 {
                    VStack(alignment:.leading,spacing:6) {
                        if rect.height>116 {
                            Image(systemName:block.item?.directory == true ? "folder.fill" : "doc.fill").font(.system(size:21))
                            Spacer()
                        }
                        Text(name).font(.system(size:rect.width>165 ? 15 : 12,weight:.semibold)).lineLimit(1).truncationMode(.middle)
                        if rect.height>62 {
                            Text(spaceSize(block.size)).font(.system(size:12,weight:.medium,design:.monospaced)).lineLimit(1).minimumScaleFactor(0.7)
                        }
                    }.foregroundStyle(.black.opacity(0.84)).padding(rect.width>120 ? 12 : 6)
                }
            }
        }.buttonStyle(.plain).frame(width:max(0,rect.width-4),height:max(0,rect.height-4))
            .opacity(hover == nil || hover == block.item?.id ? 1 : 0.62)
            .help(name+"  ·  "+spaceSize(block.size))
            .onHover { hover = $0 ? block.item?.id : nil }
            .position(x:rect.midX,y:rect.midY)
    }
    var body:some View {
        HStack(spacing:20) {
            GeometryReader { geo in
                if report.info.bytes>0 {
                    ForEach(mapBlocks(report,geo.size)) { b in
                        if b.rect.width>4 && b.rect.height>4 { tile(b) }
                    }
                } else { Text("暂无可显示的占用").foregroundStyle(.secondary).frame(maxWidth:.infinity,maxHeight:.infinity) }
            }
            ScrollView {
                LazyVStack(spacing:2) {
                    ForEach(0..<report.entries.count,id:\.self) { i in
                        let item = report.entries[i]
                        Button { open(item) } label: {
                            HStack(spacing:9) {
                                RoundedRectangle(cornerRadius:3).fill(palette[min(i,8)]).frame(width:9,height:9)
                                Text(item.name).lineLimit(1).truncationMode(.middle)
                                Spacer()
                                Text(item.bytes).font(.system(size:12,design:.monospaced))
                                Text(String(format:"%.1f%%",Double(item.size)*100/Double(max(1,report.info.bytes))))
                                    .font(.system(size:11,design:.monospaced)).foregroundStyle(.secondary).frame(width:54,alignment:.trailing)
                                Image(systemName:item.kind == 2 ? "chevron.right" : "arrow.up.right").font(.system(size:10)).foregroundStyle(.secondary)
                            }.padding(.horizontal,9).frame(height:32)
                                .background(hover == item.id ? Color.primary.opacity(0.08) : .clear,in:RoundedRectangle(cornerRadius:7))
                                .contentShape(Rectangle())
                        }.buttonStyle(.plain).onHover { hover = $0 ? item.id : nil }.help(item.id)
                    }
                }
            }.frame(width:390)
        }
    }
}
@MainActor
private struct SpaceRow:View {
    let model:SpaceModel
    let item:DiskItem
    let knownDuplicate:Bool
    var kept:Bool { item.kind==4 && model.keep[item.group]?.id == item.id }
    var picked:Bool { model.selected[item.id] != nil }
    var body:some View {
        HStack(spacing:12) {
            if kept || item.kind==6 || knownDuplicate {
                Image(systemName:"lock").frame(width:18).foregroundStyle(.secondary)
            } else {
                Toggle("",isOn:Binding(get:{picked},set:{_ in model.choose(item)})).labelsHidden().toggleStyle(.checkbox)
                    .frame(width:18).accessibilityLabel("选择 "+item.name)
            }
            Image(systemName:item.directory ? "folder.fill" : "doc").foregroundStyle(item.directory ? accent : Color.secondary)
                .frame(width:20)
            VStack(alignment:.leading,spacing:3) {
                Text(item.name).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                Text(item.url.deletingLastPathComponent().path).font(.system(size:11,design:.monospaced))
                    .foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            Spacer()
            if knownDuplicate { Text("在重复文件中处理").font(.caption).foregroundStyle(.secondary) }
            if item.kind==6 { Text("仅查看").foregroundStyle(.secondary).font(.caption) }
            if item.kind==4 {
                if kept { Label("保留",systemImage:"checkmark.shield").foregroundStyle(accent).font(.caption) }
                else { Button("保留这份") { model.retain(item) }.controlSize(.small) }
            }
            Text(item.bytes).font(.system(size:12,weight:.medium,design:.monospaced)).frame(width:96,alignment:.trailing)
            Tool("magnifyingglass","在访达中显示") { model.reveal(item) }
        }.padding(.horizontal,9).frame(height:53)
        .background(picked ? accent.opacity(0.11) : Color.clear,in:RoundedRectangle(cornerRadius:7))
        .help(item.id)
    }
}

@MainActor
struct SpaceView:View {
    @Environment(\.dismiss) var dismiss
    @State var model:SpaceModel
    init(folder:URL) { _model = State(initialValue:SpaceModel(folder:folder)) }

    var toolbar:some View {
        HStack(spacing:10) {
            Image(systemName:"chart.pie.fill").font(.system(size:20)).foregroundStyle(accent)
            Text("空间分析").font(.system(size:18,weight:.semibold))
            line.frame(width:1,height:18).padding(.horizontal,4)
            if !model.history.isEmpty {
                Tool("chevron.left","上一级分析结果") {
                    if let url=model.history.popLast() { model.navigate(to:url,record:false) }
                }
            }
            Text(model.folder.path).lineLimit(1).truncationMode(.middle).font(.system(size:12,design:.monospaced)).foregroundStyle(.secondary).help(model.folder.path)
            Spacer()
            Button("选择目录…") { model.pick() }
            Tool("arrow.clockwise","重新扫描") { model.begin(duplicates:model.tab == .duplicates && model.report?.minimum != 0) }.disabled(model.working)
            Button("完成") { dismiss() }.keyboardShortcut(.cancelAction)
        }.padding(.horizontal,22).frame(height:61)
    }
    func metric(_ title:String,_ value:String) -> some View {
        VStack(alignment:.leading,spacing:5) {
            Text(title).foregroundStyle(.secondary).font(.system(size:12))
            Text(value).font(.system(size:21,weight:.semibold,design:.monospaced)).lineLimit(1).minimumScaleFactor(0.65)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    func headings(_ report:Report) -> some View {
        VStack(spacing:18) {
            HStack(spacing:14) {
                if let volume = report.volume {
                    metric("整盘已用",spaceSize(volume.used))
                        .help("容量 "+spaceSize(volume.capacity)+"，可用 "+spaceSize(volume.available))
                }
                metric("扫描文件占用估算",spaceSize(report.info.bytes))
                metric("文件数量",report.info.count.formatted())
                metric("重复副本占用估算",report.minimum==0 ? "未比对" : spaceSize(report.extra(keeping:model.keep)))
                metric("开发缓存与依赖",spaceSize(report.cacheBytes))
            }
            HStack(spacing:5) {
                ForEach(SpaceTab.allCases,id:\.self) { tab in
                    Button {
                        model.tab = tab; model.selected.removeAll()
                    } label: {
                        Label(tab.rawValue,systemImage:tab.icon).font(.system(size:13,weight:.medium))
                            .padding(.horizontal,12).frame(height:32)
                            .foregroundStyle(model.tab==tab ? accent : Color.secondary)
                            .background(model.tab==tab ? accent.opacity(0.12) : .clear,in:RoundedRectangle(cornerRadius:8))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
                Spacer()
                if model.tab == .large {
                    Picker("至少",selection:Binding(get:{model.threshold},set:{model.threshold=$0;model.selected.removeAll()})) {
                        ForEach([1,10,100,500,1000].map { UInt64($0)*1_000_000 },id:\.self) { Text(spaceSize($0)).tag($0) }
                    }.fixedSize()
                } else if model.tab == .duplicates {
                    Picker("至少",selection:Binding(get:{model.minimum},set:{model.minimum=$0;model.selected.removeAll()})) {
                        Text("1 B").tag(UInt64(1))
                        ForEach([1,10,100].map { UInt64($0)*1_000_000 },id:\.self) { Text(spaceSize($0)).tag($0) }
                    }.fixedSize()
                    if report.minimum == model.minimum { Button("重新比对") { model.begin(duplicates:true) } }
                } else if model.tab == .overview {
                    if let volume = report.volume {
                        Text("整盘容量 "+spaceSize(volume.capacity)+"  ·  可用 "+spaceSize(volume.available))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
    func placeholder(_ symbol:String,_ label:String,_ detail:String) -> some View {
        VStack(spacing:10) {
            Image(systemName:symbol).font(.system(size:32,weight:.light)).foregroundStyle(accent)
            Text(label).font(.headline)
            Text(detail).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
    }
    @ViewBuilder func content(_ report:Report) -> some View {
        switch model.tab {
        case .overview:
            if report.entries.isEmpty { placeholder("folder","没有可显示的项目","文件夹为空，或其中的项目无法读取。") }
            else { SpaceMap(model:model,report:report).id(model.folder) }
        case .large:
            rows(Array(report.large.prefix { $0.size>=model.threshold }),report)
        case .cache: rows(report.cache,report)
        case .duplicates:
            if report.minimum != model.minimum {
                VStack(spacing:18) {
                    placeholder("square.on.square","查找内容完全相同的文件","会读取所选范围内的文件内容。较大的目录可能需要一些时间，云端文件可能被下载。")
                    Button("查找重复文件") { model.begin(duplicates:true) }.buttonStyle(.borderedProminent).controlSize(.large)
                }
            } else { rows(report.duplicates,report) }
        }
    }
    @ViewBuilder func rows(_ items:[DiskItem],_ report:Report) -> some View {
        if items.isEmpty {
            placeholder("checkmark.circle","未找到符合条件的项目",model.tab == .cache ? "已检查此目录下常见的构建缓存与依赖目录。" : "可以调整最小文件大小或选择其他目录。")
        } else {
            ScrollView {
                LazyVStack(spacing:2) {
                    ForEach(items.indices,id:\.self) { i in
                        let item=items[i]
                        if item.kind == 4 && (i==0 || items[i-1].group != item.group) {
                            HStack {
                                Text("第 \(item.group) 组  ·  \(report.groups[item.group]?.count ?? 0) 份")
                                Spacer()
                                Text("内容一致").foregroundStyle(.secondary)
                            }.font(.caption).padding(8).background(.primary.opacity(0.05),in:RoundedRectangle(cornerRadius:6))
                        }
                        SpaceRow(model:model,item:item,knownDuplicate:item.kind==3 && report.duplicatePaths.contains(item.id))
                    }
                }
            }.id(model.tab)
        }
    }
    var hint:String {
        switch model.tab {
        case .overview: return "按已分配的磁盘块估算。APFS 共享块、快照和无法读取的文件会造成差异。"
        case .large: return "按磁盘占用筛选和排序，稀疏文件仅计已分配空间。"
        case .cache: return "缓存重建需要时间。依赖及未完整读取的目录仅供查看。"
        case .duplicates: return "按文件内容长度筛选，逐字节比对。列表显示磁盘占用估算，每组保留一份。"
        }
    }
    var footer:some View {
        HStack(spacing:12) {
            if model.selected.isEmpty { Text(hint).font(.system(size:12)).foregroundStyle(.secondary) }
            else {
                Text("已选 \(model.selected.count) 项  ·  \(spaceSize(model.sum))").fontWeight(.medium)
                Button("清空选择") { model.selected.removeAll() }.buttonStyle(.plain).foregroundStyle(.secondary)
            }
            Spacer()
            if let count = model.report?.info.skipped, count>0 {
                Text("跳过 \(count) 项").foregroundStyle(.orange).help("无法读取、文件已变化或位于其他挂载卷")
            }
            if model.tab != .overview {
                Button("检查并清理…") { model.review = true }.disabled(model.selected.isEmpty)
            }
        }.padding(.horizontal,24).frame(height:54).background(rail)
    }
    var review:some View {
        VStack(alignment:.leading,spacing:16) {
            Text("将所选的 \(model.selected.count) 项移到废纸篓？").font(.title3.bold())
            Text("估算占用 \(spaceSize(model.sum))。移入废纸篓不会立即释放空间。").foregroundStyle(.secondary)
            ScrollView {
                LazyVStack(alignment:.leading,spacing:10) {
                    ForEach(model.selected.values.sorted { $0.id < $1.id }) { item in
                        Text(item.id).font(.system(size:12,design:.monospaced)).textSelection(.enabled)
                        if let keep = model.keep[item.group] {
                            Text("保留  "+keep.id).font(.caption).foregroundStyle(accent)
                        }
                        Divider()
                    }
                }
            }.frame(height:225)
            HStack {
                Spacer()
                Button("取消") { model.review = false }.keyboardShortcut(.cancelAction)
                Button("移到废纸篓",role:.destructive) { model.trash() }
            }
        }.padding(24).frame(width:570)
    }
    var body:some View {
        @Bindable var state = model
        VStack(spacing:0) {
            toolbar.disabled(model.cleaning)
            Divider()
            if model.cleaning || model.working {
                VStack(spacing:16) {
                    ProgressView()
                    Text(model.cleaning ? "正在检查并移到废纸篓…" : model.progress.verifying ? "正在逐字节比对…" : "正在估算文件占用…")
                    if !model.cleaning {
                        Text("\(model.progress.count.formatted()) 个文件  ·  \(spaceSize(model.progress.bytes))").foregroundStyle(.secondary).monospacedDigit()
                        Button("停止扫描") { model.cancel() }
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else if let report = model.report {
                headings(report).padding(.horizontal,24).padding(.vertical,17)
                Divider()
                content(report).frame(maxWidth:.infinity,maxHeight:.infinity).padding(.horizontal,22).padding(.vertical,14)
                footer
            } else {
                VStack(spacing:16) {
                    placeholder("externaldrive","尚无分析结果","扫描会统计所选目录及其子目录中的文件。")
                    Button("开始扫描") { model.begin() }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            }
        }.frame(width:884,height:565).background(surface).tint(accent)
            .onAppear { model.begin() }.onDisappear { model.cancel() }
            .interactiveDismissDisabled(model.cleaning)
            .sheet(isPresented:$state.review) { review }
            .alert("空间分析",isPresented:Binding(get:{model.message != nil},set:{ if !$0 { model.message=nil } })) {
                Button("好",role:.cancel) { model.message=nil }
            } message:{ Text(model.message ?? "") }
    }
}
