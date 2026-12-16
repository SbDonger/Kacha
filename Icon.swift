import AppKit

let sourcePath = "docs/IconSource.png"
guard let source = NSImage(contentsOfFile: sourcePath),
  let sourceImage = source.cgImage(forProposedRect: nil, context: nil, hints: nil)
else {
  fatalError("无法读取图标源文件：\(sourcePath)")
}
let folder = "build/Kacha.iconset"
try? FileManager.default.removeItem(atPath: folder)
try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
let sourceWidth = CGFloat(sourceImage.width)
let sourceHeight = CGFloat(sourceImage.height)
for n in [16, 32, 128, 256, 512] {
  for s in [1, 2] {
    let size = n * s
    let context = CGContext(
      data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
      space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.clear(CGRect(x: 0, y: 0, width: size, height: size))
    context.interpolationQuality = .high
    let scale = min(CGFloat(size) / sourceWidth, CGFloat(size) / sourceHeight)
    let drawWidth = sourceWidth * scale
    let drawHeight = sourceHeight * scale
    context.draw(
      sourceImage,
      in: CGRect(
        x: (CGFloat(size) - drawWidth) / 2, y: (CGFloat(size) - drawHeight) / 2,
        width: drawWidth, height: drawHeight))
    let rep = NSBitmapImageRep(cgImage: context.makeImage()!)
    try rep.representation(using: .png, properties: [:])!.write(
      to: URL(fileURLWithPath: "\(folder)/icon_\(n)x\(n)\(s==1 ? "" : "@2x").png"))
  }
}
