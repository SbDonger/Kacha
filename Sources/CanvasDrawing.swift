import AppKit

extension Canvas {
  func drawCanvas() {
    source.draw(in: bounds)
    let r = selection.isEmpty ? highlight : selection
    NSColor.black.withAlphaComponent(0.44).setFill()
    let mask = NSBezierPath(rect: bounds)
    if !r.isEmpty { mask.append(NSBezierPath(rect: r)) }
    mask.windingRule = .evenOdd
    mask.fill()
    if !r.isEmpty {
      NSGraphicsContext.saveGraphicsState()
      r.clip()
      for m in marks { m.draw(source) }
      if let f = field {
        let guide = NSBezierPath(
          roundedRect: f.frame.insetBy(dx: -4, dy: -2), xRadius: 4, yRadius: 4)
        NSColor.white.withAlphaComponent(0.75).setStroke()
        guide.lineWidth = 2
        guide.stroke()
        NSColor.systemTeal.withAlphaComponent(0.8).setStroke()
        guide.lineWidth = 1
        guide.stroke()
      }
      if let i = chosen, i < marks.count {
        NSColor.systemCyan.setStroke()
        NSBezierPath(rect: marks[i].rect.insetBy(dx: -4, dy: -4)).stroke()
      }
      NSGraphicsContext.restoreGraphicsState()
      NSColor.systemCyan.set()
      NSBezierPath(rect: r).stroke()
      if !selection.isEmpty {
        for h in handles {
          NSBezierPath(ovalIn: CGRect(x: h.x - 3, y: h.y - 3, width: 6, height: 6)).fill()
        }
      }
      let tag = CGRect(
        x: min(r.minX, bounds.width - 122), y: max(0, min(bounds.height - 24, r.maxY + 3)),
        width: 122, height: 23)
      badge("\(Int((r.width*scale).rounded())) × \(Int((r.height*scale).rounded()))", tag)
    }
    let showGlass: Bool
    switch drag {
    case .select, .resize: showGlass = true
    default: showGlass = selection.isEmpty
    }
    if showGlass && bounds.contains(point) && prefs.bool(forKey: "glass")
      && active && field == nil
    {
      glass()
    }
    if let notice {
      let width = min(
        bounds.width - 16,
        ceil(
          (notice as NSString).size(withAttributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .medium)
          ]).width) + 24)
      let y = bar.frame.maxY > bounds.maxY - 90 ? 24 : bounds.height - 80
      badge(notice, CGRect(x: (bounds.width - width) / 2, y: y, width: width, height: 26))
    }
  }
  func badge(_ text: String, _ r: CGRect) {
    NSColor(white: 0.06, alpha: 0.92).setFill()
    NSBezierPath(roundedRect: r, xRadius: 5, yRadius: 5).fill()
    (text as NSString).draw(
      at: CGPoint(x: r.minX + 7, y: r.minY + 4),
      withAttributes: [
        .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .medium),
        .foregroundColor: NSColor.white,
      ])
  }
  func glass() {
    let x = min(raw.width - 1, max(0, Int(point.x * scale)))
    let y = min(raw.height - 1, max(0, Int((bounds.height - point.y) * scale)))
    guard let pix = raw.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)),
      let c = NSBitmapImageRep(cgImage: pix).colorAt(x: 0, y: 0)?.usingColorSpace(.sRGB)
    else { return }
    let rgb = [c.redComponent, c.greenComponent, c.blueComponent].map { Int(($0 * 255).rounded()) }
    let anchor = CGPoint(
      x: point.x + 200 < bounds.width ? point.x + 20 : point.x - 196,
      y: point.y > 180 ? point.y - 176 : point.y + 20)
    badge(
      String(
        format: "X %d  Y %d\nRGB %d %d %d\n#%02X%02X%02X", x, y, rgb[0], rgb[1], rgb[2], rgb[0],
        rgb[1], rgb[2]), CGRect(origin: anchor, size: .init(width: 176, height: 158)))
    let dest = CGRect(x: anchor.x + 4, y: anchor.y + 50, width: 168, height: 104)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current?.imageInterpolation = .none
    source.draw(
      in: dest,
      from: CGRect(
        x: CGFloat(x - 10) / scale, y: bounds.height - CGFloat(y + 7) / scale, width: 21 / scale,
        height: 13 / scale), operation: .sourceOver, fraction: 1)
    NSColor.systemCyan.setStroke()
    NSBezierPath(rect: CGRect(x: dest.midX - 4, y: dest.midY - 4, width: 8, height: 8)).stroke()
    NSGraphicsContext.restoreGraphicsState()
  }
  func render() -> CGImage {
    let r = selection
    return bitmap(
      max(1, Int((r.width * scale).rounded())), max(1, Int((r.height * scale).rounded()))
    ) {
      let c = NSGraphicsContext.current!.cgContext
      c.scaleBy(x: scale, y: scale)
      c.translateBy(x: -r.minX, y: -r.minY)
      source.draw(in: bounds)
      for m in marks { m.draw(source) }
    }
  }
}
