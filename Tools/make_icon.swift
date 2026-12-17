// 雪の結晶のアプリアイコン (1024x1024 PNG) を描く。
// 使い方: swift Tools/make_icon.swift <出力先.png>
import AppKit

let size: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

// 背景：上は白、下はほんのり青い雪の日の空
let space = CGColorSpaceCreateDeviceRGB()
let bg = CGGradient(colorsSpace: space, colors: [
    CGColor(red: 1.00, green: 1.00, blue: 1.00, alpha: 1),
    CGColor(red: 0.86, green: 0.90, blue: 0.96, alpha: 1),
] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: size), end: CGPoint(x: 0, y: 0), options: [])

// 小さな雪の粒
var seed: UInt64 = 7
func rnd() -> CGFloat {
    seed = seed &* 6364136223846793005 &+ 1442695040888963407
    return CGFloat(seed >> 33) / CGFloat(UInt32.max >> 1)
}
ctx.setFillColor(CGColor(red: 0.62, green: 0.68, blue: 0.78, alpha: 0.35))
for _ in 0..<26 {
    let x = rnd() * size, y = rnd() * size
    let dx = x - size / 2, dy = y - size / 2
    if dx * dx + dy * dy < 400 * 400 { continue } // 結晶にかぶらないように
    let r = 6 + rnd() * 10
    ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
}

// 雪の結晶：6本の腕、それぞれに枝
let c = CGPoint(x: size / 2, y: size / 2)
let R: CGFloat = 340
let color = CGColor(red: 0.40, green: 0.50, blue: 0.66, alpha: 1)

func strokeArms(width: CGFloat, color: CGColor) {
    ctx.setStrokeColor(color)
    ctx.setLineWidth(width)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    for i in 0..<6 {
        let a = CGFloat(i) * .pi / 3 + .pi / 2
        func p(_ d: CGFloat, _ ang: CGFloat) -> CGPoint {
            CGPoint(x: c.x + cos(ang) * d, y: c.y + sin(ang) * d)
        }
        ctx.move(to: c)
        ctx.addLine(to: p(R, a))
        // 枝：根元からの位置と長さ
        for (at, len) in [(0.42, 0.20), (0.64, 0.20), (0.84, 0.12)] as [(CGFloat, CGFloat)] {
            let base = p(R * at, a)
            for side in [-1.0, 1.0] as [CGFloat] {
                let ba = a + side * .pi / 3
                ctx.move(to: base)
                ctx.addLine(to: CGPoint(x: base.x + cos(ba) * R * len, y: base.y + sin(ba) * R * len))
            }
        }
    }
    ctx.strokePath()
}

// 薄い影 → 本体 → 中心の六角形
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24,
              color: CGColor(red: 0.25, green: 0.33, blue: 0.48, alpha: 0.25))
strokeArms(width: 34, color: color)
ctx.restoreGState()

let hex = CGMutablePath()
for i in 0..<6 {
    let a = CGFloat(i) * .pi / 3 + .pi / 2
    let pt = CGPoint(x: c.x + cos(a) * 62, y: c.y + sin(a) * 62)
    i == 0 ? hex.move(to: pt) : hex.addLine(to: pt)
}
hex.closeSubpath()
ctx.addPath(hex)
ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
ctx.fillPath()
ctx.addPath(hex)
ctx.setStrokeColor(color)
ctx.setLineWidth(22)
ctx.setLineJoin(.round)
ctx.strokePath()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
