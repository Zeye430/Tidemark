import AppKit
import Foundation

// Three waves under a high-water line on a dark tile.
let size = 1024
let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()
NSColor(calibratedRed: 0.09, green: 0.10, blue: 0.12, alpha: 1).setFill()
NSBezierPath(roundedRect: NSRect(x: 48, y: 48, width: 928, height: 928), xRadius: 212, yRadius: 212).fill()

func wave(y: CGFloat, color: NSColor, width: CGFloat) {
    let path = NSBezierPath()
    path.lineWidth = width
    path.lineCapStyle = .round
    path.lineJoinStyle = .round
    let left: CGFloat = 220, right: CGFloat = 804, amplitude: CGFloat = 46
    path.move(to: NSPoint(x: left, y: y))
    let step = (right - left) / 4
    for index in 0..<4 {
        let start = left + CGFloat(index) * step
        let lift: CGFloat = index.isMultiple(of: 2) ? amplitude : -amplitude
        path.curve(to: NSPoint(x: start + step, y: y),
                   controlPoint1: NSPoint(x: start + step * 0.35, y: y + lift),
                   controlPoint2: NSPoint(x: start + step * 0.65, y: y + lift))
    }
    color.setStroke()
    path.stroke()
}

wave(y: 560, color: NSColor(calibratedRed: 0.45, green: 0.78, blue: 0.95, alpha: 1), width: 40)
wave(y: 430, color: NSColor(calibratedRed: 0.33, green: 0.60, blue: 0.86, alpha: 1), width: 40)
wave(y: 300, color: NSColor(calibratedRed: 0.24, green: 0.43, blue: 0.70, alpha: 1), width: 40)

// The tide mark: a short bright line above the highest wave.
let mark = NSBezierPath()
mark.lineWidth = 28
mark.lineCapStyle = .round
mark.move(to: NSPoint(x: 220, y: 720))
mark.line(to: NSPoint(x: 804, y: 720))
NSColor(calibratedRed: 0.96, green: 0.72, blue: 0.36, alpha: 1).setStroke()
mark.stroke()

image.unlockFocus()
let bitmap = NSBitmapImageRep(data: image.tiffRepresentation!)!
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
