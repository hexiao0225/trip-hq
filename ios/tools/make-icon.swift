// Draws the 1024×1024 app icon (opaque PNG). Run: swift ios/tools/make-icon.swift <out.png>
// A dashed route curving between two stops, ending in a map pin.
import AppKit

let S: CGFloat = 1024
let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
func rgb(_ hex: Int) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
}
func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: Int) {
    ctx.setFillColor(rgb(c)); ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
}
ctx.setFillColor(rgb(0xFBFAF8)); ctx.fill(CGRect(x: 0, y: 0, width: S, height: S))

let route = CGMutablePath()
route.move(to: CGPoint(x: 250, y: 270))
route.addCurve(to: CGPoint(x: 670, y: 395), control1: CGPoint(x: 560, y: 90), control2: CGPoint(x: 760, y: 210))
ctx.setStrokeColor(rgb(0x1C1917)); ctx.setLineWidth(34); ctx.setLineCap(.round); ctx.setLineDash(phase: 0, lengths: [2, 74])
ctx.addPath(route); ctx.strokePath(); ctx.setLineDash(phase: 0, lengths: [])
dot(250, 270, 66, 0x0EA5E9); dot(250, 270, 26, 0xFBFAF8)

// Pin: a circle joined to a point by its tangents.
let c = CGPoint(x: 620, y: 660), r: CGFloat = 190, tip = CGPoint(x: 620, y: 375)
let a = acos(r / (c.y - tip.y))
let pin = CGMutablePath()
pin.move(to: tip)
pin.addArc(center: c, radius: r, startAngle: -.pi / 2 + a, endAngle: -.pi / 2 - a, clockwise: false)
pin.closeSubpath()
ctx.setFillColor(rgb(0xF97316)); ctx.setStrokeColor(rgb(0xF97316)); ctx.setLineWidth(24); ctx.setLineJoin(.round)
ctx.addPath(pin); ctx.drawPath(using: .fillStroke)
dot(c.x, c.y, 78, 0xFBFAF8)

let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
