import AppKit

// Immutable TextKit layout for measurement, hit testing and final drawing.
// Coordinates inside the container are top-down, unlike the screenshot canvas.
final class AnnotationLayout: Equatable {
  static func == (lhs: AnnotationLayout, rhs: AnnotationLayout) -> Bool { lhs === rhs }
  private let storage: NSTextStorage
  private let manager = NSLayoutManager()
  private let container: NSTextContainer
  let size: CGSize
  let fits: Bool

  init(text: String, style: Mark, area: CGSize) {
    let content = text.isEmpty ? "M" : text
    let natural = (content as NSString).size(withAttributes: style.attributes)
    let width = min(area.width, max(72, ceil(natural.width) + 8))
    storage = NSTextStorage(string: content, attributes: style.attributes)
    container = NSTextContainer(size: CGSize(width: width, height: area.height + style.size * 2))
    container.lineFragmentPadding = 0
    manager.addTextContainer(container)
    storage.addLayoutManager(manager)
    manager.ensureLayout(for: container)
    let used = manager.usedRect(for: container)
    let height = ceil(max(used.maxY, manager.extraLineFragmentRect.maxY))
    size = CGSize(width: width, height: height)
    let range = manager.characterRange(
      forGlyphRange: manager.glyphRange(for: container), actualGlyphRange: nil)
    fits = NSMaxRange(range) == storage.length && used.maxX <= width && height <= area.height
  }

  func draw(at origin: CGPoint) {
    guard let context = NSGraphicsContext.current?.cgContext else { return }
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    context.translateBy(x: origin.x, y: origin.y + size.height)
    context.scaleBy(x: 1, y: -1)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
    manager.drawGlyphs(forGlyphRange: manager.glyphRange(for: container), at: .zero)
  }
}

final class AnnotationEditor: NSTextView {
  private var area = CGRect.zero
  private var anchor = CGPoint.zero
  let style = Mark(tool: .text, points: [])
  private var canvas: Canvas? { superview as? Canvas }
  static let overflowMessage = "选区放不下这些文字，请缩短内容、减小字号或扩大选区。"

  convenience init(at p: CGPoint, in area: CGRect) {
    // Use the same layout engine as AnnotationLayout, including fallback font metrics.
    self.init(usingTextLayoutManager: false)
    self.area =
      area.width > 24 && area.height > style.size * 1.6 ? area.insetBy(dx: 6, dy: 4) : area
    self.anchor = p
    isRichText = false
    drawsBackground = false
    focusRingType = .none
    isHorizontallyResizable = false
    isVerticallyResizable = false
    textContainerInset = .zero
    textContainer?.lineFragmentPadding = 0
    textContainer?.widthTracksTextView = true
    textContainer?.heightTracksTextView = false
    textContainer?.size = CGSize(width: area.width, height: area.height + style.size * 2)
    font = style.attributes[.font] as? NSFont
    textColor = style.color
    insertionPointColor = style.color
    typingAttributes = style.attributes

  }

  @discardableResult func fit() -> AnnotationLayout {
    let layout = AnnotationLayout(text: string, style: style, area: area.size)
    let width = layout.size.width
    let height = min(area.height, layout.size.height)
    let x = max(area.minX, min(anchor.x, area.maxX - width))
    let y = max(area.minY, min(round(anchor.y - height / 2), area.maxY - height))
    frame = CGRect(x: x, y: y, width: width, height: height)
    canvas?.notice = layout.fits ? nil : Self.overflowMessage
    return layout
  }

  override func shouldChangeText(in range: NSRange, replacementString text: String?) -> Bool {
    guard super.shouldChangeText(in: range, replacementString: text) else { return false }
    // Let an input method compose marked text. Validate again at commit.
    guard let text, !text.isEmpty, !hasMarkedText(), range.location != NSNotFound,
      NSMaxRange(range) <= (string as NSString).length
    else { return true }
    let proposed = (string as NSString).replacingCharacters(in: range, with: text)
    guard AnnotationLayout(text: proposed, style: style, area: area.size).fits else {
      canvas?.notice = Self.overflowMessage
      return false
    }
    return true
  }
  override func didChangeText() {
    super.didChangeText()
    fit()
  }
  override func insertNewline(_ sender: Any?) { canvas?.finishText() }
  override func cancelOperation(_ sender: Any?) { canvas?.cancelText() }
}
