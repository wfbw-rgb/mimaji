import AppKit
let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data:nil,width:1024,height:1024,bitsPerComponent:8,bytesPerRow:4096,space:rgb,bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
let gradient = CGGradient(colorSpace:rgb,colorComponents:[0.09,0.30,0.88,1, 0.16,0.56,1,1, 0.56,0.86,1,1],locations:[0,0.62,1],count:3)!
ctx.drawLinearGradient(gradient,start:CGPoint(x:800,y:0),end:CGPoint(x:224,y:1024),options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
ctx.setFillColor(red:1,green:1,blue:1,alpha:0.15)
ctx.fillEllipse(in:CGRect(x:-550,y:490,width:1550,height:1040))
ctx.translateBy(x:512,y:512)
ctx.rotate(by:-0.76)
ctx.setStrokeColor(red:1,green:1,blue:1,alpha:1)
ctx.setLineWidth(100)
ctx.setLineCap(.round)
ctx.strokeEllipse(in:CGRect(x:-167,y:9,width:334,height:334))
ctx.move(to:CGPoint(x:0,y:9))
ctx.addLine(to:CGPoint(x:0,y:-342))
for y in [-298,-169]{
 ctx.move(to:CGPoint(x:0,y:y))
 ctx.addLine(to:CGPoint(x:y == -298 ? 121 : 85,y:y))
}
ctx.strokePath()
let rep=NSBitmapImageRep(cgImage:ctx.makeImage()!)
try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:CommandLine.arguments[1]+"/AppIcon.png"))
