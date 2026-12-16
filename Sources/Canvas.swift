import AppKit

final class Canvas: NSView {
  let source: NSImage, raw: CGImage, frames: [CGRect], scale: CGFloat
  var selection = CGRect.zero, highlight = CGRect.zero
  var point = CGPoint(x: -1, y: -1), start = CGPoint.zero, original = CGRect.zero
  var tool = Tool.move
  enum Drag {
    case none, select, resize, move
    case mark(Int)
    case draw
  }
  var drag = Drag.none
  var resizeOffset = CGPoint.zero
  var marks = [Mark](), past = [[Mark]](), future = [[Mark]](), chosen: Int?
  var field: AnnotationEditor?
  let bar = NSView()
  var tracking: NSTrackingArea?
  init(_ image: CGImage, _ size: CGSize, _ windows: [CGRect]) {
    raw = image
    source = NSImage(cgImage: image, size: size)
    frames = windows
    scale = CGFloat(image.width) / size.width
    super.init(frame: CGRect(origin: .zero, size: size))
    bar.wantsLayer = true
    bar.layer?.backgroundColor = NSColor(white: 0.11, alpha: 0.98).cgColor
    bar.layer?.cornerRadius = 10
    bar.appearance = NSAppearance(named: .darkAqua)
    addSubview(bar)
    bar.isHidden = true
  }
  required init?(coder: NSCoder) { fatalError() }
  override var acceptsFirstResponder: Bool { true }
  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    if let t = tracking { removeTrackingArea(t) }
    let t = NSTrackingArea(
      rect: bounds,
      options: [.activeAlways, .mouseMoved, .cursorUpdate, .mouseEnteredAndExited, .inVisibleRect],
      owner: self, userInfo: nil)
    addTrackingArea(t)
    tracking = t
  }
  var active: Bool {
    !app.overlays.contains { w in
      guard let c = w.contentView as? Canvas else { return false }
      return c !== self && !c.selection.isEmpty
    }
  }
  func hover(_ p: CGPoint) {
    guard active else { return }
    point = p
    if selection.isEmpty {
      highlight =
        prefs.bool(forKey: "snap")
        ? (frames.first { $0.contains(p) }?.intersection(bounds) ?? .zero) : .zero
    }
    needsDisplay = true
  }
  override func mouseEntered(with e: NSEvent) {
    if active {
      window?.makeKey()
      hover(e.locationInWindow)
      updatePointer(e.locationInWindow)
    }
  }
  override func mouseExited(with e: NSEvent) {
    highlight = .zero
    point = .init(x: -1, y: -1)
    needsDisplay = true
  }
  override func mouseMoved(with e: NSEvent) {
    hover(e.locationInWindow)
    updatePointer(e.locationInWindow)
  }
  override func cursorUpdate(with event: NSEvent) { updatePointer(event.locationInWindow) }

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
  override func draw(_ dirtyRect: NSRect) {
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
  func checkpoint() {
    past.append(marks)
    if past.count > 100 { past.removeFirst() }
    future = []
  }
  func history(_ redo: Bool) {
    chosen = nil
    if redo {
      if let m = future.popLast() {
        past.append(marks)
        marks = m
      }
    } else if let m = past.popLast() {
      future.append(marks)
      marks = m
    }
    needsDisplay = true
  }
  func aligned(_ p: CGPoint) -> CGPoint {
    CGPoint(
      x: min(bounds.width, max(0, (p.x * scale).rounded() / scale)),
      y: min(bounds.height, max(0, (p.y * scale).rounded() / scale)))
  }
  func shift(_ dx: CGFloat, _ dy: CGFloat) {
    if let i = chosen {
      marks[i].points = marks[i].points.map { CGPoint(x: $0.x + dx, y: $0.y + dy) }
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
  override func mouseDown(with e: NSEvent) {
    guard active else { return }
    finishText()
    window?.makeKey()
    window?.makeFirstResponder(self)
    start = aligned(e.locationInWindow)
    point = start
    original = selection
    chosen = nil
    drag = .none
    if selection.isEmpty {
      hover(start)
      drag = .select
      return
    }
    if e.clickCount == 2 && selection.contains(start) {
      output(14)
      return
    }
    if let h = resizeHandle(at: e.locationInWindow) {
      updatePointer(e.locationInWindow)
      resizeOffset = CGPoint(x: h.x - start.x, y: h.y - start.y)
      start = h
      drag = .resize
    } else if selection.contains(start) {
      if tool == .move {
        if let i = marks.lastIndex(where: { $0.hits(start) }) {
          chosen = i
          drag = .mark(i)
          checkpoint()
        } else {
          drag = .move
        }
      } else if tool == .text {
        let f = AnnotationEditor(at: start, in: selection)
        field = f
        addSubview(f)
        needsDisplay = true
        window?.makeFirstResponder(f)
        return
      } else {
        checkpoint()
        var m = Mark(tool: tool, points: [start, start])
        if tool == .number {
          m.text = String(
            (marks.compactMap { $0.tool == .number ? Int($0.text) : nil }.max() ?? 0) + 1)
        }
        marks.append(m)
        drag = .draw
      }
    } else {
      return
    }
    if case .draw = drag, tool == .number {
      needsDisplay = true
      return
    }
    bar.isHidden = true
    needsDisplay = true
  }
  @objc func finishText() {
    guard let f = field else { return }
    field = nil
    if !f.string.isEmpty {
      checkpoint()
      var m = f.style
      m.points = [f.frame.origin]
      m.text = f.string
      marks.append(m)
    }
    f.removeFromSuperview()
    window?.makeFirstResponder(self)
    needsDisplay = true
  }
  override func mouseDragged(with e: NSEvent) {
    let p = aligned(e.locationInWindow)
    point = p
    switch drag {
    case .select:
      selection = region(start, p)
      highlight = .zero
    case .move, .mark:
      shift(p.x - start.x, p.y - start.y)
      start = p
    case .resize:
      let p = aligned(CGPoint(x: p.x + resizeOffset.x, y: p.y + resizeOffset.y))
      let r = original
      let a = CGPoint(
        x: start.x == r.minX ? min(p.x, r.maxX - 1 / scale) : r.minX,
        y: start.y == r.minY ? min(p.y, r.maxY - 1 / scale) : r.minY)
      let b = CGPoint(
        x: start.x == r.maxX ? max(p.x, r.minX + 1 / scale) : r.maxX,
        y: start.y == r.maxY ? max(p.y, r.minY + 1 / scale) : r.maxY)
      selection = region(a, b)
    case .draw:
      let q = CGPoint(
        x: min(selection.maxX, max(p.x, selection.minX)),
        y: min(selection.maxY, max(p.y, selection.minY)))
      if tool == .pen {
        marks[marks.count - 1].points.append(q)
      } else if tool != .number {
        marks[marks.count - 1].points[1] = q
      }
    case .none: return
    }
    needsDisplay = true
  }
  override func mouseUp(with e: NSEvent) {
    guard active else { return }
    if case .draw = drag, tool == .number {
      drag = .none
      updatePointer(e.locationInWindow)
      return
    }
    if case .select = drag, selection.isEmpty { selection = highlight }
    drag = .none
    toolbar()
    updatePointer(e.locationInWindow)
  }
  override func rightMouseDown(with e: NSEvent) {
    if let f = field {
      field = nil
      f.removeFromSuperview()
      needsDisplay = true
      window?.makeFirstResponder(self)
    } else if !past.isEmpty {
      history(false)
    } else if !selection.isEmpty {
      selection = .zero
      chosen = nil
      marks = []
      future = []
      tool = .move
      hover(e.locationInWindow)
    } else {
      app.dismiss()
      return
    }
    toolbar()
  }
  override func performKeyEquivalent(with e: NSEvent) -> Bool {
    if field == nil && e.modifierFlags.contains(.command)
      && ["a", "s", "z", "c"].contains(e.charactersIgnoringModifiers?.lowercased() ?? "")
    {
      keyDown(with: e)
      return true
    }
    return super.performKeyEquivalent(with: e)
  }
  override func keyDown(with e: NSEvent) {
    if e.keyCode == 53 {
      app.dismiss()
      return
    }
    if field != nil {
      super.keyDown(with: e)
      return
    }
    let key = e.charactersIgnoringModifiers?.lowercased()
    if e.modifierFlags.contains(.command) {
      switch key {
      case "a":
        selection = bounds
        toolbar()
      case "s": output(12)
      case "c": output(14)
      case "z": history(e.modifierFlags.contains(.shift))
      default: super.keyDown(with: e)
      }
      return
    }
    guard !selection.isEmpty else { return }
    switch e.keyCode {
    case 36, 76: output(14)
    case 51, 117:
      if let i = chosen {
        checkpoint()
        marks.remove(at: i)
        chosen = nil
        needsDisplay = true
      }
    case 123...126:
      if chosen != nil { checkpoint() }
      let step = 1 / scale
      shift(
        e.keyCode == 123 ? -step : e.keyCode == 124 ? step : 0,
        e.keyCode == 125 ? -step : e.keyCode == 126 ? step : 0)
      toolbar()
    default: if key == "p" { output(9) } else if key == "o" { output(8) }
    }
  }
  func output(_ tag: Int) {
    guard !selection.isEmpty else { return }
    finishText()
    let image = render()
    let r = selection.offsetBy(dx: window?.frame.minX ?? 0, dy: window?.frame.minY ?? 0)
    app.dismiss()
    switch tag {
    case 8: recognize(image)
    case 9:
      let p = Pin(image, r)
      app.pins.append(p)
      p.orderFrontRegardless()
    case 12: save(image)
    default: copyImage(image)
    }
  }
  func toolbar() {
    needsDisplay = true
    bar.isHidden = selection.isEmpty
    guard !selection.isEmpty else { return }
    bar.subviews = []
    let extra = tool != .move
    let w: CGFloat = 518
    let h: CGFloat = extra ? 82 : 42
    let r = selection
    let y =
      r.minY >= h + 8 ? r.minY - h - 8 : r.maxY + h + 8 <= bounds.height ? r.maxY + 8 : r.minY + 8
    bar.frame = CGRect(
      x: max(0, min(bounds.width - w, r.maxX - w)), y: min(bounds.height - h, y), width: w,
      height: h)
    let icons = [
      "cursorarrow", "rectangle", "circle", "arrow.up.right", "pencil", "textformat",
      "squareshape.split.3x3", "1.circle", "text.viewfinder", "pin", "arrow.uturn.backward",
      "arrow.uturn.forward", "square.and.arrow.down", "xmark", "checkmark",
    ]
    let names = [
      "移动或选择标注", "矩形", "椭圆", "箭头", "画笔", "文字", "马赛克", "编号", "识别文字 O", "贴图 P", "撤销", "重做", "保存",
      "取消", "复制",
    ]
    for (i, s) in icons.enumerated() {
      let b = NSButton(
        image: NSImage(systemSymbolName: s, accessibilityDescription: names[i]) ?? NSImage(),
        target: self, action: #selector(action(_:)))
      b.frame = CGRect(x: 5 + i * 34, y: Int(h) - 38, width: 32, height: 32)
      b.tag = i
      b.toolTip = names[i]
      b.isBordered = false
      b.contentTintColor =
        i == tool.rawValue ? .systemCyan : i == 14 ? .systemGreen : i == 13 ? .systemRed : .white
      bar.addSubview(b)
    }
    if extra {
      for (i, c) in palette.enumerated() {
        let b = NSButton(title: "", target: self, action: #selector(action(_:)))
        b.tag = 20 + i
        b.isBordered = false
        b.frame = CGRect(x: 12 + i * 31, y: 10, width: 20, height: 20)
        b.wantsLayer = true
        b.layer?.cornerRadius = 10
        b.layer?.backgroundColor = c.cgColor
        b.layer?.borderColor = NSColor.systemCyan.cgColor
        b.layer?.borderWidth = i == prefs.integer(forKey: "color") ? 3 : 0
        bar.addSubview(b)
      }
      let font = tool == .text || tool == .number
      let values = font ? [14, 20, 28, 40] : [1, 3, 6]
      for (i, v) in values.enumerated() {
        let b = NSButton(
          title: font ? "\(v) pt" : ["细", "中", "粗"][i], target: self, action: #selector(action(_:)))
        b.tag = 100 + v
        b.frame = CGRect(x: 262 + i * 62, y: 5, width: 61, height: 30)
        b.isBordered = false
        b.contentTintColor =
          v == prefs.integer(forKey: font ? "font" : "width") ? .systemCyan : .white
        bar.addSubview(b)
      }
    }
  }
  @objc func action(_ b: NSButton) {
    let t = b.tag
    finishText()
    switch t {
    case 0...7:
      tool = Tool(rawValue: t)!
      chosen = nil
    case 10, 11: history(t == 11)
    case 13:
      app.dismiss()
      return
    case 20...27: prefs.set(t - 20, forKey: "color")
    case 100...: prefs.set(t - 100, forKey: tool == .text || tool == .number ? "font" : "width")
    default:
      output(t)
      return
    }
    toolbar()
    window?.makeFirstResponder(self)
  }
}
