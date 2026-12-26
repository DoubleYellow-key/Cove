// Copyright (C) 2026 DoubleYellow-key
// SPDX-License-Identifier: GPL-3.0-only

import SwiftUI
import AppKit

let amber = NSColor(name:nil) { t in
    t.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua ?
        NSColor(srgbRed:1,green:0.80,blue:0.26,alpha:1) : NSColor(srgbRed:0.62,green:0.36,blue:0.01,alpha:1)
}
let fileID = NSUserInterfaceItemIdentifier("file")
let dateWidth: CGFloat = 150
let sizeWidth: CGFloat = 87
let kindWidth: CGFloat = 115

final class FileView: NSView {
    static let folderIcon: NSImage = {
        let image = NSImage(systemSymbolName:"folder.fill",accessibilityDescription:nil)!
        return image.withSymbolConfiguration(.init(paletteColors:[NSColor(srgbRed:1,green:0.79,blue:0.27,alpha:1)])) ?? image
    }()
    var entry: Entry?
    var icon: NSImage?
    var grid = false
    var selected = false
    var parentPath: String?
    static let stamp: DateFormatter = {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier:"en_US_POSIX")
        fmt.dateFormat = "yyyy/MM/dd  HH:mm"
        return fmt
    }()
    override var isFlipped: Bool { true }
    override func draw(_ rect: NSRect) {
        guard let entry else { return }
        if selected {
            amber.withAlphaComponent(0.15).setFill()
            NSBezierPath(roundedRect:bounds.insetBy(dx:1,dy:0.5),xRadius:8,yRadius:8).fill()
        }
        let w = bounds.width, h = bounds.height
        func text(_ str:String, x:CGFloat, y:CGFloat, width:CGFloat, size:CGFloat = 12, primary:Bool = false, align:NSTextAlignment = .left) {
            let style = NSMutableParagraphStyle()
            style.lineBreakMode = primary ? .byTruncatingMiddle : .byTruncatingTail
            style.alignment = align
            let font = primary ? NSFont.systemFont(ofSize:size,weight:.medium) : NSFont.monospacedSystemFont(ofSize:size-0.7,weight:.regular)
            (str as NSString).draw(in:CGRect(x:x,y:y,width:max(0,width),height:21),
                                   withAttributes:[.font:font, .paragraphStyle:style,
                                                    .foregroundColor:primary ? NSColor.labelColor : NSColor.secondaryLabelColor])
        }
        let d:CGFloat = grid ? 68 : 23
        let dh = entry.directory ? d * 0.8 : d
        let frame = CGRect(x:grid ? (w-d)/2 : 10,y:grid ? 5+(d-dh)/2 : (h-dh)/2,width:d,height:dh)
        icon?.draw(in:frame,from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
        if grid {
            text(entry.name,x:4,y:78,width:w-8,size:12.5,primary:true,align:.center)
            if let parentPath { text(parentPath,x:4,y:96,width:w-8,size:10.5,align:.center) }
        } else {
            let details = w > 590
            let date = w > 450
            let sizeX = w - sizeWidth
            let dateX = sizeX - (date ? dateWidth : 0)
            let kindX = dateX - (details ? kindWidth : 0)
            text(entry.name,x:44,y:parentPath == nil ? (h-17)/2 : 4,width:kindX-54,size:13,primary:true)
            if let parentPath { text(parentPath,x:44,y:22,width:kindX-54,size:10.5) }
            if details { text(entry.kind,x:kindX,y:(h-15)/2,width:kindWidth-10) }
            if date, let time = entry.modified { text(Self.stamp.string(from:time),x:dateX,y:(h-15)/2,width:dateWidth) }
            text(entry.bytes.map { storage(Int64($0)) } ?? "—",x:sizeX,y:(h-15)/2,width:sizeWidth-10,align:.right)
        }
    }
}
final class Tile: NSCollectionViewItem {
    override func loadView() { view = FileView() }
    override var isSelected: Bool {
        didSet { (view as? FileView)?.selected = isSelected; view.needsDisplay = true }
    }
}

