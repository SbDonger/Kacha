import AppKit

final class AnnotationEditor: NSTextView {
  var area = CGRect.zero
  var anchor = CGPoint.zero
  let style = Mark(tool: .text, points: [])
  convenience init(at p: CGPoint, in area: CGRect) {
    self.init(frame: CGRect(x: 0, y: 0, width: 80, height: 30))
    self.area = area
    self.anchor = p
    isRichText = false
    drawsBackground = false
    focusRingType = .none
    isHorizontallyResizable = false
    isVerticallyResizable = false
    textContainerInset = .zero
    textContainer?.lineFragmentPadding = 0
    textContainer?.widthTracksTextView = true
    textContainer?.maximumNumberOfLines = 1
    font = style.attributes[.font] as? NSFont
    textColor = style.color
    insertionPointColor = style.color
    typingAttributes = style.attributes
    fit()
  }
  func fit() {
    let size = ((string.isEmpty ? "M" : string) as NSString).size(withAttributes: style.attributes)
    let width = min(area.width, max(72, ceil(size.width) + 8))
    let height = ceil(size.height)
    let x = max(area.minX, min(anchor.x, area.maxX - width))
    let y = max(area.minY, min(round(anchor.y - height / 2), area.maxY - height))
    frame = CGRect(x: x, y: y, width: width, height: height)
    superview?.needsDisplay = true
  }
  override func didChangeText() {
    super.didChangeText()
    fit()
  }
  override func insertNewline(_ sender: Any?) { (superview as? Canvas)?.finishText() }
  override func cancelOperation(_ sender: Any?) {
    if let c = superview as? Canvas {
      c.field = nil
      removeFromSuperview()
      c.window?.makeFirstResponder(c)
      c.needsDisplay = true
    }
  }
}
