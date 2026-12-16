#if TESTING
  import AppKit
  func annotationTest() {
    let img = bitmap(1600, 1000) {
      NSColor.white.set()
      CGRect(x: 0, y: 0, width: 1600, height: 1000).fill()
    }
    let c = Canvas(img, CGSize(width: 800, height: 500), [])
    let w = FloatingWindow(
      contentRect: c.bounds, styleMask: .borderless, backing: .buffered, defer: false)
    w.isReleasedWhenClosed = false
    w.animationBehavior = .none
    w.contentView = c
    w.center()
    w.makeKeyAndOrderFront(nil)
    func event(_ type: NSEvent.EventType) -> NSEvent {
      NSEvent.mouseEvent(
        with: type, location: CGPoint(x: 240, y: 280), modifierFlags: [], timestamp: 0,
        windowNumber: w.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
    }
    func frame(_ name: String) -> NSBitmapImageRep {
      w.displayIfNeeded()
      let rep = c.bitmapImageRepForCachingDisplay(in: c.bounds)!
      c.cacheDisplay(in: c.bounds, to: rep)
      try! rep.representation(using: .png, properties: [:])!.write(
        to: URL(fileURLWithPath: "build/\(name).png"))
      return rep
    }
    func pixels(_ rep: NSBitmapImageRep) -> (Int, Int, Int, Double, Double) {
      var dark = 0
      var weight = 0.0
      var sx = 0.0
      var sy = 0.0
      var xMin = Int.max
      var yMin = Int.max
      let a = rep.pixelsWide / 800
      for y in 160 * a..<255 * a {
        for x in 215 * a..<670 * a {
          let p = rep.colorAt(x: x, y: y)!.usingColorSpace(.sRGB)!
          let alpha = max(0, p.redComponent - p.greenComponent)
          weight += alpha
          sx += alpha * Double(x)
          sy += alpha * Double(y)
          if p.redComponent < 0.6 && p.greenComponent < 0.6 && p.blueComponent < 0.6 { dark += 1 }
          if p.redComponent > 0.72 && p.greenComponent < 0.52 && p.blueComponent < 0.52 {
            xMin = min(xMin, x)
            yMin = min(yMin, y)
          }
        }
      }
      return (dark, xMin, yMin, sx / max(1, weight), sy / max(1, weight))
    }
    c.selection = CGRect(x: 40, y: 100, width: 720, height: 350)
    c.tool = .number
    c.toolbar()
    c.mouseMoved(with: event(.mouseMoved))
    let before = pixels(frame("before"))
    c.mouseDown(with: event(.leftMouseDown))
    precondition(!c.bar.isHidden && c.marks.first?.text == "1")
    let down = pixels(frame("down"))
    c.mouseUp(with: event(.leftMouseUp))
    let up = pixels(frame("up"))
    print("number dark pixels", before.0, down.0, up.0)
    c.marks = []
    c.tool = .text
    c.toolbar()
    c.mouseDown(with: event(.leftMouseDown))
    c.mouseUp(with: event(.leftMouseUp))
    (w.firstResponder as? NSTextView)?.insertText(
      "Kacha 测试", replacementRange: NSRange(location: NSNotFound, length: 0))
    let editing = pixels(frame("editing"))
    precondition(
      c.field?.focusRingType == NSFocusRingType.none && c.field?.drawsBackground == false)
    c.field?.insertNewline(nil)
    precondition(c.field == nil && c.marks.last?.text == "Kacha 测试")
    let done = pixels(frame("done"))
    let selection = c.selection
    c.selection = c.bounds
    let exported = pixels(NSBitmapImageRep(cgImage: c.render()))
    c.selection = selection
    print("text (dark,x,y)", editing, done, "export", exported)
    // Color transforms affect thresholded edge pixels. Compare ink centers as well.
    if w.backingScaleFactor == c.scale {
      guard exported.1 != Int.max, done.1 != Int.max,
        abs(exported.1 - done.1) <= 1, abs(exported.2 - done.2) <= 1,
        hypot(exported.3 - done.3, exported.4 - done.4) < 0.5
      else { exit(1) }
    }
    let expected = c.marks.last!.points[0]
    c.mouseDown(with: event(.leftMouseDown))
    c.mouseUp(with: event(.leftMouseUp))
    precondition(c.field?.frame.origin == expected)
    c.field?.cancelOperation(nil)
    precondition(c.field == nil && c.marks.count == 1)
    c.marks = []
    c.selection = CGRect(x: 190, y: 120, width: 330, height: 330)
    c.toolbar()
    c.mouseDown(with: event(.leftMouseDown))
    let sample = "咔嚓 Kacha 记录每个细节\nSwift · 文字标注自动换行"
    let editor = c.field!
    editor.insertText(sample, replacementRange: NSRange(location: NSNotFound, length: 0))
    precondition(editor.string == sample && c.selection.contains(editor.frame))
    let box = editor.frame
    precondition(box.height > editor.style.size * 2)
    let lines = frame("wrap-editing")
    editor.insertNewline(nil)
    precondition(c.field == nil && c.marks.last?.rect == box && c.marks.last?.text == sample)
    let drawn = frame("wrap-committed")
    // Compare the red glyph coverage across all lines. Exclude the border.
    func ink(_ rep: NSBitmapImageRep) -> [Int] {
      let a = rep.pixelsWide / 800
      var rows = [Int]()
      for y in Int(500 - box.maxY) * a..<Int(500 - box.minY) * a {
        var count = 0
        for x in Int(box.minX) * a..<Int(box.maxX) * a {
          let color = rep.colorAt(x: x, y: y)!.usingColorSpace(.sRGB)!
          if color.redComponent - color.greenComponent > 0.4 { count += 1 }
        }
        rows.append(count)
      }
      return rows
    }
    let editedRows = ink(lines)
    let savedRows = ink(drawn)
    precondition(
      editedRows == savedRows && savedRows.suffix(savedRows.count / 2).contains(where: { $0 > 0 }),
      "Wrapped text changed")
    c.mouseDown(with: event(.leftMouseDown))
    let field = c.field!
    let excess = String(repeating: "长文本 abc123 ", count: 256)
    field.insertText(excess, replacementRange: NSRange(location: NSNotFound, length: 0))
    precondition(field.string.isEmpty && c.notice != nil, "Oversize paste must not be truncated")
    field.string = excess
    precondition(!c.finishText() && c.field === field && c.notice != nil)
    field.cancelOperation(nil)
    precondition(c.field == nil && c.notice == nil && c.marks.count == 1)
    print("PASS: line wrapping, editing/commit geometry, overflow and cancellation")
    w.close()
    if down.0 > up.0 + 100 || editing.0 > 1000 || editing.1 == Int.max || editing.1 != done.1
      || editing.2 != done.2
    {
      exit(1)
    }
  }
#endif