final class ActionItem: NSMenuItem {
    var handler: (() -> Void)?
    init(_ title:String, _ symbol:String, _ action:@escaping () -> Void) {
        super.init(title:title,action:#selector(fire),keyEquivalent:"")
        target = self; handler = action
        image = NSImage(systemSymbolName:symbol,accessibilityDescription:nil)
    }
    required init(coder:NSCoder) { fatalError() }
    @objc func fire() { handler?() }
}

final class FileCollection: NSCollectionView {
    weak var bridge: FileList.Bridge?
    override func mouseDown(with event: NSEvent) {
        guard let bridge else { return }
        bridge.activate()
        let point = convert(event.locationInWindow, from:nil)
        if event.clickCount == 2, let idx = indexPathForItem(at:point), bridge.items.indices.contains(idx.item) {
            bridge.pane.selection = [bridge.items[idx.item].id]
            bridge.browser.open(bridge.pane)
            return
        }
        super.mouseDown(with:event)
        bridge.updateSelection()
    }
    override func menu(for event: NSEvent) -> NSMenu? {
        guard let b = bridge else { return nil }
        b.activate()
        let point = convert(event.locationInWindow,from:nil)
        let menu = NSMenu()
        let model = b.browser, pane = b.pane
        if let idx = indexPathForItem(at:point), b.items.indices.contains(idx.item) {
            if !selectionIndexPaths.contains(idx) { selectionIndexPaths = [idx] }
            b.updateSelection()
            let item = b.items[idx.item]
            if pane.selection.count == 1 {
                menu.addItem(ActionItem(tr("Open"),"arrow.up.forward.square") { model.open(pane) })
                if item.directory {
                    menu.addItem(ActionItem(tr("Open in Terminal"),"terminal") { model.terminal(item.url) })
                    menu.addItem(ActionItem(tr("Open in New Tab"),"plus.square.on.square") { model.add(item.url) })
                    menu.addItem(ActionItem(model.favorites.contains(where:{$0.path == item.id}) ? tr("Remove from Favorites") : tr("Add to Favorites"),"star") { model.pin(item.url) })
                }
                menu.addItem(ActionItem(tr("Quick Look"),"eye") { model.quickLook() })
                menu.addItem(ActionItem(tr("Rename"),"pencil") { model.rename() })
            }
            menu.addItem(.separator())
            menu.addItem(ActionItem(tr("Copy"),"doc.on.doc") { model.copy() })
            menu.addItem(ActionItem(tr("Copy Path"),"link") { model.copy(paths:true) })
            if let other = model.other {
                menu.addItem(ActionItem(tr("Copy to Other Pane"),"rectangle.split.2x1") { model.transfer(pane.selected,into:other,move:false) })
                menu.addItem(ActionItem(tr("Move to Other Pane"),"arrow.right.arrow.left") { model.transfer(pane.selected,into:other,move:true) })
            }
            menu.addItem(ActionItem(tr("Show in Finder"),"magnifyingglass") { model.reveal() })
            menu.addItem(.separator())
            menu.addItem(ActionItem(tr("Move to Trash"),"trash") { model.trash() })
        } else {
            selectionIndexPaths = []; b.updateSelection()
            menu.addItem(ActionItem(tr("New Folder"),"folder.badge.plus") { model.create() })
            menu.addItem(ActionItem(tr("Paste Items"),"doc.on.clipboard") { model.paste(move:false) })
            menu.addItem(ActionItem(tr("Refresh"),"arrow.clockwise") { pane.load() })
            menu.addItem(ActionItem(pane.query.hidden ? tr("Hide Hidden Files") : tr("Show Hidden Files"),"eye") { model.hidden() })
        }
        return menu
    }
}

struct FileList: NSViewRepresentable {
    let pane: Pane
    let browser: Browser
    let listing: Listing
    let grid: Bool
    let selection: Set<String>
    let scroll: UUID
    let width: CGFloat
    let deep: Bool
    func makeCoordinator() -> Bridge { Bridge(pane,browser) }
    func makeNSView(context:Context) -> NSScrollView {
        let view = NSScrollView()
        let files = FileCollection()
        let layout = NSCollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 0
        layout.minimumLineSpacing = 1
        layout.scrollDirection = .vertical
        files.collectionViewLayout = layout
        files.backgroundColors = [.clear]
        files.bridge = context.coordinator
        files.dataSource = context.coordinator
        files.delegate = context.coordinator
        files.isSelectable = true
        files.allowsMultipleSelection = true
        files.register(Tile.self,forItemWithIdentifier:fileID)
        files.registerForDraggedTypes([.fileURL])
        files.setDraggingSourceOperationMask(.copy,forLocal:true)
        files.setDraggingSourceOperationMask(.copy,forLocal:false)
        files.autoresizingMask = [.width]
        view.drawsBackground = false
        view.hasVerticalScroller = true
        view.scrollerStyle = .overlay
        view.automaticallyAdjustsContentInsets = false
        view.documentView = files
        context.coordinator.view = files
        return view
    }
    func updateNSView(_ sv:NSScrollView, context:Context) {
        let b = context.coordinator
        guard let cv = b.view, let layout = cv.collectionViewLayout as? NSCollectionViewFlowLayout else { return }
        let w = max(1,floor(width))
        let cell = NSSize(width:grid ? floor(w / max(1,floor(w/126))) : w, height:grid ? 116 : deep ? 42 : 37)
        b.updating = true
        defer { b.updating = false }
        let refresh = b.token != listing.token || b.grid != grid || b.deep != deep
        if layout.itemSize != cell {
            layout.itemSize = cell
            layout.invalidateLayout()
        }
        if refresh {
            b.items = listing.items; b.token = listing.token; b.grid = grid; b.deep = deep
            b.indices = Dictionary(uniqueKeysWithValues:listing.items.enumerated().map { ($0.element.id,$0.offset) })
            cv.reloadData()
        }
        let indexes = Set(selection.compactMap { b.indices[$0].map { IndexPath(item:$0,section:0) } })
        if cv.selectionIndexPaths != indexes { cv.selectionIndexPaths = indexes }
        if b.scroll != scroll || (refresh && !indexes.isEmpty) {
            b.scroll = scroll
            cv.layoutSubtreeIfNeeded()
            if let first = indexes.min() { cv.scrollToItems(at:[first],scrollPosition:.nearestVerticalEdge) }
            else { sv.contentView.scroll(to:.zero); sv.reflectScrolledClipView(sv.contentView) }
        }
    }

