import AppKit

// Checking status never requests or resets access. Only the capture action asks macOS.
enum ScreenPermission {
  static func requestIfNeeded() -> Bool {
    if CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() { return true }
    present()
    return false
  }

  static func present() {
    NSApp.activate(ignoringOtherApps: true)
    let version =
      Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    if CGPreflightScreenCaptureAccess() {
      alert("屏幕录制权限已开启", "当前运行的咔嚓 \(version) 已通过系统权限检查。按 \(shortcut()) 试截一张图片。")
      return
    }
    let dialog = NSAlert()
    dialog.messageText = "咔嚓 \(version) 暂时没有屏幕录制权限"
    dialog.informativeText = """
      在系统设置中允许「咔嚓」录制屏幕，再退出并重新打开应用。咔嚓只在你发起截图时读取屏幕。

      如果开关已经打开，重启应用后仍看到此提示，可能是升级后签名发生变化。请先确认打开的是新版，再选择「修复旧授权」。
      """
    dialog.addButton(withTitle: "打开系统设置")
    dialog.addButton(withTitle: "取消")
    dialog.addButton(withTitle: "修复旧授权…")
    switch dialog.runModal() {
    case .alertFirstButtonReturn:
      if let url = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")
      {
        NSWorkspace.shared.open(url)
      }
    case .alertThirdButtonReturn: confirmRepair()
    default: break
    }
  }

  private static func confirmRepair() {
    guard app.pins.isEmpty, app.panels.isEmpty else {
      alert("请先保存并关闭贴图和识别窗口", "修复完成后需要退出咔嚓。关闭这些窗口后，再从菜单栏打开「屏幕录制权限」。")
      return
    }
    let confirm = NSAlert()
    confirm.alertStyle = .warning
    confirm.messageText = "重置咔嚓的屏幕录制权限并退出？"
    confirm.informativeText = """
      只会清除当前用户对咔嚓的屏幕录制选择。其他应用和权限不受影响。

      成功后访达将选中当前应用。双击重新打开，按 \(shortcut())，在系统提示中重新允许。
      """
    confirm.addButton(withTitle: "取消")
    confirm.addButton(withTitle: "重置并退出").hasDestructiveAction = true
    guard
      let arguments = resetArguments(
        confirmed: confirm.runModal() == .alertSecondButtonReturn,
        granted: CGPreflightScreenCaptureAccess(), bundleID: Bundle.main.bundleIdentifier)
    else { return }

    let command = Process()
    command.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
    command.arguments = arguments
    command.standardOutput = FileHandle.nullDevice
    command.standardError = FileHandle.nullDevice
    command.terminationHandler = { process in
      let success = process.terminationReason == .exit && process.terminationStatus == 0
      DispatchQueue.main.async {
        app.busy = false
        if success {
          NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
          NSApp.terminate(nil)
        } else {
          alert("未能重置权限", "请先退出咔嚓，再到系统设置中移除旧的咔嚓条目，然后重新打开咔嚓。")
        }
      }
    }
    app.busy = true
    do { try command.run() } catch {
      app.busy = false
      alert("未能重置权限", error.localizedDescription)
    }
  }

  // Never fall back to a service-wide reset, even when launched outside an app bundle.
  static func resetArguments(confirmed: Bool, granted: Bool, bundleID: String?) -> [String]? {
    guard confirmed, !granted, let bundleID,
      bundleID.range(of: "^[A-Za-z0-9-]+([.][A-Za-z0-9-]+)+$", options: .regularExpression) != nil
    else { return nil }
    return ["reset", "ScreenCapture", bundleID]
  }
}
