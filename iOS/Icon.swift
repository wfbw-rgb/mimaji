import AppKit
for (name,n) in [("Icon60@2x",120),("Icon60@3x",180),("Icon76@2x",152)] {
 let image=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:3,hasAlpha:false,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
 NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:image)
 let rect=NSRect(x:0,y:0,width:n,height:n)
 NSGradient(starting:.systemBlue,ending:.systemTeal)!.draw(in:rect,angle:75)
 let symbol=NSImage(systemSymbolName:"key.fill",accessibilityDescription:nil)!
 let area=rect.insetBy(dx:CGFloat(n)*0.21,dy:CGFloat(n)*0.21)
 let mask=NSImage(size:area.size)
 mask.lockFocus()
 let target=NSRect(origin:.zero,size:area.size)
 symbol.draw(in:target)
 NSColor.white.setFill()
 target.fill(using:.sourceAtop)
 mask.unlockFocus()
 mask.draw(in:area)
 try image.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:CommandLine.arguments[1]+"/"+name+".png"))
}