    final class Bridge: NSObject, NSCollectionViewDataSource, NSCollectionViewDelegate {
        let pane: Pane
        let browser: Browser
        var items = [Entry]()
        var indices = [String:Int]()
        var grid = false, deep = false, updating = false
        var token:UUID?, scroll:UUID?
        weak var view: FileCollection?
        init(_ pane:Pane,_ browser:Browser) { self.pane = pane; self.browser = browser }
        func activate() {
            if browser.active !== pane { browser.focus(pane) }
            if let view { view.window?.makeFirstResponder(view) }
        }
        func updateSelection() {
            guard !updating, let view else { return }
            let ids = Set(view.selectionIndexPaths.compactMap { items.indices.contains($0.item) ? items[$0.item].id : nil })
            if pane.selection != ids { pane.selection = ids }
        }
        func collectionView(_ cv:NSCollectionView,numberOfItemsInSection section:Int) -> Int { items.count }
        func collectionView(_ cv:NSCollectionView,itemForRepresentedObjectAt indexPath:IndexPath) -> NSCollectionViewItem {
            let cell = cv.makeItem(withIdentifier:fileID,for:indexPath)
            let item = items[indexPath.item]
            let content = cell.view as! FileView
            content.entry = item; content.grid = grid; content.selected = pane.selection.contains(item.id)
            content.parentPath = deep ? item.url.deletingLastPathComponent().path : nil
            content.icon = item.directory ? FileView.folderIcon : NSWorkspace.shared.icon(forFile:item.id)
            content.toolTip = item.id
            content.setAccessibilityElement(true)
            content.setAccessibilityLabel(item.name)
            content.needsDisplay = true
            return cell
        }
        func collectionView(_ cv:NSCollectionView,didSelectItemsAt paths:Set<IndexPath>) { updateSelection() }
        func collectionView(_ cv:NSCollectionView,didDeselectItemsAt paths:Set<IndexPath>) { updateSelection() }
        func collectionView(_ cv:NSCollectionView,pasteboardWriterForItemAt path:IndexPath) -> NSPasteboardWriting? { items[path.item].url as NSURL }
        func collectionView(_ cv:NSCollectionView,validateDrop info:NSDraggingInfo,proposedIndexPath path:AutoreleasingUnsafeMutablePointer<NSIndexPath>,dropOperation op:UnsafeMutablePointer<NSCollectionView.DropOperation>) -> NSDragOperation {
            if info.draggingSource as? NSCollectionView === cv { return [] }
            op.pointee = .before
            return .copy
        }
        func collectionView(_ cv:NSCollectionView,acceptDrop info:NSDraggingInfo,indexPath:IndexPath,dropOperation:NSCollectionView.DropOperation) -> Bool {
            guard let urls = info.draggingPasteboard.readObjects(forClasses:[NSURL.self],options:[.urlReadingFileURLsOnly:true]) as? [URL], !urls.isEmpty else { return false }
            browser.transfer(urls,into:pane,move:false)
            return true
        }
    }
}
