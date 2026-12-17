import AppKit

// Draw each size directly from the vector representation. Converting to CGImage
// before resizing would bake in the source resolution.
let sourcePath = "docs/IconSource.svg"
guard let source = NSImage(contentsOfFile: sourcePath) else {
  fatalError("无法读取图标源文件 \(sourcePath)")
}
source.cacheMode = .never
let folder = "build/Kacha.iconset"
try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let size = points * scale
    guard
      let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0),
      let context = NSGraphicsContext(bitmapImageRep: rep)
    else { fatalError("无法创建图标画布") }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    source.draw(in: CGRect(x: 0, y: 0, width: size, height: size))
    NSGraphicsContext.restoreGraphicsState()
    let suffix = scale == 1 ? "" : "@2x"
    let file = "\(folder)/icon_\(points)x\(points)\(suffix).png"
    guard let data = rep.representation(using: .png, properties: [:]) else {
      fatalError("无法生成 \(file)")
    }
    try data.write(to: URL(fileURLWithPath: file))
  }
}
