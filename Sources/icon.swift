// Genera el ícono de Prisma (1024x1024 PNG)
import Cocoa

let size = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

// Fondo redondeado estilo macOS
let inset: CGFloat = 100
let rect = CGRect(x: inset, y: inset, width: 1024 - inset * 2, height: 1024 - inset * 2)
let bgPath = CGPath(roundedRect: rect, cornerWidth: 185, cornerHeight: 185, transform: nil)
ctx.addPath(bgPath)
ctx.clip()
let cs = CGColorSpaceCreateDeviceRGB()
let grad = CGGradient(colorsSpace: cs, colors: [
    CGColor(red: 0.16, green: 0.06, blue: 0.32, alpha: 1),
    CGColor(red: 0.03, green: 0.01, blue: 0.07, alpha: 1),
] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(grad, startCenter: CGPoint(x: 512, y: 560), startRadius: 0,
                       endCenter: CGPoint(x: 512, y: 512), endRadius: 560, options: .drawsAfterEndLocation)

// Grilla
ctx.setStrokeColor(CGColor(red: 0.35, green: 0.22, blue: 0.75, alpha: 0.25))
ctx.setLineWidth(3)
for i in stride(from: 100, through: 924, by: 64) {
    ctx.move(to: CGPoint(x: CGFloat(i), y: 100)); ctx.addLine(to: CGPoint(x: CGFloat(i), y: 924))
    ctx.move(to: CGPoint(x: 100, y: CGFloat(i))); ctx.addLine(to: CGPoint(x: 924, y: CGFloat(i)))
}
ctx.strokePath()

func tri(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> CGPath {
    let p = CGMutablePath()
    for i in 0..<3 {
        let a = CGFloat.pi / 2 + CGFloat(i) * 2 * .pi / 3
        let pt = CGPoint(x: cx + cos(a) * r, y: cy + sin(a) * r)
        if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
    }
    p.closeSubpath()
    return p
}

// Prisma con aberración cromática y brillo
ctx.setLineJoin(.round)
let layers: [(CGFloat, CGColor)] = [
    (-14, CGColor(red: 1, green: 0.24, blue: 0.55, alpha: 0.9)),
    (14, CGColor(red: 0.24, green: 0.95, blue: 1, alpha: 0.9)),
    (0, CGColor(red: 1, green: 1, blue: 1, alpha: 1)),
]
ctx.setBlendMode(.screen)
for (dx, col) in layers {
    ctx.setShadow(offset: .zero, blur: 40, color: col)
    ctx.setStrokeColor(col)
    ctx.setLineWidth(34)
    ctx.addPath(tri(512 + dx, 490, 270))
    ctx.strokePath()
}
// Núcleo
ctx.setShadow(offset: .zero, blur: 60, color: CGColor(red: 0.24, green: 0.95, blue: 1, alpha: 1))
ctx.setFillColor(CGColor(red: 0.85, green: 1, blue: 1, alpha: 1))
ctx.fillEllipse(in: CGRect(x: 512 - 58, y: 470 - 58, width: 116, height: 116))

NSGraphicsContext.restoreGraphicsState()
let data = rep.representation(using: .png, properties: [:])!
try! data.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
