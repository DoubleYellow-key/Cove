// Copyright (C) 2026 DoubleYellow-key
// SPDX-License-Identifier: GPL-3.0-only

import Foundation
@main struct AnalysisChecks {
    static func main() throws {
        let fm=FileManager.default
        let root=fm.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent("Cove-测试-\(UUID())",isDirectory:true)
        try fm.createDirectory(at:root,withIntermediateDirectories:true)
        defer {try? fm.removeItem(at:root)}
        let folder=root.appendingPathComponent("__pycache__",isDirectory:true)
        try fm.createDirectory(at:folder,withIntermediateDirectories:false)
        let file=folder.appendingPathComponent("a.pyc")
        try Data([42]).write(to:file)
        let data=Data(repeating:7,count:1_234_567)
        for name in ["a","b","c"] {try data.write(to:root.appendingPathComponent(name))}
        let result=try ScanBuffer({_ in}).run(root,minimum:1_000_000)
        func onDisk(_ url:URL) -> UInt64 {
            var info=stat()
            precondition(lstat(url.path,&info)==0)
            return UInt64(info.st_blocks)*512
        }
        let all=["a","b","c"].map { onDisk(root.appendingPathComponent($0)) }
        precondition(result.info.bytes==all.reduce(0,+)+onDisk(file) && result.info.count==4)
        precondition(result.info.bytes==result.entries.map(\.size).reduce(0,+))
        let volume=result.volume!
        precondition(volume.capacity>0 && volume.used+volume.available==volume.capacity)
        precondition(result.cache.count==1 && result.cache[0].valid && result.cacheBytes==onDisk(file))
        precondition(result.duplicates.count==3 && result.extra(keeping:[result.duplicates[0].group:result.duplicates[0]])==all.dropFirst().reduce(0,+))
        precondition(result.entries.count==4 && result.large.count==3)
        print("PASS Swift ↔ Rust scan, Unicode paths, totals and duplicate bytes")
        let keep=result.duplicates[0]
        let plan=TrashPlan(root:root,items:Array(result.duplicates.dropFirst()),keepers:[keep])
        var moved=[URL]()
        try plan.execute { moved.append($0) }
        precondition(moved.count==2 && !moved.contains(keep.url))
        func reject(_ plan:TrashPlan) {
            do { try plan.execute { _ in fatalError("unsafe move") }; fatalError("should reject") }
            catch { print("PASS",error.localizedDescription) }
        }
        reject(TrashPlan(root:root,items:result.duplicates,keepers:[keep]))
        reject(TrashPlan(root:folder,items:result.large,keepers:[]))
        try Data([42]).write(to:keep.url)
        reject(plan)
        try Data([1,2,3]).write(to:file)
        reject(TrashPlan(root:root,items:result.cache,keepers:[]))
        print("PASS cleanup mock, no real trash operations")
    }
}
