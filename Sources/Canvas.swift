import AppKit

final class Canvas: NSView {
  let source: NSImage, raw: CGImage, frames: [CGRect], scale: CGFloat
  var selection = CGRect.zero, highlight = CGRect.zero
  var point = CGPoint(x: -1, y: -1), start = CGPoint.zero, original = CGRect.zero
  var tool = Tool.move
  enum Drag: Equatable {
    case none, select, resize, move, mark
    case draw(Int)
  }
  var drag = Drag.none
  var resizeOffset = CGPoint.zero
  var marks = [Mark]()
  var chosen: Int?
  var edits = EditHistory()
  var snapshot: EditSnapshot {
    get { EditSnapshot(selection: selection, marks: marks) }
    set {
      selection = newValue.selection
      marks = newValue.marks
      chosen = nil
    }
  }
  var field: AnnotationEditor?
  var notice: String? { didSet { needsDisplay = true } }
  var copyToClipboard: (CGImage) throws -> Void = { try Clipboard.copyImage($0) }
  let bar = CanvasToolbar()
  var tracking: NSTrackingArea?
  init(_ image: CGImage, _ size: CGSize, _ windows: [CGRect]) {
    raw = image
    source = NSImage(cgImage: image, size: size)
    frames = windows
    scale = CGFloat(image.width) / size.width
    super.init(frame: CGRect(origin: .zero, size: size))
    bar.onAction = { [weak self] action in self?.performAction(action) }
    addSubview(bar)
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
    // Once selected, hovering changes the cursor only. Avoid repainting all marks.
    guard selection.isEmpty else { return }
    highlight =
      prefs.bool(forKey: "snap")
      ? (frames.first { $0.contains(p) }?.intersection(bounds) ?? .zero) : .zero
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

  override func draw(_ dirtyRect: NSRect) { drawCanvas() }
  func edit(_ change: () -> Void) {
    edits.begin(snapshot)
    change()
    edits.commit(snapshot)
    toolbar()
  }
  // A command may arrive between mouseDown and mouseUp. Ignore all trailing drag
  // events after cancellation; they no longer own a mark in the document.
  @discardableResult func cancelGesture() -> Bool {
    guard drag != .none else { return false }
    if let previous = edits.cancel() {
      snapshot = previous
    } else if case .select = drag {
      selection = original
      highlight = .zero
    }
    drag = .none
    toolbar()
    return true
  }
  func history(_ redo: Bool) {
    guard !cancelGesture() else { return }
    let state = snapshot
    if let target = redo ? edits.redo(state) : edits.undo(state) { snapshot = target }
    toolbar()
  }
  override func mouseDown(with e: NSEvent) {
    guard active else { return }
    notice = nil
    cancelGesture()
    guard finishText() else { return }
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
      output(.copy)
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
          drag = .mark
        } else {
          drag = .move
        }
      } else if tool == .text {
        let f = AnnotationEditor(at: start, in: selection)
        guard f.fit().fits else {
          notice = AnnotationEditor.overflowMessage
          return
        }
        field = f
        addSubview(f)
        needsDisplay = true
        window?.makeFirstResponder(f)
        return
      } else {
        var m = Mark(tool: tool, points: [start, start])
        if tool == .number {
          m.text = String(
            (marks.compactMap { $0.tool == .number ? Int($0.text) : nil }.max() ?? 0) + 1)
        }
        edits.begin(snapshot)
        drag = .draw(marks.count)
        marks.append(m)
      }
    } else {
      return
    }
    switch drag {
    case .move, .resize, .mark: edits.begin(snapshot)
    default: break
    }
    needsDisplay = true
  }
  func cancelText() {
    field?.removeFromSuperview()
    field = nil
    notice = nil
    window?.makeFirstResponder(self)
  }
  @discardableResult func finishText() -> Bool {
    guard let editor = field else { return true }
    if !editor.string.isEmpty {
      let layout = editor.fit()
      guard layout.fits else {
        window?.makeFirstResponder(editor)
        return false
      }
      var mark = editor.style
      mark.points = [editor.frame.origin]
      mark.text = editor.string
      mark.textLayout = layout
      edit { marks.append(mark) }
    }
    cancelText()
    return true
  }
  override func mouseDragged(with e: NSEvent) {
    let p = aligned(e.locationInWindow)
    point = p
    guard drag != .none else { return }
    if tool != .number || drag == .resize { bar.isHidden = true }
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
    case .draw(let index):
      guard marks.indices.contains(index) else {
        cancelGesture()
        return
      }
      let q = CGPoint(
        x: min(selection.maxX, max(p.x, selection.minX)),
        y: min(selection.maxY, max(p.y, selection.minY)))
      if tool == .pen {
        marks[index].points.append(q)
      } else if tool != .number {
        marks[index].points[1] = q
      }
    case .none: return
    }
    needsDisplay = true
  }
  override func mouseUp(with e: NSEvent) {
    guard active, drag != .none else { return }
    if case .draw(let index) = drag, marks.indices.contains(index), tool != .number {
      let mark = marks[index]
      if mark.points.allSatisfy({ $0 == mark.points.first })
        || ([Tool.box, .mosaic, .oval].contains(tool) && mark.rect.isEmpty)
      {
        cancelGesture()
        return
      }
    }
    edits.commit(snapshot)
    if case .select = drag, selection.isEmpty { selection = highlight }
    drag = .none
    toolbar()
    updatePointer(e.locationInWindow)
  }
  override func rightMouseDown(with e: NSEvent) {
    guard !cancelGesture() else { return }
    if field != nil {
      cancelText()
    } else if edits.canUndo {
      history(false)
    } else if !selection.isEmpty {
      selection = .zero
      chosen = nil
      marks = []
      edits = EditHistory()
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
    if drag != .none {
      if e.modifierFlags.contains(.command) && key == "z" { cancelGesture() }
      return
    }
    if e.modifierFlags.contains(.command) {
      switch key {
      case "a":
        if selection.isEmpty {
          selection = bounds
          toolbar()
        } else {
          edit { selection = bounds }
        }
      case "s": output(.save)
      case "c": output(.copy)
      case "z": history(e.modifierFlags.contains(.shift))
      default: super.keyDown(with: e)
      }
      return
    }
    guard !selection.isEmpty else { return }
    switch e.keyCode {
    case 36, 76: output(.copy)
    case 51, 117:
      if let i = chosen, marks.indices.contains(i) {
        edit {
          marks.remove(at: i)
          chosen = nil
        }
      }
    case 123...126:
      let step = 1 / scale
      edit {
        shift(
          e.keyCode == 123 ? -step : e.keyCode == 124 ? step : 0,
          e.keyCode == 125 ? -step : e.keyCode == 126 ? step : 0)
      }
    default: if key == "p" { output(.pin) } else if key == "o" { output(.recognize) }
    }
  }
  func output(_ destination: CaptureOutput) {
    guard !selection.isEmpty, finishText() else { return }
    let image = render()
    let r = selection.offsetBy(dx: window?.frame.minX ?? 0, dy: window?.frame.minY ?? 0)
    notice = nil
    switch destination {
    case .recognize:
      app.dismiss()
      recognize(image)
    case .pin:
      app.dismiss()
      let p = Pin(image, r)
      app.pins.append(p)
      p.orderFrontRegardless()
    case .save:
      app.dismiss()
      save(image)
    case .copy:
      do {
        try copyToClipboard(image)
        app.dismiss()
      } catch { notice = "复制失败，选区已保留。请重试或按 ⌘S 保存。" }

    }
  }
  func toolbar() {
    needsDisplay = true
    bar.update(
      selection: selection, in: bounds, tool: tool, undo: edits.canUndo, redo: edits.canRedo)
  }
  func performAction(_ action: ToolbarAction) {
    guard drag == .none else { return }
    notice = nil
    guard action == .cancel || finishText() else { return }
    switch action {
    case .tool(let selected):
      tool = selected
      chosen = nil
    case .undo:
      history(false)
      return
    case .redo:
      history(true)
      return
    case .cancel:
      app.dismiss()
      return
    case .color(let index): prefs.set(index, forKey: "color")
    case .fontSize(let size): prefs.set(size, forKey: "font")
    case .lineWidth(let width): prefs.set(width, forKey: "width")
    case .output(let destination):
      output(destination)
      return
    }
    toolbar()
    window?.makeFirstResponder(self)
  }
}
