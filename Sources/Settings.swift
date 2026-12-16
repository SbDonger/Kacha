import AppKit
import Carbon
import ServiceManagement

class Settings: NSObject {
  let w = NSWindow(
    contentRect: .init(x: 0, y: 0, width: 460, height: 536), styleMask: [.titled, .closable],
    backing: .buffered, defer: false)
  var monitor: Any?
  override init() {
    super.init()
    w.title = "咔嚓  ·  偏好设置"
    w.center()
    w.isReleasedWhenClosed = false
    NotificationCenter.default.addObserver(
      self, selector: #selector(stop), name: NSWindow.willCloseNotification, object: w)
  }
  @objc func stop() {
    if let m = monitor {
      NSEvent.removeMonitor(m)
      monitor = nil
    }
  }
  func present() {
    stop()
    let box = NSStackView()
    box.orientation = .vertical
    box.alignment = .leading
    box.spacing = 12
    let view = NSView(frame: w.contentView!.bounds)
    w.contentView = view
    view.addSubview(box)
    box.translatesAutoresizingMaskIntoConstraints = false
    box.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24).isActive = true
    box.topAnchor.constraint(equalTo: view.topAnchor, constant: 20).isActive = true
    func button(_ title: String, _ action: Selector) -> NSButton {
      NSButton(title: title, target: self, action: action)
    }
    func row(_ views: NSView...) { box.addArrangedSubview(NSStackView(views: views)) }
    func label(_ s: String) -> NSTextField { NSTextField(labelWithString: s) }
    row(
      label("截图快捷键"), button("  " + shortcut() + "  ", #selector(record)),
      button("重新注册", #selector(retry)))
    for (key, title) in [
      ("login", "登录时启动咔嚓"), ("menu", "显示菜单栏图标（隐藏后双击应用可打开设置）"), ("glass", "显示像素放大镜和色值"),
      ("snap", "自动识别窗口"),
    ] {
      let b = NSButton(checkboxWithTitle: title, target: self, action: #selector(toggle))
      b.identifier = NSUserInterfaceItemIdentifier(key)
      b.state =
        (key == "login" ? SMAppService.mainApp.status == .enabled : prefs.bool(forKey: key))
        ? .on : .off
      row(b)
    }
    func pop(_ key: String, _ options: [String], _ values: [Int]) -> NSPopUpButton {
      let p = NSPopUpButton()
      p.addItems(withTitles: options)
      for (i, v) in values.enumerated() { p.item(at: i)?.tag = v }
      p.selectItem(withTag: prefs.integer(forKey: key))
      p.identifier = NSUserInterfaceItemIdentifier(key)
      p.target = self
      p.action = #selector(change)
      return p
    }
    let path = label(prefs.string(forKey: "folder")!)
    path.lineBreakMode = .byTruncatingMiddle
    path.widthAnchor.constraint(equalToConstant: 280).isActive = true
    row(button("保存位置…", #selector(folder)), path)
    row(label("图片格式"), pop("jpg", ["PNG 无损", "JPG"], [0, 1]))
    row(
      label("标注颜色"), pop("color", colorNames, Array(palette.indices)),
      label("粗细"), pop("width", widthNames, lineWidths))
    row(label("文字大小"), pop("font", fontSizes.map(String.init), fontSizes))
    row(button("屏幕录制权限…", #selector(permission)))
    row(button("恢复默认设置", #selector(reset)), button("退出咔嚓", #selector(terminate)))
    let note = label("选区内双击复制   ·   P 贴图   ·   O 识别文字   ·   Esc 退出")
    note.textColor = .secondaryLabelColor
    row(note)
    NSApp.activate(ignoringOtherApps: true)
    w.makeKeyAndOrderFront(nil)
  }
  @objc func permission() { app.checkPermission() }
  @objc func terminate() { NSApp.terminate(nil) }
  @objc func record(_ b: NSButton) {
    stop()
    b.title = "请按组合键…"
    monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
      guard let self = self, self.w.isKeyWindow else { return e }
      if e.keyCode == 53 {
        self.present()
        return nil
      }
      var m = 0
      for (flag, code) in [
        (NSEvent.ModifierFlags.command, cmdKey), (.control, controlKey), (.option, optionKey),
        (.shift, shiftKey),
      ] where e.modifierFlags.contains(flag) { m |= Int(code) }
      guard m & ~Int(shiftKey) != 0, let name = e.characters(byApplyingModifiers: [])?.uppercased(),
        name.count == 1, name.first?.isLetter == true || name.first?.isNumber == true
      else {
        NSSound.beep()
        return nil
      }
      self.stop()
      let old = ["mods", "code", "key"].map { ($0, prefs.object(forKey: $0)) }
      prefs.set(m, forKey: "mods")
      prefs.set(Int(e.keyCode), forKey: "code")
      prefs.set(name, forKey: "key")
      app.register()
      if app.hot == nil {
        app.conflict()
        for (k, v) in old { prefs.set(v, forKey: k) }
        app.register()
      }
      self.present()
      return nil
    }
  }
  @objc func retry() {
    app.register()
    if app.hot == nil { app.conflict() }
  }
  @objc func reset() {
    for k in defaults.keys { prefs.removeObject(forKey: k) }
    prefs.removeObject(forKey: "jpg")
    setLogin(false)
    retry()
    present()
  }
  @objc func change(_ p: NSPopUpButton) {
    prefs.set(p.selectedTag(), forKey: p.identifier!.rawValue)
  }
  func setLogin(_ on: Bool) {
    do {
      let service = SMAppService.mainApp
      if on {
        try service.register()
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
      } else if service.status != .notRegistered {
        try service.unregister()
      }
    } catch { alert("无法更改登录项", error.localizedDescription) }
  }
  @objc func toggle(_ b: NSButton) {
    let k = b.identifier!.rawValue
    if k == "login" {
      setLogin(b.state == .on)
      present()
      return
    }
    prefs.set(b.state == .on, forKey: k)
    if k == "menu" { app.updateMenu() }
  }
  @objc func folder() {
    let p = NSOpenPanel()
    p.canChooseDirectories = true
    p.canChooseFiles = false
    p.canCreateDirectories = true
    if p.runModal() == .OK, let url = p.url {
      prefs.set(url.path, forKey: "folder")
      present()
    }
  }
}
