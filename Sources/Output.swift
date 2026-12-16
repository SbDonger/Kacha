import AppKit
import Vision

func encoded(_ image: CGImage, _ jpg: Bool) -> Data? {
  NSBitmapImageRep(cgImage: image).representation(
    using: jpg ? .jpeg : .png, properties: jpg ? [.compressionFactor: 0.94] : [:])
}
enum Clipboard {
  enum Failure: Error { case encoding, write }

  static func copyImage(_ image: CGImage, to board: NSPasteboard = .general) throws {
    // Prepare a complete item before replacing the existing clipboard contents.
    let item = NSPasteboardItem()
    guard let png = encoded(image, false), item.setData(png, forType: .png) else {
      throw Failure.encoding
    }
    if let tiff = NSBitmapImageRep(cgImage: image).tiffRepresentation {
      item.setData(tiff, forType: .tiff)
    }
    board.clearContents()
    guard board.writeObjects([item]) else { throw Failure.write }
  }
}
func writeImage(_ image: CGImage, _ folder: URL, _ jpg: Bool, _ date: Date) throws -> URL {
  let f = DateFormatter()
  f.locale = Locale(identifier: "en_US_POSIX")
  f.dateFormat = "yyyy-MM-dd_HHmmss"
  let base = "咔嚓_" + f.string(from: date)
  guard let data = encoded(image, jpg) else { throw CocoaError(.fileWriteUnknown) }
  for n in 0...999 {
    let url = folder.appendingPathComponent(
      base + (n == 0 ? "" : "_\(n)") + (jpg ? ".jpg" : ".png"))
    do {
      try data.write(to: url, options: .withoutOverwriting)
      return url
    } catch CocoaError.fileWriteFileExists { continue }
  }
  throw CocoaError(.fileWriteFileExists)
}
func save(_ image: CGImage) {
  do {
    _ = try writeImage(
      image, URL(fileURLWithPath: prefs.string(forKey: "folder")!), prefs.bool(forKey: "jpg"),
      Date())
  } catch {
    let panel = NSSavePanel()
    panel.allowedContentTypes = [.png]
    panel.nameFieldStringValue = "咔嚓.png"
    panel.message = "保存失败，请另选位置。" + error.localizedDescription
    if panel.runModal() == .OK, let url = panel.url {
      do {
        guard let data = encoded(image, false) else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to: url, options: .atomic)
      } catch {
        alert("保存失败", error.localizedDescription)
      }
    }
  }
}
final class Pin: FloatingWindow {
  let image: CGImage
  let initial: CGSize
  init(_ cg: CGImage, _ rect: CGRect) {
    image = cg
    initial = rect.size
    super.init(contentRect: rect, styleMask: .borderless, backing: .buffered, defer: false)
    isReleasedWhenClosed = false
    level = .floating
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    let v = NSImageView(frame: .init(origin: .zero, size: rect.size))
    v.image = NSImage(cgImage: cg, size: rect.size)
    v.imageScaling = .scaleAxesIndependently
    contentView = v
    hasShadow = true
    setFrame(rect, display: true)
  }
  override func sendEvent(_ event: NSEvent) {
    switch event.type {
    case .leftMouseDown: if event.clickCount == 2 { removePin() } else { performDrag(with: event) }
    case .scrollWheel:
      let f = min(
        8,
        max(
          0.05,
          frame.width / initial.width
            * exp(
              max(
                -0.3,
                min(0.3, event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 0.008 : 0.08))))
        ))
      let size = CGSize(width: initial.width * f, height: initial.height * f)
      setFrame(
        CGRect(
          x: frame.midX - size.width / 2, y: frame.midY - size.height / 2, width: size.width,
          height: size.height), display: true)
    case .rightMouseDown:
      let m = NSMenu()
      for (i, t) in ["复制", "保存", "原始大小", "不透明度 100%", "不透明度 75%", "不透明度 50%", "不透明度 25%", "关闭贴图"]
        .enumerated()
      {
        let item = m.addItem(withTitle: t, action: #selector(selectItem(_:)), keyEquivalent: "")
        item.target = self
        item.tag = i
      }
      NSMenu.popUpContextMenu(m, with: event, for: contentView!)
    default: super.sendEvent(event)
    }
  }
  func removePin() {
    close()
    app.pins.removeAll { $0 === self }
  }
  @objc func selectItem(_ sender: NSMenuItem) {
    switch sender.tag {
    case 0:
      do { try Clipboard.copyImage(image) } catch { alert("未能复制贴图", "请重试或选择保存。") }
    case 1: save(image)
    case 2: setContentSize(initial)
    case 3...6: alphaValue = 1 - CGFloat(sender.tag - 3) * 0.25
    default: removePin()
    }
  }
}
func readText(_ image: CGImage) throws -> String {
  let request = VNRecognizeTextRequest()
  request.recognitionLevel = .accurate
  request.recognitionLanguages = ["zh-Hans", "en-US"]
  try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
  return request.results?.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    ?? ""
}
final class TextPanel: NSWindow, NSWindowDelegate {
  let text = NSTextView()
  let copyButton = NSButton()
  init() {
    super.init(
      contentRect: CGRect(x: 0, y: 0, width: 540, height: 360),
      styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
    title = "咔嚓 · 正在本机识别…"
    isReleasedWhenClosed = false
    delegate = self
    minSize = CGSize(width: 320, height: 200)
    let scroll = NSScrollView(frame: CGRect(x: 12, y: 52, width: 516, height: 296))
    scroll.hasVerticalScroller = true
    scroll.autoresizingMask = [.width, .height]
    text.frame = scroll.contentView.bounds
    text.isVerticallyResizable = true
    text.autoresizingMask = .width
    text.textContainer?.widthTracksTextView = true
    text.textContainerInset = CGSize(width: 10, height: 10)
    text.font = .systemFont(ofSize: 16)
    text.isRichText = false
    text.isEditable = false
    scroll.documentView = text
    contentView?.addSubview(scroll)
    copyButton.frame = CGRect(x: 410, y: 10, width: 118, height: 32)
    copyButton.title = "复制全部"
    copyButton.bezelStyle = .rounded
    copyButton.autoresizingMask = .minXMargin
    copyButton.target = self
    copyButton.action = #selector(copyAll)
    copyButton.isEnabled = false
    contentView?.addSubview(copyButton)
    center()
  }
  @objc func copyAll() {
    let pb = NSPasteboard.general
    pb.clearContents()
    copyButton.title = pb.setString(text.string, forType: .string) ? "已复制" : "复制失败，重试"
  }
  func windowWillClose(_ notification: Notification) { app.panels.removeAll { $0 === self } }
}
func recognize(_ image: CGImage) {
  let w = TextPanel()
  app.panels.append(w)
  w.makeKeyAndOrderFront(nil)
  DispatchQueue.global(qos: .userInitiated).async { [weak w] in
    let result = Result { try readText(image) }
    DispatchQueue.main.async { [weak w] in
      guard let w = w else { return }
      switch result {
      case .success(let s):
        w.title = s.isEmpty ? "咔嚓 · 未发现文字" : "咔嚓 · 识别结果"
        w.text.string = s
        w.text.isEditable = true
        w.copyButton.isEnabled = true
      case .failure(let error):
        w.title = "识别失败"
        w.text.string = error.localizedDescription
      }
    }
  }
}
