// Copyright (C) 2026 DoubleYellow-key
// SPDX-License-Identifier: GPL-3.0-only

import AppKit
let output = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
func color(_ hex:Int) -> NSColor {
    NSColor(srgbRed:CGFloat(hex >> 16)/255,green:CGFloat(hex >> 8 & 255)/255,blue:CGFloat(hex & 255)/255,alpha:1)
}
func paint(_ path:NSBezierPath,_ a:Int,_ b:Int,_ angle:CGFloat = 90) {
    NSGradient(starting:color(a),ending:color(b))!.draw(in:path,angle:angle)
}
for point in [16,32,128,256,512] {
    for scale in [1,2] {
        let n = point * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:rep)
        let t = NSAffineTransform()
        t.scale(by:CGFloat(n)/1024); t.concat()
        let box = NSBezierPath(roundedRect:NSRect(x:94,y:94,width:836,height:836),xRadius:199,yRadius:199)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowOffset = NSSize(width:0,height:-13); shadow.shadowBlurRadius = 22
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.28); shadow.set()
        color(0x16171a).setFill(); box.fill()
        NSGraphicsContext.restoreGraphicsState()
        paint(box,0x18191c,0x36383e,65)
        color(0x4b4c50).setStroke()
        box.lineWidth = 3; box.stroke()
        let tab = NSBezierPath()
        tab.move(to:NSPoint(x:204,y:371))
        tab.line(to:NSPoint(x:204,y:697))
        tab.curve(to:NSPoint(x:262,y:755),controlPoint1:NSPoint(x:204,y:735),controlPoint2:NSPoint(x:224,y:755))
        tab.line(to:NSPoint(x:396,y:755))
        tab.curve(to:NSPoint(x:446,y:731),controlPoint1:NSPoint(x:419,y:755),controlPoint2:NSPoint(x:430,y:750))
        tab.line(to:NSPoint(x:493,y:680))
        tab.line(to:NSPoint(x:762,y:680))
        tab.curve(to:NSPoint(x:820,y:622),controlPoint1:NSPoint(x:800,y:680),controlPoint2:NSPoint(x:820,y:660))
        tab.line(to:NSPoint(x:820,y:371)); tab.close()
        paint(tab,0xc66c0d,0xffb52c)
        let sheet = NSBezierPath(roundedRect:NSRect(x:231,y:354,width:562,height:292),xRadius:33,yRadius:33)
        paint(sheet,0xffd267,0xfff3bd)
        let face = NSBezierPath(roundedRect:NSRect(x:198,y:261,width:628,height:352),xRadius:52,yRadius:52)
        paint(face,0xffb619,0xffdf59,78)
        let glyph = NSBezierPath()
        glyph.move(to:NSPoint(x:370,y:522))
        glyph.line(to:NSPoint(x:466,y:437))
        glyph.line(to:NSPoint(x:370,y:352))
        glyph.move(to:NSPoint(x:538,y:352))
        glyph.line(to:NSPoint(x:663,y:352))
        glyph.lineWidth = 44; glyph.lineCapStyle = .round; glyph.lineJoinStyle = .round
        color(0x212125).setStroke(); glyph.stroke()
        NSGraphicsContext.restoreGraphicsState()
        let file = "icon_\(point)x\(point)" + (scale == 2 ? "@2x" : "") + ".png"
        try rep.representation(using:.png,properties:[:])!.write(to:output.appendingPathComponent(file))
    }
}
// Modern ICNS representations are PNGs in tagged, big-endian chunks.
func chunk(_ type:String,_ contents:Data) -> Data {
    var bytes = UInt32(contents.count + 8).bigEndian
    var data = Data(type.utf8)
    withUnsafeBytes(of:&bytes) { data.append(contentsOf:$0) }
    data.append(contents)
    return data
}
var contents = Data()
for (point, standard, retina) in [(16,"icp4","ic11"), (32,"icp5","ic12"), (128,"ic07","ic13"), (256,"ic08","ic14"), (512,"ic09","ic10")] {
    for (suffix, tag) in [("",standard),("@2x",retina)] {
        let name = "icon_\(point)x\(point)\(suffix).png"
        contents.append(chunk(tag,try Data(contentsOf:output.appendingPathComponent(name))))
    }
}
if CommandLine.arguments.count > 2 {
    try chunk("icns",contents).write(to:URL(fileURLWithPath:CommandLine.arguments[2]))
}
