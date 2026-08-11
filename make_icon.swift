import AppKit

// 生成 512x512 App 图标：深蓝圆角底 + 白色 ¥
let size: CGFloat = 512
let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()

let bg = NSBezierPath(roundedRect: NSRect(x: 16, y: 16, width: size - 32, height: size - 32),
                      xRadius: 110, yRadius: 110)
NSColor(calibratedRed: 0.10, green: 0.36, blue: 0.80, alpha: 1.0).setFill()
bg.fill()

let text = "¥" as NSString
let attrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 270, weight: .bold),
    .foregroundColor: NSColor.white
]
let textSize = text.size(withAttributes: attrs)
text.draw(at: NSPoint(x: (size - textSize.width) / 2, y: (size - textSize.height) / 2),
          withAttributes: attrs)

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    fatalError("icon render failed")
}
try! png.write(to: URL(fileURLWithPath: "AppIcon.png"))
print("AppIcon.png written")
