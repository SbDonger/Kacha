import AppKit
import Carbon
import ScreenCaptureKit
import ServiceManagement

let prefs = UserDefaults.standard
let palette: [NSColor] = [
  .systemRed, .systemOrange, .systemYellow, .systemGreen, .systemBlue, .systemPurple, .white,
  .black,
]
let colorNames = ["红色", "橙色", "黄色", "绿色", "蓝色", "紫色", "白色", "黑色"]
let fontSizes = [14, 20, 28, 40]
let lineWidths = [1, 3, 6]
let widthNames = ["细", "中", "粗"]
let defaults: [String: Any] = [
  "code": 0, "mods": Int(optionKey), "key": "A", "glass": true, "snap": true, "menu": true,
  "width": 3, "font": 20, "color": 0, "folder": NSHomeDirectory() + "/Desktop",
]
prefs.register(defaults: defaults)
func alert(_ title: String, _ message: String) {
  NSApp.activate(ignoringOtherApps: true)
  let a = NSAlert()
  a.messageText = title
  a.informativeText = message
  a.runModal()
}
class FloatingWindow: NSWindow {
  override var canBecomeKey: Bool { true }
}
func shortcut() -> String {
  let m = prefs.integer(forKey: "mods")
  return [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")].map {
    m & Int($0.0) == 0 ? "" : $0.1
  }.joined() + (prefs.string(forKey: "key") ?? "A")
}
func statusIcon() -> NSImage? {
  var reps = [NSBitmapImageRep]()
  for (name, scale) in [("StatusIcon", CGFloat(1)), ("StatusIcon@2x", CGFloat(2))] {
    guard let url = Bundle.main.url(forResource: name, withExtension: "png"),
      let data = try? Data(contentsOf: url), let rep = NSBitmapImageRep(data: data)
    else { continue }
    rep.size = NSSize(
      width: CGFloat(rep.pixelsWide) / scale, height: CGFloat(rep.pixelsHigh) / scale)
    reps.append(rep)
  }
  guard let first = reps.first else { return nil }
  let icon = NSImage(size: first.size)
  for rep in reps { icon.addRepresentation(rep) }
  icon.isTemplate = true
  return icon
}
class App: NSObject, NSApplicationDelegate {
  var item: NSStatusItem?
  var hot: EventHotKeyRef?
  var overlays = [NSWindow]()
  var busy = false
  var pins = [Pin]()
  var panels = [NSWindow]()
  var settings: Settings?
  func applicationDidFinishLaunching(_ notification: Notification) {
    #if TESTING
      if CommandLine.arguments.contains("--interactions") {
        interactionTests()
        exit(0)
      }
      if CommandLine.arguments.contains("--annotation-test") {
        annotationTest()
        exit(0)
      }
      if CommandLine.arguments.contains("--overlay-test") {
        Task { @MainActor in
          do { try await overlayTest() } catch {
            print(error.localizedDescription)
            exit(4)
          }
        }
        return
      }
      if CommandLine.arguments.contains("--test") {
        test()
        exit(0)
      }
    #endif
    var spec = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetApplicationEventTarget(),
      { _, _, _ in
        DispatchQueue.main.async { app.capture() }
        return noErr
      }, 1, &spec, nil, nil)
    let main = NSMenu()
    let edit = NSMenu(title: "编辑")
    for (t, a, k) in [
      ("撤销", "undo:", "z"), ("重做", "redo:", "Z"), ("剪切", "cut:", "x"), ("复制", "copy:", "c"),
      ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a"),
    ] {
      edit.addItem(withTitle: t, action: Selector(a), keyEquivalent: k)
    }
    let root = NSMenu()
    root.addItem(
      withTitle: "退出咔嚓", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    let first = NSMenuItem()
    main.addItem(first)
    first.submenu = root
    let second = NSMenuItem()
    main.addItem(second)
    second.submenu = edit
    NSApp.mainMenu = main
    register()
    if CommandLine.arguments.contains("--diagnose") {
      let line =
        "hotkey=\(shortcut()) registered=\(hot != nil) screenAccess=\(CGPreflightScreenCaptureAccess()) login=\(SMAppService.mainApp.status == .enabled)\n"
      FileHandle.standardOutput.write(Data(line.utf8))
    }
    if hot == nil {
      showSettings()
      conflict()
    }
  }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    showSettings()
    return true
  }
  func register() {
    if let h = hot {
      UnregisterEventHotKey(h)
      hot = nil
    }
    if RegisterEventHotKey(
      UInt32(prefs.integer(forKey: "code")), UInt32(prefs.integer(forKey: "mods")),
      EventHotKeyID(signature: 0x4b41_4348, id: 1), GetApplicationEventTarget(), 0, &hot) != noErr
    {
      hot = nil
    }
    updateMenu()
  }
  func conflict() { alert("无法注册 " + shortcut(), "快捷键可能正在被其他应用使用。可以修改咔嚓快捷键，或释放原快捷键后点「重新注册」。") }
  func updateMenu() {
    if let i = item {
      NSStatusBar.system.removeStatusItem(i)
      item = nil
    }
    guard prefs.bool(forKey: "menu") || hot == nil else { return }
    let i = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    item = i
    i.button?.image =
      statusIcon()
      ?? NSImage(systemSymbolName: "viewfinder.circle", accessibilityDescription: "咔嚓")
    i.button?.image?.isTemplate = true
    i.button?.imageScaling = .scaleProportionallyDown
    i.button?.toolTip = "咔嚓  " + shortcut()
    let menu = NSMenu()
    func add(_ name: String, _ a: Selector, _ key: String = "") {
      menu.addItem(withTitle: name, action: a, keyEquivalent: key).target = self
    }
    add("开始截图    " + shortcut() + (hot == nil ? "（冲突）" : ""), #selector(capture))
    add("关闭所有贴图", #selector(clearPins))
    menu.addItem(.separator())
    add("偏好设置…", #selector(showSettings), ",")
    add("屏幕录制权限…", #selector(checkPermission))
    add("关于咔嚓", #selector(about))
    menu.addItem(.separator())
    add("退出咔嚓", #selector(quit), "q")
    i.menu = menu
  }
  @objc func checkPermission() {
    guard !busy, overlays.isEmpty, NSApp.modalWindow == nil else { return }
    ScreenPermission.present()
  }
  @objc func about() {
    NSApp.activate(ignoringOtherApps: true)
    NSApp.orderFrontStandardAboutPanel(nil)
  }
  @objc func quit() { NSApp.terminate(nil) }
  @objc func clearPins() {
    for p in pins { p.close() }
    pins = []
  }
  @objc func showSettings() {
    if settings == nil { settings = Settings() }
    settings?.present()
  }
  @objc func capture() {
    guard !busy, overlays.isEmpty, NSApp.modalWindow == nil, ScreenPermission.requestIfNeeded()
    else { return }
    busy = true
    Task { @MainActor in
      defer { busy = false }
      do {
        let content = try await SCShareableContent.excludingDesktopWindows(
          false, onScreenWindowsOnly: true)
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        let frames = content.windows.filter {
          $0.windowLayer == 0 && $0.frame.width > 8 && $0.frame.height > 8
        }.map { $0.frame }
        let screens = NSScreen.screens
        let shots = try await withThrowingTaskGroup(of: (UInt32, CGImage).self) { group in
          for d in content.displays {
            guard let s = screens.first(where: { $0.displayID == d.displayID }) else { continue }
            let scale = s.backingScaleFactor
            let size = s.frame.size
            group.addTask {
              let f = SCContentFilter(display: d, excludingWindows: [])
              let c = SCStreamConfiguration()
              c.width = Int(size.width * scale)
              c.height = Int(size.height * scale)
              c.showsCursor = false
              return (
                d.displayID,
                try await SCScreenshotManager.captureImage(contentFilter: f, configuration: c)
              )
            }
          }
          var result = [UInt32: CGImage]()
          for try await (id, image) in group { result[id] = image }
          return result
        }
        guard !shots.isEmpty, NSScreen.screens.map({ $0.frame }) == screens.map({ $0.frame }) else {
          throw CocoaError(.userCancelled)
        }
        NSApp.activate(ignoringOtherApps: true)
        for s in screens {
          guard let image = shots[s.displayID] else { continue }
          let w = FloatingWindow(
            contentRect: s.frame, styleMask: .borderless, backing: .buffered, defer: false)
          w.setFrame(s.frame, display: false)
          // A frozen screen must stay pixel-aligned during both orderFront and orderOut.
          w.animationBehavior = .none
          w.level = .screenSaver
          w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
          w.isReleasedWhenClosed = false
          w.acceptsMouseMovedEvents = true
          let rects = frames.map {
            NSRect(
              x: $0.minX - s.frame.minX, y: top - $0.maxY - s.frame.minY, width: $0.width,
              height: $0.height)
          }
          let v = Canvas(image, s.frame.size, rects)
          w.contentView = v
          overlays.append(w)
          w.orderFrontRegardless()
          w.makeFirstResponder(v)
          if s.frame.contains(NSEvent.mouseLocation) {
            w.makeKey()
            v.hover(w.mouseLocationOutsideOfEventStream)
          }
        }
      } catch {
        if !CGPreflightScreenCaptureAccess() {
          ScreenPermission.present()
        } else {
          alert("截图失败", error.localizedDescription)
        }
      }
    }
  }
  func applicationDidChangeScreenParameters(_ notification: Notification) { dismiss() }
  func dismiss() {
    for w in overlays {
      w.orderOut(nil)
      w.contentView = nil
      w.close()
    }
    overlays = []
    NSCursor.arrow.set()
  }
}
extension NSScreen {
  var displayID: UInt32 {
    (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
  }
}
let application = NSApplication.shared
let app = App()
application.delegate = app
application.setActivationPolicy(.accessory)
application.run()
