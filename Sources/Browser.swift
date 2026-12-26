// Copyright (C) 2026 DoubleYellow-key
// SPDX-License-Identifier: GPL-3.0-only

import AppKit
import Observation

let home = FileManager.default.homeDirectoryForCurrentUser
var locations: [(String,String,URL)] { [
    (tr("Home"),"house",home), (tr("Desktop"),"desktopcomputer",home.appendingPathComponent("Desktop")),
    (tr("Downloads"),"arrow.down.circle",home.appendingPathComponent("Downloads")),
    (tr("Documents"),"doc.text",home.appendingPathComponent("Documents")),
    (tr("Pictures"),"photo.on.rectangle",home.appendingPathComponent("Pictures")),
    (tr("Applications"),"square.grid.2x2",URL(fileURLWithPath: "/Applications"))
] }

func title(_ url: URL) -> String {
    if url.path == "/" { return "Macintosh HD" }
    if url.path == home.path { return home.lastPathComponent }
    return locations.first { $0.2.path == url.path }?.0 ?? url.lastPathComponent
}
func storage(_ bytes: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
}

@Observable final class Pane: Identifiable {
    let id = UUID()
    var query: Query
    var folder: URL { query.folder }
    var listing = Listing(items: [])
    var selection = Set<String>()
    var selected: [URL] { selection.sorted().map { URL(fileURLWithPath: $0, isDirectory: false) } }
    var grid: Bool
    var loading = false
    var error: String?
    var free: Int64?
    var total: Int64?
    var back = [URL]()
    var forward = [URL]()
    var scroll = UUID()
    @ObservationIgnored weak var owner: Browser?
    @ObservationIgnored private var worker: Task<Void,Never>?
    @ObservationIgnored private var watcher: DispatchSourceFileSystemObject?
    @ObservationIgnored private var pending: DispatchWorkItem?
    init(_ url: URL, grid: Bool = false) {
        query = Query(folder: url.standardizedFileURL)
        self.grid = grid
    }
    deinit { worker?.cancel(); watcher?.cancel(); pending?.cancel() }

    func visit(_ url: URL, record: Bool = true) {
        let dest = url.standardizedFileURL
        if record && dest.path != folder.path { back.append(folder); forward.removeAll() }
        query = Query(folder: dest, deep: query.deep, hidden: query.hidden, order: query.order, reverse: query.reverse)
        listing = Listing(items: [])
        selection.removeAll()
        scroll = UUID()
        free = nil; total = nil
        watcher?.cancel(); watcher = nil
        owner?.save()
        load()
    }
    func previous() { if let url = back.popLast() { forward.append(folder); visit(url,record:false) } }
    func next() { if let url = forward.popLast() { back.append(folder); visit(url,record:false) } }
    func watch() {
        guard watcher == nil else { return }
        let descriptor = open(folder.path, O_EVTONLY | O_CLOEXEC)
        guard descriptor >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: [.write,.delete,.rename,.revoke], queue:.main)
        source.setCancelHandler { close(descriptor) }
        source.setEventHandler { [weak self] in
            guard let self else { return }
            self.pending?.cancel()
            let work = DispatchWorkItem { [weak self] in self?.load() }
            self.pending = work
            DispatchQueue.main.asyncAfter(deadline: .now()+0.35, execute:work)
        }
        watcher = source
        source.resume()
    }
    func suspend() {
        worker?.cancel(); pending?.cancel()
        watcher?.cancel(); watcher = nil
        loading = false
    }
    func load(debounce: Bool = false, reveal: Set<String>? = nil) {
        pending?.cancel()
        worker?.cancel()
        let request = query
        loading = true; error = nil
        if debounce { scroll = UUID() }
        worker = Task.detached(priority:.userInitiated) { [weak self] in
            do {
                if debounce { try await Task.sleep(nanoseconds: 185_000_000) }
                let result = try request.read()
                let volume = try? request.folder.resourceValues(forKeys: [.volumeAvailableCapacityKey,.volumeTotalCapacityKey])
                let freeBytes = volume?.volumeAvailableCapacity.map(Int64.init)
                let totalBytes = volume?.volumeTotalCapacity.map(Int64.init)
                try Task.checkCancellation()
                await MainActor.run { [weak self] in
                    guard let self, !Task.isCancelled else { return }
                    self.listing = result
                    self.selection = (reveal ?? self.selection).intersection(result.items.map(\.id))
                    if reveal != nil { self.scroll = UUID() }
                    self.loading = false
                    self.free = freeBytes
                    self.total = totalBytes
                    self.watch()
                }
            } catch {
                await MainActor.run { [weak self] in
                    guard let self, !Task.isCancelled else { return }
                    self.loading = false; self.error = error.localizedDescription
                    self.listing = Listing(items: []); self.selection = []
                }
            }
        }
    }
}

