// Copyright (C) 2026 DoubleYellow-key
// SPDX-License-Identifier: GPL-3.0-only

import Foundation
@main struct Checks {
    static func main() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent("Cove-\(UUID())",isDirectory:true)
        try fm.createDirectory(at:base,withIntermediateDirectories:false)
        defer { try? fm.removeItem(at:base) }
        func test(_ label:String, _ check:@autoclosure () throws -> Bool) throws {
            if try !check() { fatalError(label) }
            print("PASS",label)
        }
        func reject(_ label:String, _ action:() throws -> Void) {
            do { try action(); fatalError(label) } catch { print("PASS",label) }
        }
        let a = try Files.create(base,name:"工作 区")
        let b = try Files.create(base,name:"导出")
        let src = a.appendingPathComponent("main.swift")
        let data = Data("print(123)".utf8)
        try data.write(to:src)
        try data.write(to:base.appendingPathComponent(".hidden"))
        try test("隐藏项目",Query(folder:base).read().items.count == 2)
        try test("显示所有项目",Query(folder:base,hidden:true).read().items.count == 3)
        try test("当前目录",Query(folder:base,text:"main").read().items.isEmpty)
        try test("递归匹配",Query(folder:base,text:"MAIN",deep:true).read().items.count == 1)
        let copy = try Files.transfer(src,to:b,move:false)
        try test("文件复制",Data(contentsOf:copy) == data)
        Strings.use(.chinese)
        let dup = try Files.transfer(src,to:b,move:false)
        try test("同名保留",dup.lastPathComponent == "main 副本.swift")
        Strings.use(.english)
        let englishCopy = try Files.transfer(src,to:b,move:false)
        try test("English copy suffix",englishCopy.lastPathComponent == "main copy.swift")
        reject("拒绝同名移动") { _ = try Files.transfer(src,to:b,move:true) }
        try test("源文件保留",Data(contentsOf:src) == data)
        let renamed = try Files.rename(src,name:"cove.swift")
        let moved = try Files.transfer(renamed,to:b,move:true)
        try test("重命名和移动",!Files.exists(renamed) && Files.exists(moved))
        reject("拒绝递归复制") { _ = try Files.transfer(base,to:a,move:false) }
        reject("拒绝路径穿越") { _ = try Files.create(a,name:"../escape") }
        reject("拒绝重复创建") { _ = try Files.create(base,name:"导出") }
        let link = a.appendingPathComponent("link")
        try fm.createSymbolicLink(at:link,withDestinationURL:b)
        reject("拒绝通过软链接递归复制") { _ = try Files.transfer(b,to:link,move:false) }
        try test("目录置顶",Query(folder:base,hidden:true,order:.size).read().items.first?.directory == true)
        let f = b.appendingPathComponent("0.txt")
        try Data().write(to:f)
        try test("大小排序",Query(folder:b,order:.size).read().items.last?.name == "0.txt")
        try test("反向排序",Query(folder:b,order:.size,reverse:true).read().items.first?.name == "0.txt")
    }
}
