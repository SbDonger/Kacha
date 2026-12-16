import AppKit

// Synthetic input only. Do not touch the user's clipboard or capture the display here.
func interactionTests() {
  let image = bitmap(1600, 1200) {
    NSColor.white.set()
    CGRect(x: 0, y: 0, width: 1600, height: 1200).fill()
    NSColor.black.set()
    for x in stride(from: 160, to: 340, by: 4) {
      CGRect(x: x, y: 160, width: 2, height: 180).fill()
    }
  }
  let original = CGRect(x: 50, y: 50, width: 400, height: 400)
  func canvas() -> Canvas {
    let c = Canvas(image, CGSize(width: 800, height: 600), [])
    c.selection = original
    c.toolbar()
    return c
  }
  func mouse(_ type: NSEvent.EventType, _ x: Int, _ y: Int) -> NSEvent {
    NSEvent.mouseEvent(
      with: type, location: CGPoint(x: x, y: y), modifierFlags: [], timestamp: 0, windowNumber: 0,
      context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
  }
  func drag(_ c: Canvas, _ x: Int, _ y: Int, _ u: Int, _ v: Int) {
    c.mouseDown(with: mouse(.leftMouseDown, x, y))
    c.mouseDragged(with: mouse(.leftMouseDragged, u, v))
    c.mouseUp(with: mouse(.leftMouseUp, u, v))
  }
  func click(_ c: Canvas, _ x: Int, _ y: Int) {
    c.mouseDown(with: mouse(.leftMouseDown, x, y))
    c.mouseUp(with: mouse(.leftMouseUp, x, y))
  }
  func command(_ c: Canvas, _ key: String = "z", redo: Bool = false) {
    let e = NSEvent.keyEvent(
      with: .keyDown, location: .zero, modifierFlags: redo ? [.command, .shift] : .command,
      timestamp: 0, windowNumber: 0, context: nil, characters: key,
      charactersIgnoringModifiers: key, isARepeat: false, keyCode: key == "z" ? 6 : 0)!
    precondition(c.performKeyEquivalent(with: e))
  }
  do {
    let c = canvas()
    c.tool = .mosaic
    drag(c, 80, 80, 170, 170)
    c.tool = .number
    click(c, 200, 200)
    let pixels = encoded(c.render(), false)
    c.tool = .move
    drag(c, 300, 300, 420, 300)
    precondition(c.selection.minX == 170 && c.marks[0].rect.minX == 200)
    command(c)
    precondition(
      c.selection == original && c.marks.count == 2 && c.marks[0].rect.minX == 80,
      "Undo must restore selection and both marks")
    precondition(pixels == encoded(c.render(), false), "Mosaic pixels changed")
    command(c, redo: true)
    precondition(c.selection.minX == 170 && c.marks[0].rect.minX == 200)
    print("PASS: selection move history and mosaic pixels")
  }
  do {
    let c = canvas()
    c.tool = .number
    click(c, 100, 100)
    click(c, 200, 200)
    c.tool = .move
    command(c)
    c.mouseDown(with: mouse(.leftMouseDown, 100, 100))
    precondition(!c.bar.isHidden)
    c.mouseUp(with: mouse(.leftMouseUp, 100, 100))
    command(c, redo: true)
    precondition(c.marks.count == 2, "Selecting a mark discarded redo")
    print("PASS: click without edit preserves redo")
  }
  do {
    for tool in [Tool.pen, .mosaic, .box, .arrow, .oval, .number] {
      let c = canvas()
      c.tool = tool
      c.mouseDown(with: mouse(.leftMouseDown, 100, 100))
      c.mouseDragged(with: mouse(.leftMouseDragged, 120, 120))
      command(c)
      c.mouseDragged(with: mouse(.leftMouseDragged, 140, 140))
      c.mouseUp(with: mouse(.leftMouseUp, 140, 140))
      precondition(c.marks.isEmpty && !c.bar.isHidden)
    }
    print("PASS: mid-stroke undo and late mouse events")
  }
  func key(_ c: Canvas, _ code: UInt16) {
    c.keyDown(
      with: NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
        context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false,
        keyCode: code)!)
  }
  do {
    let c = canvas()
    c.tool = .box
    drag(c, 120, 120, 180, 180)
    c.tool = .number
    click(c, 220, 180)
    c.tool = .move
    let both = c.snapshot
    command(c)
    let one = c.snapshot
    for (x, y) in [(120, 120), (300, 300), (450, 450)] {
      c.mouseDown(with: mouse(.leftMouseDown, x, y))
      c.mouseDragged(with: mouse(.leftMouseDragged, x + 30, y + 30))
      c.rightMouseDown(with: mouse(.rightMouseDown, x + 30, y + 30))
      c.mouseDragged(with: mouse(.leftMouseDragged, x + 35, y + 35))
      c.mouseUp(with: mouse(.leftMouseUp, x + 35, y + 35))
      precondition(c.snapshot == one && c.edits.canRedo)
    }
    drag(c, 450, 450, 450, 450)
    click(c, 120, 120)
    precondition(c.edits.canRedo)
    command(c, redo: true)
    precondition(c.snapshot == both)
    command(c)
    click(c, 120, 120)
    key(c, 124)
    precondition(c.marks[0].rect.minX == 120.5 && !c.edits.canRedo)
    command(c)
    precondition(c.snapshot == one)
    click(c, 120, 120)
    key(c, 51)
    precondition(c.marks.isEmpty)
    command(c)
    precondition(c.snapshot == one)
    drag(c, 450, 450, 510, 520)
    let resized = c.snapshot
    precondition(resized.selection.width == 460)
    command(c)
    precondition(c.snapshot == one)
    command(c, redo: true)
    precondition(c.snapshot == resized)
    command(c, "a")
    precondition(c.selection == c.bounds)
    command(c)
    precondition(c.snapshot == resized)
    print("PASS: resize, cancel, deletion, nudge, select all, new edit invalidates redo")
  }
  do {
    let c = canvas()
    for _ in 0..<120 { key(c, 124) }
    for _ in 0..<110 { command(c) }
    precondition(c.selection.minX == 60 && !c.edits.canUndo)
    for _ in 0..<110 { command(c, redo: true) }
    precondition(c.selection.minX == 110 && !c.edits.canRedo)
    print("PASS: history bounded to 100 actions")
  }

  do {
    let c = canvas()
    let buttons = c.bar.subviews.map(ObjectIdentifier.init)
    for tool in Tool.allCases {
      c.performAction(.tool(tool))
      precondition(c.tool == tool)
      for _ in 0..<10 { key(c, 124) }
      precondition(buttons == c.bar.subviews.map(ObjectIdentifier.init))
    }
    c.copyToClipboard = { _ in throw Clipboard.Failure.write }
    let captured = c.snapshot
    c.performAction(.output(.copy))
    precondition(c.notice != nil && c.snapshot == captured && !c.bar.isHidden)
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    c.copyToClipboard = { try Clipboard.copyImage($0, to: board) }
    c.output(.copy)
    precondition(
      c.notice == nil && board.data(forType: .png) != nil && board.data(forType: .tiff) != nil)
    print("PASS: toolbar identity, clipboard failure, retry on private pasteboard")
  }

  do {
    let id = "local.garden.kacha"
    precondition(
      ScreenPermission.resetArguments(confirmed: true, granted: false, bundleID: id) == [
        "reset", "ScreenCapture", id,
      ])
    for bad in [nil, "", "-", "*", "no spaces", "com.*"] as [String?] {
      precondition(
        ScreenPermission.resetArguments(confirmed: true, granted: false, bundleID: bad) == nil)
    }
    precondition(
      ScreenPermission.resetArguments(confirmed: false, granted: false, bundleID: id) == nil)
    precondition(
      ScreenPermission.resetArguments(confirmed: true, granted: true, bundleID: id) == nil)
    print("PASS: permission reset guard and single-app scope (dry run)")
  }

  do {
    let c = canvas()
    var snapshots = [c.snapshot]
    // Exercise mixed gestures, not just a single undo/redo pair.
    for step in 0..<60 {
      switch step % 6 {
      case 0:
        c.tool = .number
        click(c, 190, 180)
      case 1:
        c.tool = .pen
        drag(c, 170, 170, 230, 195)
      case 2:
        c.tool = .mosaic
        drag(c, 120, 120, 165, 180)
      case 3:
        c.tool = .move
        drag(c, 375, 360, 378, 361)
      case 4: key(c, 124)
      default:
        c.tool = .arrow
        drag(c, 270, 180, 290, 210)
      }
      precondition(c.snapshot != snapshots.last!)
      snapshots.append(c.snapshot)
    }
    for expected in snapshots.dropLast().reversed() {
      command(c)
      precondition(c.snapshot == expected)
    }
    for expected in snapshots.dropFirst() {
      command(c, redo: true)
      precondition(c.snapshot == expected)
    }
    print("PASS: 60 mixed actions, 60 undo, 60 redo")
  }
}