@Observable final class Browser {
    var tabs: [Pane]
    var left: Pane
    var right: Pane?
    var active: Pane
    var other: Pane? { right == nil ? nil : (active === left ? right : left) }
    var favorites: [URL]
    var drives: [URL] = []
    var light = UserDefaults.standard.bool(forKey:"light") {
        didSet { prefs.set(light,forKey:"light") }
    }
    func terminal(_ url: URL) {
        guard let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier:"com.apple.Terminal") else {
            message = tr("Terminal could not be found."); return
        }
        NSWorkspace.shared.open([url],withApplicationAt:terminal,configuration:NSWorkspace.OpenConfiguration()) { _, error in
            if let error { DispatchQueue.main.async { self.message = error.localizedDescription } }
        }
    }
    var language = AppLanguage.saved {
        didSet {
            prefs.set(language.rawValue,forKey:AppLanguage.preferenceKey)
            Strings.use(language)
        }
    }
    var analyzing = false
    var sidebar = true
    var preview: URL?
    var job: String?
    var message: String?
    var searchFocus = UUID()
    var keyMonitor: Any?
    let prefs = UserDefaults.standard
    let root = URL(fileURLWithPath: "/", isDirectory:true)
    init() {
        let base = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
        let project = base.lastPathComponent == "work" ? base : home
        let paths = prefs.stringArray(forKey:"tabs") ?? [project.path]
        let opened = paths.prefix(30).map { Pane(URL(fileURLWithPath:$0,isDirectory:true)) }
        let first = opened.first ?? Pane(home)
        tabs = opened.isEmpty ? [first] : Array(opened)
        let l = prefs.integer(forKey:"left")
        let initial = opened.indices.contains(l) ? opened[l] : first
        left = initial; active = initial
        let r = prefs.integer(forKey:"right")
        if prefs.bool(forKey:"split"), opened.indices.contains(r), opened[r] !== initial { right = opened[r] }
        favorites = (prefs.stringArray(forKey:"pins") ?? (project == home ? [] : [project.path])).map { URL(fileURLWithPath:$0,isDirectory:true) }
        let modes = prefs.array(forKey:"modes") as? [Bool] ?? []
        for (i,tab) in tabs.enumerated() { tab.owner = self; tab.grid = modes.indices.contains(i) ? modes[i] : false }
        volumes()
    }
    func volumes() {
        drives = [root] + (FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys:nil,options:.skipHiddenVolumes) ?? []).filter { $0.path.hasPrefix("/Volumes/") }
    }
    func save() {
        prefs.set(tabs.map { $0.folder.path },forKey:"tabs")
        prefs.set(tabs.map(\.grid),forKey:"modes")
        prefs.set(tabs.firstIndex { $0 === left } ?? 0,forKey:"left")
        prefs.set(tabs.firstIndex { $0 === right } ?? 0,forKey:"right")
        prefs.set(right != nil,forKey:"split")
        prefs.set(favorites.map(\.path),forKey:"pins")
    }
    func pin(_ url: URL) {
        if favorites.contains(where:{ $0.path == url.path }) { favorites.removeAll { $0.path == url.path } }
        else { favorites.append(url) }
        save()
    }
    func focus(_ pane: Pane) {
        if pane !== left && pane !== right {
            active.suspend()
            if active === left { left = pane } else { right = pane }
            pane.load()
        }
        active = pane
        save()
    }
    func add(_ url: URL? = nil) {
        let tab = Pane(url ?? active.folder,grid:active.grid)
        tab.owner = self; tabs.append(tab)
        focus(tab)
    }
    func split() {
        if let other {
            other.suspend()
            left = active; right = nil
        } else {
            let next = tabs.first(where: { $0 !== active }) ?? Pane(active.folder,grid:active.grid)
            if next.owner == nil { next.owner = self; tabs.append(next) }
            right = next; next.load()
        }
        save()
    }
    func close(_ tab: Pane) {
        guard tabs.count > 1 else { NSApp.mainWindow?.close(); return }
        tab.suspend()
        tabs.removeAll { $0 === tab }
        if tab === right { right = nil; active = left }
        else if tab === left {
            left = right ?? tabs[0]; right = nil; active = left; left.load()
        }
        save()
    }
    func open(_ pane: Pane) {
        guard let path = pane.selection.first, pane.selection.count == 1,
              let item = pane.listing.items.first(where: { $0.id == path }) else { return }
        if item.directory { pane.visit(item.url) }
        else if !NSWorkspace.shared.open(item.url) { message = tr("Could not open “%@”.", item.name) }
    }
    func quickLook() { preview = preview == nil ? active.selected.first : nil }
    func reveal() {
        NSWorkspace.shared.activateFileViewerSelecting(active.selection.isEmpty ? [active.folder] : active.selected)
    }
    func copy(paths: Bool = false) {
        let urls = active.selected
        guard !urls.isEmpty else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        if paths { pb.setString(urls.map(\.path).joined(separator:"\n"),forType:.string) }
        else { pb.writeObjects(urls as [NSURL]) }
    }
    func paste(move: Bool) {
        let urls = NSPasteboard.general.readObjects(forClasses:[NSURL.self],options:[.urlReadingFileURLsOnly:true]) as? [URL] ?? []
        transfer(urls, into:active,move:move)
    }
    func perform(_ label: String, into pane: Pane, _ action: @escaping () throws -> [URL]) {
        guard job == nil else { NSSound.beep(); return }
        let start = pane.folder
        job = label
        Task.detached(priority:.userInitiated) {
            let result = Result { try action() }
            await MainActor.run {
                self.job = nil
                for p in [self.left,self.right].compactMap({$0}) {
                    if case .success(let urls) = result, p === pane, p.folder == start, !urls.isEmpty {
                        p.load(reveal:Set(urls.map(\.path)))
                    } else { p.load() }
                }
                if case .failure(let error) = result { self.message = error.localizedDescription }
            }
        }
    }
    func transfer(_ urls: [URL], into pane: Pane, move: Bool) {
        guard !urls.isEmpty else { return }
        let dest = pane.folder
        let status = move ? tr("Moving %@…", itemCount(urls.count)) : tr("Copying %@…", itemCount(urls.count))
        perform(status,into:pane) {
            try Self.batch(urls) { try Files.transfer($0,to:dest,move:move) }
        }
    }
    static func batch(_ urls: [URL], _ action: (URL) throws -> URL) throws -> [URL] {
        var done = [URL]()
        for url in urls {
            do { done.append(try action(url)) }
            catch { throw FileProblem(tr("Completed %@ of %@. Stopped at “%@”.\n%@", done.count, urls.count, url.lastPathComponent, error.localizedDescription)) }
        }
        return done
    }
    func trash() {
        let urls = active.selected
        guard !urls.isEmpty, job == nil else { return }
        let alert = NSAlert()
        alert.messageText = urls.count == 1
            ? tr("Move “%@” to Trash?", urls[0].lastPathComponent)
            : tr("Move %@ to Trash?", itemCount(urls.count))
        alert.informativeText = tr("You can put these items back from the Trash.")
        alert.addButton(withTitle:tr("Move to Trash")).hasDestructiveAction = true
        alert.addButton(withTitle:tr("Cancel")).keyEquivalent = "\u{1b}"
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        perform(tr("Moving to Trash…"),into:active) {
            _ = try Self.batch(urls) { try FileManager.default.trashItem(at:$0,resultingItemURL:nil); return $0 }
            return []
        }
    }
    func prompt(_ title: String, value: String, button: String) -> String? {
        let alert = NSAlert()
        alert.messageText = title
        let field = NSTextField(string:value)
        field.frame = NSRect(x:0,y:0,width:350,height:26)
        field.lineBreakMode = .byTruncatingMiddle
        field.cell?.isScrollable = true
        alert.accessoryView = field; alert.window.initialFirstResponder = field
        alert.addButton(withTitle:button)
        alert.addButton(withTitle:tr("Cancel")).keyEquivalent = "\u{1b}"
        return alert.runModal() == .alertFirstButtonReturn ? field.stringValue : nil
    }
    func create() {
        let folder = active.folder
        guard let name = prompt(tr("New Folder"),value:tr("Untitled Folder"),button:tr("Create")) else { return }
        perform(tr("Creating…"),into:active) { [try Files.create(folder,name:name)] }
    }
    func rename() {
        guard active.selection.count == 1, let file = active.selected.first,
              let name = prompt(tr("Rename"),value:file.lastPathComponent,button:tr("OK")) else { return }
        perform(tr("Renaming…"),into:active) { [try Files.rename(file,name:name)] }
    }
    func go() {
        guard let input = prompt(tr("Go to Folder"),value:active.folder.path,button:tr("Go")) else { return }
        let path = (input as NSString).expandingTildeInPath
        guard !path.isEmpty else { return }
        active.visit(URL(fileURLWithPath:path,isDirectory:true,relativeTo:active.folder).absoluteURL)
    }
    func hidden() { active.query.hidden.toggle(); active.load() }
}
