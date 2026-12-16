import AppKit

extension Canvas {
  // Hit-test the full perimeter. The corresponding handle determines which axes move.
  func resizeHandle(at p: CGPoint) -> CGPoint? {
    let r = selection
    guard !r.isEmpty, r.insetBy(dx: -6, dy: -6).contains(p) else { return nil }
    func axis(_ v: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
      let middle = (low + high) / 2
      let edge = v < middle ? low : high
      return abs(v - edge) <= 6 ? edge : middle
    }
    let h = CGPoint(x: axis(p.x, r.minX, r.maxX), y: axis(p.y, r.minY, r.maxY))
    return h.x == r.midX && h.y == r.midY ? nil : h
  }
  func updatePointer(_ p: CGPoint) {
    guard active else { return }
    if case .resize = drag { return }
    if !bar.isHidden && bar.frame.contains(p) {
      NSCursor.arrow.set()
      return
    }
    if let field, field.frame.contains(p) {
      NSCursor.iBeam.set()
      return
    }
    guard let h = resizeHandle(at: p) else {
      NSCursor.crosshair.set()
      return
    }
    let r = selection
    if #available(macOS 15.0, *) {
      let position: NSCursor.FrameResizePosition
      if h.x == r.midX {
        position = h.y == r.maxY ? .top : .bottom
      } else if h.y == r.midY {
        position = h.x == r.minX ? .left : .right
      } else if h.y == r.maxY {
        position = h.x == r.minX ? .topLeft : .topRight
      } else {
        position = h.x == r.minX ? .bottomLeft : .bottomRight
      }
      NSCursor.frameResize(position: position, directions: .all).set()
    } else if h.x == r.midX {
      NSCursor.resizeUpDown.set()
    } else if h.y == r.midY {
      NSCursor.resizeLeftRight.set()
    } else {
      let symbol =
        (h.x == r.minX) == (h.y == r.maxY)
        ? "arrow.up.left.and.arrow.down.right" : "arrow.up.right.and.arrow.down.left"
      if let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "缩放") {
        NSCursor(image: image, hotSpot: CGPoint(x: image.size.width / 2, y: image.size.height / 2))
          .set()
      } else {
        NSCursor.resizeLeftRight.set()
      }
    }
  }
  var handles: [CGPoint] {
    let r = selection
    return [r.minX, r.midX, r.maxX].flatMap { x in
      [r.minY, r.midY, r.maxY].map { CGPoint(x: x, y: $0) }
    }.enumerated().compactMap { $0.offset == 4 ? nil : $0.element }
  }
  func aligned(_ p: CGPoint) -> CGPoint {
    CGPoint(
      x: min(bounds.width, max(0, (p.x * scale).rounded() / scale)),
      y: min(bounds.height, max(0, (p.y * scale).rounded() / scale)))
  }
  func shift(_ dx: CGFloat, _ dy: CGFloat) {
    if let i = chosen, marks.indices.contains(i) {
      var x = dx
      var y = dy
      if marks[i].tool == .text {
        let r = marks[i].rect
        x = min(selection.maxX - r.maxX, max(selection.minX - r.minX, dx))
        y = min(selection.maxY - r.maxY, max(selection.minY - r.minY, dy))
      }
      marks[i].points = marks[i].points.map { CGPoint(x: $0.x + x, y: $0.y + y) }
    } else {
      let x = min(bounds.width - selection.maxX, max(-selection.minX, dx))
      let y = min(bounds.height - selection.maxY, max(-selection.minY, dy))
      selection = selection.offsetBy(dx: x, dy: y)
      for i in marks.indices {
        marks[i].points = marks[i].points.map { CGPoint(x: $0.x + x, y: $0.y + y) }
      }
    }
    needsDisplay = true
  }
}
