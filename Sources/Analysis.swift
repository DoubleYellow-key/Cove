// Copyright (C) 2026 DoubleYellow-key
// SPDX-License-Identifier: GPL-3.0-only

import AppKit
import Foundation
import Observation

// Foundation shortens /private/var and /private/tmp when resolving links.
// Match the canonical paths returned by Rust for both scanning and cleanup.
func scanRoot(_ url:URL) -> URL {
    url.withUnsafeFileSystemRepresentation { path in
        guard let path, let resolved = realpath(path,nil) else { return url }
        defer { free(resolved) }
        return URL(fileURLWithFileSystemRepresentation:resolved,isDirectory:true,relativeTo:nil)
    }
}

enum SpaceTab: String, CaseIterable {
    case overview = "Overview", large = "Large Files", duplicates = "Duplicates", cache = "Dev Caches"
    var icon: String {
        switch self {
        case .overview: return "rectangle.3.group"
        case .large: return "doc"
        case .duplicates: return "square.on.square"
        case .cache: return "hammer"
        }
    }
}

struct DiskItem: Identifiable, Sendable {
    let kind: UInt32
    let url: URL
    let size: UInt64
    let stamp: UInt64
    let group: UInt64
    var id: String { url.path }
    var directory: Bool { [2,5,6,8].contains(kind) }
    var name: String { url.lastPathComponent }
    var bytes: String { spaceSize(size) }
    var valid: Bool {
        url.withUnsafeFileSystemRepresentation { cove_unchanged($0,stamp,directory) }
    }
}

func spaceSize(_ n: UInt64) -> String {
    n == 0 ? "0 B" : storage(Int64(clamping:n))
}

struct ScanInfo: Sendable {
    var count: UInt64 = 0
    var bytes: UInt64 = 0
    var skipped: UInt64 = 0
    var verifying = false
}

struct VolumeSpace: Sendable {
    let capacity: UInt64
    let available: UInt64
    var used: UInt64 { capacity - available }

    init?(_ url:URL) {
        let values = try? url.resourceValues(forKeys:[.volumeTotalCapacityKey,.volumeAvailableCapacityKey])
        guard let total = values?.volumeTotalCapacity, let free = values?.volumeAvailableCapacity,
              total > 0, free >= 0, free <= total else { return nil }
        capacity = UInt64(total)
        available = UInt64(free)
    }
}

struct Report: Sendable {
    var volume: VolumeSpace?
    var entries = [DiskItem]()
    var large = [DiskItem]()
    var cache = [DiskItem]()
    var duplicates = [DiskItem]()
    var groups = [UInt64:[DiskItem]]()
    var duplicatePaths = Set<String>()
    private var duplicateBytes: UInt64 = 0
    func extra(keeping keep:[UInt64:DiskItem]) -> UInt64 {
        duplicateBytes - keep.values.reduce(0) { $0 + $1.size }
    }
    var cacheBytes: UInt64 = 0
    var info = ScanInfo()
    var minimum: UInt64 = 0
    mutating func finish() {
        func order(_ a:DiskItem,_ b:DiskItem) -> Bool {
            a.size == b.size ? a.id < b.id : a.size > b.size
        }
        entries.sort(by:order)
        large.sort(by:order)
        cache.sort(by:order)
        cacheBytes = cache.reduce(0) { $0 + $1.size }
        groups = Dictionary(grouping:duplicates,by:\.group)
        duplicatePaths = Set(duplicates.map(\.id))
        // Identical content may have different on-disk allocations. Sort whole groups.
        let totals = groups.mapValues { $0.reduce(UInt64(0)) { $0 + $1.size } }
        duplicateBytes = totals.values.reduce(0,+)
        duplicates.sort { a,b in
            if a.group == b.group { return a.id < b.id }
            let x = totals[a.group] ?? 0, y = totals[b.group] ?? 0
            return x == y ? a.group < b.group : x > y
        }
    }
}

// The Rust entry point invokes this sink synchronously on the scan worker.
final class ScanBuffer {
    var report = Report()
    var last = 0.0
    let progress: (ScanInfo) -> Void
    init(_ progress:@escaping (ScanInfo) -> Void) { self.progress = progress }
    func run(_ root:URL, minimum:UInt64) throws -> Report {
        let ptr = Unmanaged.passUnretained(self).toOpaque()
        let status = scanRoot(root).withUnsafeFileSystemRepresentation { path in
            cove_scan(path,minimum,ptr) { context,kind,path,size,stamp,group in
                guard !Task.isCancelled, let context, let path else { return false }
                let buffer = Unmanaged<ScanBuffer>.fromOpaque(context).takeUnretainedValue()
                if kind == 0 || kind == 7 {
                    buffer.report.info = ScanInfo(count:stamp,bytes:size,skipped:group,verifying:kind == 7)
                    let now = ProcessInfo.processInfo.systemUptime
                    if now - buffer.last >= 0.15 {
                        buffer.last = now
                        buffer.progress(buffer.report.info)
                    }
                } else {
                    let url = URL(fileURLWithFileSystemRepresentation:path,isDirectory:kind == 2 || kind >= 5,relativeTo:nil)
                    let item = DiskItem(kind:kind,url:url,size:size,stamp:stamp,group:group)
                    switch kind {
                    case 3: buffer.report.large.append(item)
                    case 4: buffer.report.duplicates.append(item)
                    case 5,6: buffer.report.cache.append(item)
                    default: buffer.report.entries.append(item)
                    }
                }
                return true
            }
        }
        try Task.checkCancellation()
        guard status == 0 else { throw FileProblem(tr("Can’t scan this folder. Check that it still exists and that you have permission to read it.")) }
        report.volume = VolumeSpace(root)
        report.minimum = minimum
        report.finish()
        return report
    }
}

