import AppKit

func region(_ a: CGPoint, _ b: CGPoint) -> CGRect {
  CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(b.x - a.x), height: abs(b.y - a.y))
}
func bitmap(_ w: Int, _ h: Int, _ draw: () -> Void) -> CGImage {
  let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
  draw()
  NSGraphicsContext.restoreGraphicsState()
  return rep.cgImage!
}
enum Tool: Int, CaseIterable { case move, box, oval, arrow, pen, text, mosaic, number }
struct Mark: Equatable {
  var tool: Tool
  var points: [CGPoint]
  var color = palette[prefs.integer(forKey: "color")]
  var width = CGFloat(prefs.integer(forKey: "width"))
  var size = CGFloat(prefs.integer(forKey: "font"))
  var text = ""
  var textLayout: AnnotationLayout?
  var attributes: [NSAttributedString.Key: Any] {
    [.font: NSFont.systemFont(ofSize: size, weight: .medium), .foregroundColor: color]
  }
  var rect: CGRect {
    let a = points[0]
    switch tool {
    case .text:
      return CGRect(
        origin: a, size: textLayout?.size ?? (text as NSString).size(withAttributes: attributes))
    case .number:
      return CGRect(
        x: a.x - size * 0.72, y: a.y - size * 0.72, width: size * 1.44, height: size * 1.44)
    default:
      return points.dropFirst().reduce(CGRect(origin: a, size: .zero)) {
        $0.union(CGRect(origin: $1, size: .zero))
      }
    }
  }
  func hits(_ p: CGPoint) -> Bool {
    let r = rect
    let d = width + 5
    guard r.insetBy(dx: -d, dy: -d).contains(p) else { return false }
    if tool == .box || tool == .oval {
      let outer = r.insetBy(dx: -d, dy: -d)
      let inner = r.insetBy(dx: d, dy: d)
      if tool == .box { return inner.isEmpty || !inner.contains(p) }
      return NSBezierPath(ovalIn: outer).contains(p)
        && (inner.isEmpty || !NSBezierPath(ovalIn: inner).contains(p))
    }
    if tool == .arrow || tool == .pen {
      let path = CGMutablePath()
      path.addLines(between: points)
      return path.copy(strokingWithWidth: d * 2, lineCap: .round, lineJoin: .round, miterLimit: 1)
        .contains(p)
    }
    return true
  }
  func draw(_ source: NSImage) {
    let r = rect
    let a = points[0]
    let b = points.last!
    var path = NSBezierPath()
    color.set()
    switch tool {
    case .box: path = NSBezierPath(rect: r)
    case .oval: path = NSBezierPath(ovalIn: r)
    case .arrow:
      let angle = atan2(b.y - a.y, b.x - a.x)
      path.move(to: a)
      path.line(to: b)
      for t in [angle - 0.5, angle + 0.5] {
        path.move(to: b)
        path.line(
          to: CGPoint(x: b.x - cos(t) * (10 + width * 2), y: b.y - sin(t) * (10 + width * 2)))
      }
    case .pen:
      path.move(to: a)
      for p in points.dropFirst() { path.line(to: p) }
    case .text:
      if let textLayout {
        textLayout.draw(at: a)
      } else {
        (text as NSString).draw(at: a, withAttributes: attributes)
      }
      return
    case .number:
      NSBezierPath(ovalIn: r).fill()
      var attrs = attributes
      attrs[.foregroundColor] =
        color.isEqual(NSColor.white) || color.isEqual(NSColor.systemYellow)
        ? NSColor.black : NSColor.white
      let s = (text as NSString).size(withAttributes: attrs)
      (text as NSString).draw(
        at: .init(x: a.x - s.width / 2, y: a.y - s.height / 2), withAttributes: attrs)
      return
    case .mosaic:
      guard !r.isEmpty else { return }
      let block = width * 3 + 6
      let small = bitmap(max(1, Int(r.width / block)), max(1, Int(r.height / block))) {
        NSGraphicsContext.current?.imageInterpolation = .high
        source.draw(
          in: CGRect(
            x: 0, y: 0, width: max(1, Int(r.width / block)), height: max(1, Int(r.height / block))),
          from: r, operation: .copy, fraction: 1)
      }
      NSGraphicsContext.saveGraphicsState()
      NSGraphicsContext.current?.imageInterpolation = .none
      NSImage(cgImage: small, size: r.size).draw(in: r)
      NSGraphicsContext.restoreGraphicsState()
      return
    case .move: return
    }
    path.lineWidth = width
    path.lineCapStyle = .round
    path.lineJoinStyle = .round
    path.stroke()
  }
}
