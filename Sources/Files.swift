import Foundation

enum Sort: String, CaseIterable {
    case name = "名称", date = "修改时间", size = "大小", kind = "种类"
}

struct Entry: Identifiable, Equatable {
    let url: URL
    let directory: Bool
    let modified: Date?
    let bytes: Int?
    let kind: String
    var id: String { url.path }
    var name: String { url.lastPathComponent }

    static let keys: [URLResourceKey] = [.isDirectoryKey, .isPackageKey, .contentModificationDateKey,
                                         .fileSizeKey, .isSymbolicLinkKey]
    init(_ url: URL) {
        self.url = url
        let v = try? url.resourceValues(forKeys: Set(Self.keys))
        let target = v?.isSymbolicLink == true ? try? url.resolvingSymlinksInPath().resourceValues(forKeys: [.isDirectoryKey, .isPackageKey]) : v
        directory = target?.isDirectory == true && target?.isPackage != true
        modified = v?.contentModificationDate
        bytes = directory ? nil : v?.fileSize
        kind = v?.isSymbolicLink == true ? "符号链接" : directory ? "文件夹" : (v?.isPackage == true ? (url.pathExtension == "app" ? "应用程序" : "程序包") : (url.pathExtension.isEmpty ? "文件" : url.pathExtension.uppercased() + " 文件"))
    }
}

struct Listing {
    let items: [Entry]
    var skipped = 0
    var limited = false
    let token = UUID()
}

struct Query {
    let folder: URL
    var text = ""
    var deep = false
    var hidden = false
    var order = Sort.name
    var reverse = false

    func read() throws -> Listing {
        let fm = FileManager.default
        let term = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let recursive = deep && !term.isEmpty
        var options: FileManager.DirectoryEnumerationOptions = [.skipsPackageDescendants]
        if !recursive { options.insert(.skipsSubdirectoryDescendants) }
        if !hidden { options.insert(.skipsHiddenFiles) }
        var skipped = 0
        var failure: Error?
        guard let iterator = fm.enumerator(at: folder, includingPropertiesForKeys: Entry.keys, options: options, errorHandler: { url, error in
            if url.path == folder.path { failure = error; return false }
            skipped += 1
            return true
        }) else { throw CocoaError(.fileReadUnknown) }
        var items = [Entry]()
        var limited = false
        for case let url as URL in iterator {
            try Task.checkCancellation()
            if recursive, (try? url.resourceValues(forKeys: [.isVolumeKey]).isVolume) == true {
                iterator.skipDescendants()
            }
            if term.isEmpty || url.lastPathComponent.localizedStandardContains(term) {
                items.append(Entry(url))
                if recursive && items.count >= 10000 { limited = true; break }
            }
        }
        if let failure { throw failure }
        try Task.checkCancellation()
        items.sort { a,b in
            if a.directory != b.directory { return a.directory }
            let (x,y) = reverse ? (b,a) : (a,b)
            switch order {
            case .date where x.modified != y.modified: return (x.modified ?? .distantPast) > (y.modified ?? .distantPast)
            case .size where x.bytes != y.bytes: return (x.bytes ?? -1) > (y.bytes ?? -1)
            case .kind where x.kind != y.kind: return x.kind.localizedStandardCompare(y.kind) == .orderedAscending
            default: return x.name.localizedStandardCompare(y.name) == .orderedAscending
            }
        }
        return Listing(items: items, skipped: skipped, limited: limited)
    }
}

struct FileProblem: LocalizedError {
    var errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

enum Files {
    static let fm = FileManager.default
    static func child(_ folder: URL, _ name: String) throws -> URL {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, name != ".", name != "..",
              !name.contains("/"), !name.utf8.contains(0) else { throw FileProblem("请输入有效的名称，不能包含 /。") }
        return folder.appendingPathComponent(name, isDirectory: false)
    }
    static func exists(_ url: URL) -> Bool {
        fm.fileExists(atPath: url.path) || (try? fm.destinationOfSymbolicLink(atPath: url.path)) != nil
    }
    static func create(_ folder: URL, name: String) throws -> URL {
        let target = try child(folder, name)
        try fm.createDirectory(at: target, withIntermediateDirectories: false)
        return target
    }
    static func rename(_ source: URL, name: String) throws -> URL {
        let target = try child(source.deletingLastPathComponent(), name)
        if target.path == source.path { return source }
        if exists(target) {
            let keys: Set<URLResourceKey> = [.fileResourceIdentifierKey]
            guard let a = try source.resourceValues(forKeys: keys).fileResourceIdentifier,
                  let b = try target.resourceValues(forKeys: keys).fileResourceIdentifier, a.isEqual(b),
                  try !fm.contentsOfDirectory(atPath: target.deletingLastPathComponent().path).contains(name)
            else { throw FileProblem("同名项目已存在，未覆盖。") }
        }
        try fm.moveItem(at: source, to: target)
        return target
    }
    static func transfer(_ source: URL, to folder: URL, move: Bool) throws -> URL {
        var dir: ObjCBool = false
        guard fm.fileExists(atPath: folder.path, isDirectory: &dir), dir.boolValue else { throw FileProblem("目标文件夹不可用。") }
        let src = source.resolvingSymlinksInPath().standardizedFileURL
        let dst = folder.resolvingSymlinksInPath().standardizedFileURL
        if dst.pathComponents.starts(with: src.pathComponents) { throw FileProblem("不能把文件夹放进它自身或子目录。") }
        if move && source.deletingLastPathComponent().resolvingSymlinksInPath().standardizedFileURL.path == dst.path { return source }
        var target = try child(folder, source.lastPathComponent)
        if exists(target) {
            guard !move else { throw FileProblem("目标已有同名项目，未移动。") }
            let ext = Entry(source).directory ? "" : source.pathExtension
            let stem = ext.isEmpty ? source.lastPathComponent : source.deletingPathExtension().lastPathComponent
            var n = 1
            repeat {
                let suffix = n == 1 ? " 副本" : " 副本 \(n)"
                target = try child(folder, stem + suffix + (ext.isEmpty ? "" : "." + ext))
                n += 1
            } while exists(target)
        }
        if move { try fm.moveItem(at: source, to: target) }
        else { try fm.copyItem(at: source, to: target) }
        return target
    }
}
