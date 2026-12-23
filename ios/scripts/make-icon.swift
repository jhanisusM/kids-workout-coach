// Draws the 1024x1024 app icon: a gold star on the app's purple
// gradient. Run from ios/: swift scripts/make-icon.swift
import AppKit

let size: CGFloat = 1024
let out = "KidsWorkoutCoach/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"
// Opaque RGB (App Store icons may not have transparency).
let ctx = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

// Background: violet to indigo, like the site's buttons.
let colors = [NSColor(red: 0.55, green: 0.36, blue: 0.96, alpha: 1).cgColor,
              NSColor(red: 0.30, green: 0.11, blue: 0.58, alpha: 1).cgColor] as CFArray
let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: size), end: CGPoint(x: size, y: 0), options: [])

// A big gold star: the same reward the week view gives.
let star = CGMutablePath()
for n in 0..<10 {
    let angle = CGFloat.pi / 2 + CGFloat(n) * CGFloat.pi / 5
    let radius: CGFloat = n % 2 == 0 ? 370 : 165
    let point = CGPoint(x: 512 + cos(angle) * radius, y: 490 + sin(angle) * radius)
    if n == 0 { star.move(to: point) } else { star.addLine(to: point) }
}
star.closeSubpath()
ctx.setLineJoin(.round)
ctx.setLineWidth(60)
ctx.setStrokeColor(NSColor(red: 1, green: 0.82, blue: 0.25, alpha: 1).cgColor)
ctx.setFillColor(NSColor(red: 1, green: 0.82, blue: 0.25, alpha: 1).cgColor)
ctx.addPath(star)
ctx.drawPath(using: .fillStroke)

let png = NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
try! png.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
