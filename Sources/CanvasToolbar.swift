import AppKit

enum CaptureOutput: Equatable {
  case recognize, pin, save, copy
}

enum ToolbarAction: Equatable {
  case tool(Tool)
  case output(CaptureOutput)
  case undo, redo, cancel
  case color(Int)
  case lineWidth(Int)
  case fontSize(Int)
}

private final class ToolbarButton: NSButton {
  let command: ToolbarAction
  init(_ command: ToolbarAction, _ label: String, symbol: String? = nil) {
    self.command = command
    super.init(frame: .zero)
    isBordered = false
    wantsLayer = true
    layer?.cornerRadius = 6
    toolTip = label
    setAccessibilityLabel(label)
    if let symbol, let icon = NSImage(systemSymbolName: symbol, accessibilityDescription: label) {
      title = ""
      image = icon
      imagePosition = .imageOnly
    } else {
      title = label
    }
  }
  required init?(coder: NSCoder) { fatalError() }
}

final class CanvasToolbar: NSView {
  var onAction: ((ToolbarAction) -> Void)?
  private let buttons: [ToolbarButton] = [
    ToolbarButton(.tool(.move), "移动或选择标注", symbol: "cursorarrow"),
    ToolbarButton(.tool(.box), "矩形", symbol: "rectangle"),
    ToolbarButton(.tool(.oval), "椭圆", symbol: "circle"),
    ToolbarButton(.tool(.arrow), "箭头", symbol: "arrow.up.right"),
    ToolbarButton(.tool(.pen), "画笔", symbol: "pencil"),
    ToolbarButton(.tool(.text), "文字", symbol: "textformat"),
    ToolbarButton(.tool(.mosaic), "马赛克", symbol: "squareshape.split.3x3"),
    ToolbarButton(.tool(.number), "编号", symbol: "1.circle"),
    ToolbarButton(.output(.recognize), "识别文字 O", symbol: "text.viewfinder"),
    ToolbarButton(.output(.pin), "贴图 P", symbol: "pin"),
    ToolbarButton(.undo, "撤销 ⌘Z", symbol: "arrow.uturn.backward"),
    ToolbarButton(.redo, "重做 ⇧⌘Z", symbol: "arrow.uturn.forward"),
    ToolbarButton(.output(.save), "保存 ⌘S", symbol: "square.and.arrow.down"),
    ToolbarButton(.cancel, "取消 Esc", symbol: "xmark"),
    ToolbarButton(.output(.copy), "复制 ⌘C", symbol: "checkmark"),
  ]
  private let colors = palette.indices.map { ToolbarButton(.color($0), colorNames[$0]) }
  private let sizes = fontSizes.map { ToolbarButton(.fontSize($0), "\($0) pt") }
  private let widths = zip(lineWidths, widthNames).map { ToolbarButton(.lineWidth($0), $1) }

  init() {
    super.init(frame: .zero)
    isHidden = true
    wantsLayer = true
    appearance = NSAppearance(named: .darkAqua)
    layer?.backgroundColor = NSColor(white: 0.11, alpha: 0.98).cgColor
    layer?.cornerRadius = 11
    layer?.borderColor = NSColor.white.withAlphaComponent(0.2).cgColor
    layer?.borderWidth = 0.5
    for button in buttons + colors + widths + sizes {
      button.target = self
      button.action = #selector(pressed(_:))
      addSubview(button)
    }
    for (i, b) in colors.enumerated() {
      b.title = ""
      b.layer?.backgroundColor = palette[i].cgColor
      b.layer?.borderColor = NSColor.systemCyan.cgColor
    }
  }
  required init?(coder: NSCoder) { fatalError() }

  @objc private func pressed(_ button: ToolbarButton) {
    onAction?(button.command)
  }

  // Selection changes usually move the same toolbar. Do not rebuild or restyle
  // its buttons unless the active tool, preferences, available width or history changed.
  private struct Configuration: Equatable {
    let width: CGFloat
    let tool: Tool
    let undo, redo: Bool
    let color, fontSize, lineWidth: Int
  }
  private var lastConfiguration: Configuration?

  func update(selection r: CGRect, in bounds: CGRect, tool: Tool, undo: Bool, redo: Bool) {
    isHidden = r.isEmpty
    guard !isHidden else { return }
    let font = tool == .number || tool == .text
    let showsColors = tool != .move && tool != .mosaic
    let extra = tool != .move
    let width = min(CGFloat(buttons.count) * 34 + 10, bounds.width)
    let height: CGFloat = extra ? 82 : 42
    let gap: CGFloat = 8
    let y: CGFloat
    if r.minY >= height + gap {
      y = r.minY - height - gap
    } else if r.maxY + height + gap <= bounds.height {
      y = r.maxY + gap
    } else {
      y = r.minY + gap
    }
    frame = CGRect(
      x: max(0, min(bounds.width - width, r.maxX - width)), y: min(bounds.height - height, y),
      width: width, height: height)

    let configuration = Configuration(
      width: width, tool: tool, undo: undo, redo: redo,
      color: prefs.integer(forKey: "color"), fontSize: prefs.integer(forKey: "font"),
      lineWidth: prefs.integer(forKey: "width"))
    guard configuration != lastConfiguration else { return }
    lastConfiguration = configuration
    let slot = (width - 10) / CGFloat(buttons.count)
    for (i, b) in buttons.enumerated() {
      b.frame = CGRect(x: 5 + CGFloat(i) * slot, y: height - 37, width: slot - 2, height: 32)
      let selected = b.command == .tool(tool)
      b.layer?.backgroundColor =
        selected ? NSColor.systemCyan.withAlphaComponent(0.18).cgColor : nil
      switch b.command {
      case .undo: b.isEnabled = undo
      case .redo: b.isEnabled = redo
      default: break
      }
      switch b.command {
      case .output(.copy): b.contentTintColor = .systemGreen
      case .cancel: b.contentTintColor = .systemRed
      default: b.contentTintColor = selected ? .systemCyan : .white
      }
    }
    let half = width / 2
    for (i, b) in colors.enumerated() {
      b.isHidden = !showsColors
      let slot = (half - 8) / CGFloat(colors.count)
      let size = min(20, slot - 2)
      b.frame = CGRect(
        x: 6 + slot * (CGFloat(i) + 0.5) - size / 2, y: 20 - size / 2, width: size, height: size)
      b.layer?.cornerRadius = size / 2
      b.layer?.borderWidth = i == configuration.color ? 3 : 0
    }
    for b in widths { b.isHidden = !extra || font }
    for b in sizes { b.isHidden = !font }
    let controls = font ? sizes : widths
    let start = showsColors ? half : 5
    let space = (width - start - 5) / CGFloat(controls.count)
    let current: ToolbarAction =
      font ? .fontSize(configuration.fontSize) : .lineWidth(configuration.lineWidth)
    for (i, b) in controls.enumerated() {
      b.frame = CGRect(x: start + space * CGFloat(i), y: 5, width: space - 1, height: 30)
      b.contentTintColor = b.command == current ? .systemCyan : .white
    }
  }
}
