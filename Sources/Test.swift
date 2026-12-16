#if TESTING
  import AppKit
  func test() {
    let image = bitmap(1600, 1000) {
      NSColor.white.set()
      CGRect(x: 0, y: 0, width: 1600, height: 1000).fill()
      NSColor.red.set()
      CGRect(x: 0, y: 0, width: 100, height: 100).fill()
      ("咔嚓 中文识别 Kacha 2026" as NSString).draw(
        at: CGPoint(x: 200, y: 450),
        withAttributes: [.font: NSFont.systemFont(ofSize: 80), .foregroundColor: NSColor.black])
    }
    let c = Canvas(
      image, CGSize(width: 800, height: 500), [CGRect(x: 20, y: 30, width: 500, height: 200)])
    c.hover(CGPoint(x: 50, y: 60))
    precondition(c.highlight.width == 500)
    let window = FloatingWindow(
      contentRect: c.bounds, styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = c
    func event(_ type: NSEvent.EventType, _ x: Int, _ y: Int) -> NSEvent {
      NSEvent.mouseEvent(
        with: type, location: CGPoint(x: x, y: y), modifierFlags: [], timestamp: 0,
        windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
    }
    c.mouseDown(with: event(.leftMouseDown, 0, 0))
    c.mouseDragged(with: event(.leftMouseDragged, 200, 100))
    c.mouseUp(with: event(.leftMouseUp, 200, 100))
    precondition(c.selection == CGRect(x: 0, y: 0, width: 200, height: 100))
    c.mouseDown(with: event(.leftMouseDown, 200, 100))
    c.mouseDragged(with: event(.leftMouseDragged, 210, 150))
    c.mouseUp(with: event(.leftMouseUp, 210, 150))
    precondition(c.selection.width == 210 && c.selection.height == 150)
    c.selection = CGRect(x: 0, y: 0, width: 200, height: 100)
    let crop = c.render()
    precondition(crop.width == 400 && crop.height == 200)
    let rep = NSBitmapImageRep(cgImage: crop)
    precondition(
      rep.colorAt(x: 30, y: 170)!.greenComponent < 0.1
        && rep.colorAt(x: 30, y: 10)!.greenComponent > 0.9)
    print("PASS: window, 2x crop, orientation")
    c.selection = c.bounds
    for t in Tool.allCases {
      c.tool = t
      c.toolbar()
      precondition(c.bar.subviews.count >= 15)
      if t == .move { continue }
      c.checkpoint()
      var m = Mark(
        tool: t,
        points: [CGPoint(x: t.rawValue * 80, y: 120), CGPoint(x: t.rawValue * 80 + 60, y: 190)])
      m.text = "1"
      precondition(m.hits(m.points[0]) || t == .oval)
      c.marks.append(m)
    }
    c.history(false)
    precondition(c.marks.count == 6)
    c.history(true)
    precondition(c.marks.count == 7)
    c.selection = CGRect(x: 40, y: 105, width: 700, height: 300)
    c.toolbar()
    window.displayIfNeeded()
    let preview = c.bitmapImageRepForCachingDisplay(in: c.bounds)!
    c.cacheDisplay(in: c.bounds, to: preview)
    try! preview.representation(using: .png, properties: [:])!.write(
      to: URL(fileURLWithPath: "build/Preview.png"))
    c.selection = c.bounds
    let marked = c.render()
    precondition(encoded(marked, false) != encoded(image, false))
    c.shift(1, 0)
    c.selection = CGRect(x: 10, y: 30, width: 100, height: 90)
    c.shift(0.5, 0)
    precondition(c.selection.minX == 10.5)
    print("PASS: toolbar, annotations, undo/redo, pixel nudge")
    let check = Canvas(image, CGSize(width: 800, height: 500), [])
    check.selection = check.bounds
    check.tool = .mosaic
    check.mouseDown(with: event(.leftMouseDown, 80, 200))
    check.mouseDragged(with: event(.leftMouseDragged, 650, 300))
    check.mouseUp(with: event(.leftMouseUp, 650, 300))
    let masked = check.render()
    precondition(encoded(masked, false) != encoded(image, false))
    let outside = CGRect(x: 0, y: 0, width: 1600, height: 300)
    precondition(
      encoded(masked.cropping(to: outside)!, false)
        == encoded(
          check.source.cgImage(forProposedRect: nil, context: nil, hints: nil)!.cropping(
            to: outside)!, false))
    check.tool = .move
    check.mouseDown(with: event(.leftMouseDown, 140, 240))
    check.mouseDragged(with: event(.leftMouseDragged, 150, 250))
    check.mouseUp(with: event(.leftMouseUp, 150, 250))
    precondition(check.marks[0].rect.minX == 90)
    check.history(false)
    precondition(check.marks[0].rect.minX == 80)
    check.tool = .text
    check.mouseDown(with: event(.leftMouseDown, 140, 240))
    check.field?.stringValue = "OP123"
    check.finishText()
    precondition(check.marks.last?.text == "OP123")
    print("PASS: mosaic confinement, move, undo, text entry")
    let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    do {
      try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
      let now = Date()
      for jpg in [false, false, true] {
        let url = try writeImage(marked, temp, jpg, now)
        precondition(NSBitmapImageRep(data: try! Data(contentsOf: url))?.pixelsWide == 1600)
      }
      let files = try FileManager.default.contentsOfDirectory(atPath: temp.path)
      precondition(files.count == 3)
      for f in files { try FileManager.default.removeItem(at: temp.appendingPathComponent(f)) }
      try FileManager.default.removeItem(at: temp)
      print("PASS: PNG, JPEG, unique files")
      let pin = Pin(marked, c.selection)
      app.pins.append(pin)
      pin.removePin()
      precondition(app.pins.isEmpty)
      let settings = Settings()
      settings.present()
      settings.w.close()
      print("PASS: pin lifecycle and settings")
      let s = try readText(image)
      print("Vision:", s)
      precondition(s.contains("2026") && s.contains("中文"))
    } catch { fatalError(error.localizedDescription) }
  }

#endif
