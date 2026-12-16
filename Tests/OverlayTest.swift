#if TESTING
  import AppKit
  import ScreenCaptureKit
  final class Probe: NSObject, SCStreamOutput {
    let queue = DispatchQueue(label: "marker")
    var ys = [Int]()
    var scale = 1, offset = 0
    func stream(
      _ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
      of type: SCStreamOutputType
    ) {
      guard let buffer = sampleBuffer.imageBuffer else { return }
      CVPixelBufferLockBaseAddress(buffer, .readOnly)
      defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
      guard let ptr = CVPixelBufferGetBaseAddress(buffer) else { return }
      let bytes = ptr.assumingMemoryBound(to: UInt8.self)
      let stride = CVPixelBufferGetBytesPerRow(buffer)
      let a = scale
      guard CVPixelBufferGetWidth(buffer) > 415 * a, offset >= 340,
        a > 0 && CVPixelBufferGetHeight(buffer) > offset * a
      else { return }
      var y = -1
      for i in 0..<340 * a {
        let j = (CVPixelBufferGetHeight(buffer) - offset * a + i) * stride + 415 * a * 4
        if bytes[j] > 90 && bytes[j + 2] > 90 && Int(bytes[j + 1]) * 2 < Int(bytes[j]) {
          y = i
          break
        }
      }
      if ys.last != y { ys.append(y) }
    }
  }
  @MainActor func overlayTest() async throws {
    let s = NSScreen.screens.first!
    func event(_ type: NSEvent.EventType, _ x: Int, _ y: Int) -> NSEvent {
      NSEvent.mouseEvent(
        with: type, location: CGPoint(x: x, y: y), modifierFlags: [], timestamp: 0, windowNumber: 0,
        context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
    }
    let mock = Canvas(bitmap(800, 600) {}, CGSize(width: 800, height: 600), [])
    mock.selection = CGRect(x: 100, y: 100, width: 400, height: 300)
    mock.toolbar()
    mock.mouseMoved(with: event(.mouseMoved, 100, 210))
    let cross = NSCursor.current == .crosshair
    mock.mouseDown(with: event(.leftMouseDown, 100, 210))
    mock.mouseDragged(with: event(.leftMouseDragged, 80, 210))
    print(
      "edge crosshair=\(cross) left=\(mock.selection.minX) width=\(mock.selection.width) expected=420"
    )
    mock.mouseUp(with: event(.leftMouseUp, 80, 210))
    var failures = mock.selection.width == 420 ? 0 : 1
    if #available(macOS 15.0, *) {
      let cases: [(Int, Int, NSCursor.FrameResizePosition, Int, Int)] = [
        (100, 210, .left, -20, 0), (500, 210, .right, 20, 0), (210, 400, .top, 0, 20),
        (210, 100, .bottom, 0, -20),
        (100, 100, .bottomLeft, -20, -20), (100, 400, .topLeft, -20, 20),
        (500, 100, .bottomRight, 20, -20), (500, 400, .topRight, 20, 20),
        (97, 230, .left, -20, 0), (300, 400, .top, 0, 20),
      ]
      for (x, y, position, dx, dy) in cases {
        mock.selection = CGRect(x: 100, y: 100, width: 400, height: 300)
        mock.toolbar()
        mock.mouseMoved(with: event(.mouseMoved, x, y))
        let correct = NSCursor.current == .frameResize(position: position, directions: .all)
        mock.mouseDown(with: event(.leftMouseDown, x, y))
        mock.mouseDragged(with: event(.leftMouseDragged, x + dx, y + dy))
        mock.mouseUp(with: event(.leftMouseUp, x + dx, y + dy))
        let expected = CGRect(
          x: 100 + min(0, dx), y: 100 + min(0, dy), width: 400 + abs(dx), height: 300 + abs(dy))
        if !correct || mock.selection != expected { failures += 1 }
      }
      mock.selection = CGRect(x: 100, y: 100, width: 400, height: 300)
      mock.mouseDown(with: event(.leftMouseDown, 500, 230))
      mock.mouseDragged(with: event(.leftMouseDragged, 475, 240))
      mock.mouseUp(with: event(.leftMouseUp, 475, 240))
      precondition(mock.selection == CGRect(x: 100, y: 100, width: 375, height: 300))
      print("cursor/resize failures", failures, "of", cases.count)
    }
    guard CGPreflightScreenCaptureAccess() else {
      print("no permission")
      exit(2)
    }
    let offset = Int(s.frame.height) - 42
    precondition(offset >= 340 && s.frame.width > 550)
    let backing = NSWindow(
      contentRect: CGRect(x: 340, y: offset - 340, width: 220, height: 350), styleMask: .borderless,
      backing: .buffered, defer: false)
    backing.backgroundColor = .black
    backing.level = .floating
    backing.orderFrontRegardless()
    let marker = NSWindow(
      contentRect: CGRect(x: 350, y: offset - 250, width: 200, height: 140), styleMask: .borderless,
      backing: .buffered, defer: false)
    marker.backgroundColor = .magenta
    marker.level = .floating
    marker.orderFrontRegardless()
    try await Task.sleep(for: .milliseconds(320))
    let d = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
      .displays.first { $0.displayID == s.displayID }!
    let f = SCContentFilter(display: d, excludingWindows: [])
    let config = SCStreamConfiguration()
    config.width = Int(s.frame.width * s.backingScaleFactor)
    config.height = Int(s.frame.height * s.backingScaleFactor)
    config.showsCursor = false
    func position() async throws -> Int {
      let im = try await SCScreenshotManager.captureImage(contentFilter: f, configuration: config)
      let a = Int(s.backingScaleFactor)
      let rep = NSBitmapImageRep(
        cgImage: im.cropping(
          to: CGRect(x: 415 * a, y: im.height - offset * a, width: 1, height: 340 * a))!)
      for i in 0..<rep.pixelsHigh {
        let c = rep.colorAt(x: 0, y: i)!.usingColorSpace(.sRGB)!
        if c.redComponent > 0.35 && c.blueComponent > 0.35 && c.greenComponent < 0.48 { return i }
      }
      return -1
    }
    let probe = Probe()
    probe.offset = offset
    probe.scale = Int(s.backingScaleFactor)
    config.pixelFormat = kCVPixelFormatType_32BGRA
    config.minimumFrameInterval = CMTime(value: 1, timescale: 120)
    let stream = SCStream(filter: f, configuration: config, delegate: nil)
    try stream.addStreamOutput(probe, type: .screen, sampleHandlerQueue: probe.queue)
    try await stream.startCapture()
    let before = try await position()
    app.capture()
    for _ in 0..<200 where app.busy { try await Task.sleep(for: .milliseconds(10)) }
    guard let w = app.overlays.first, let c = w.contentView as? Canvas else {
      print("no overlay")
      exit(3)
    }
    try await Task.sleep(for: .milliseconds(200))
    precondition(w.frame == s.frame && c.bounds.size == s.frame.size)
    let during = try await position()
    print("entry", probe.queue.sync { probe.ys })
    c.rightMouseDown(with: event(.rightMouseDown, 50, 50))
    try await Task.sleep(for: .milliseconds(320))
    let after = try await position()
    try await stream.stopCapture()
    let ys = probe.queue.sync { probe.ys }
    print("transition y", ys)
    print("marker y(px):", before, during, after)
    exit(
      ys == [110 * probe.scale] && before >= 0 && before == during && before == after && !cross
        && failures == 0 ? 0 : 1)
  }
#endif