struct TrashPlan {
    let root:URL
    let items:[DiskItem]
    let keepers:[DiskItem]
    func execute(move:(URL) throws -> Void) throws {
        let base = scanRoot(root).pathComponents
        func check(_ row:DiskItem) throws {
            let path = row.url.pathComponents
            guard path.count > base.count, path.starts(with:base),
                  [3,4,5].contains(row.kind), row.valid else {
                throw FileProblem(tr("“%@” changed or is unavailable. The operation stopped. Please scan again.", row.name))
            }
        }
        let retain = Dictionary(uniqueKeysWithValues:keepers.map { ($0.group,$0) })
        let chosen = Set(items.map(\.id))
        for item in items {
            if item.kind == 4 {
                guard let original = retain[item.group], !chosen.contains(original.id) else {
                    throw FileProblem(tr("Keep at least one file in each group."))
                }
                try check(original)
            }
            try check(item)
            try move(item.url)
        }
    }
}

@MainActor @Observable final class SpaceModel {
    var folder:URL
    var tab = SpaceTab.overview
    var history:[URL] = []
    var report:Report?
    var progress = ScanInfo()
    var working = false
    var cleaning = false
    var message:String?
    var selected = [String:DiskItem]()
    var keep = [UInt64:DiskItem]()
    var review = false
    var threshold:UInt64 = 100_000_000
    var minimum:UInt64 = 1_000_000
    @ObservationIgnored private var worker:Task<Void,Never>?
    @ObservationIgnored private var version = UUID()
    init(folder:URL) { self.folder = folder.standardizedFileURL.resolvingSymlinksInPath() }
    var sum:UInt64 { selected.values.reduce(0) { $0+$1.size } }

    func begin(duplicates:Bool = false) {
        cancel()
        let run = version
        let root = folder, limit = duplicates ? minimum : 0
        working = true; selected.removeAll(); progress = ScanInfo()
        if !duplicates { report = nil; keep.removeAll() }
        worker = Task.detached(priority:.userInitiated) { [weak self] in
            let buffer = ScanBuffer { [weak self] info in
                Task { @MainActor in
                    if let self, self.version == run && self.working { self.progress = info }
                }
            }
            let result = Result { try buffer.run(root,minimum:limit) }
            await MainActor.run { [weak self] in
                guard let self, self.version == run else { return }
                self.working = false
                switch result {
                case .success(let report):
                    self.report = report
                    self.keep = report.groups.compactMapValues { $0.first }
                case .failure(let error):
                    self.message = error.localizedDescription
                }
            }
        }
    }
    func cancel() {
        worker?.cancel(); worker = nil; version = UUID(); working = false
    }
    func navigate(to url:URL, record:Bool = true) {
        let next = url.standardizedFileURL.resolvingSymlinksInPath()
        if record && next != folder { history.append(folder) }
        folder = next; tab = .overview; begin()
    }
    func pick() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false; panel.canChooseDirectories = true
        panel.directoryURL = folder; panel.prompt = tr("Scan This Folder")
        if panel.runModal() == .OK, let url = panel.url { navigate(to:url) }
    }
    func reveal(_ item:DiskItem) { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
    func choose(_ item:DiskItem) {
        if selected[item.id] == nil { selected[item.id] = item }
        else { selected.removeValue(forKey:item.id) }
    }
    func retain(_ item:DiskItem) {
        selected.removeValue(forKey:item.id)
        keep[item.group] = item
    }
    func trash() {
        guard !selected.isEmpty, !working, !cleaning else { return }
        let plan = TrashPlan(root:folder,items:selected.values.sorted { $0.id < $1.id },keepers:Array(keep.values))
        let compare = tab == .duplicates
        review = false; cleaning = true
        Task.detached(priority:.userInitiated) {
            var moved = 0
            var failure:String?
            do {
                try plan.execute { url in
                    try FileManager.default.trashItem(at:url,resultingItemURL:nil)
                    moved += 1
                }
            } catch { failure = error.localizedDescription }
            let summary = tr("Moved %@ of %@ to Trash.", moved, plan.items.count) + (failure.map { "\n" + $0 } ?? "")
            await MainActor.run {
                self.cleaning = false
                self.begin(duplicates:compare)
                self.message = summary
            }
        }
    }
}
