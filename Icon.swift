import AppKit

let folder = "build/Kacha.iconset"
try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
for n in [16, 32, 128, 256, 512] {
  for s in [1, 2] {
    let size = n * s
    let rep = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
      bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let c = NSGraphicsContext.current!.cgContext
    c.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    let base = NSBezierPath(
      roundedRect: NSRect(x: 52, y: 52, width: 920, height: 920), xRadius: 210, yRadius: 210)
    NSGradient(colors: [
      NSColor(srgbRed: 0.11, green: 0.82, blue: 1, alpha: 1),
      NSColor(srgbRed: 0.04, green: 0.38, blue: 0.98, alpha: 1),
      NSColor(srgbRed: 0.20, green: 0.12, blue: 0.82, alpha: 1),
    ])!.draw(in: base, angle: -65)
    c.translateBy(x: 512, y: 512)
    NSColor.white.set()
    for _ in 0..<4 {
      let p = NSBezierPath()
      p.move(to: .init(x: -120, y: 283))
      p.line(to: .init(x: -186, y: 283))
      p.curve(
        to: .init(x: -283, y: 186), controlPoint1: .init(x: -242, y: 283),
        controlPoint2: .init(x: -283, y: 242))
      p.line(to: .init(x: -283, y: 120))
      p.lineWidth = 70
      p.lineCapStyle = .round
      p.stroke()
      c.rotate(by: .pi / 2)
    }
    NSBezierPath(ovalIn: .init(x: -142, y: -142, width: 284, height: 284)).fill()
    NSColor(srgbRed: 1, green: 0.8, blue: 0.19, alpha: 1).set()
    NSBezierPath(ovalIn: .init(x: 135, y: 135, width: 82, height: 82)).fill()
    NSGraphicsContext.restoreGraphicsState()
    try rep.representation(using: .png, properties: [:])!.write(
      to: URL(fileURLWithPath: "\(folder)/icon_\(n)x\(n)\(s==1 ? "" : "@2x").png"))
  }
}
