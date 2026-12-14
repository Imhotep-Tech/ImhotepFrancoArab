import AppKit
import SwiftUI

/// Imhotep Tech visual design tokens for the Imhotep FrancoArab product family.
public enum ImhotepTheme {
    // Core palette derived from the Imhotep Tech emblem
    public static let navyHex = 0x253041
    public static let navyElevatedHex = 0x2F3D52
    public static let goldHex = 0xC9A65B
    public static let goldBrightHex = 0xDFBD72
    public static let ivoryHex = 0xF3EFE6
    public static let sandHex = 0x9AA5B4

    public static let navy = Color(hex: navyHex)
    public static let navyElevated = Color(hex: navyElevatedHex)
    public static let gold = Color(hex: goldHex)
    public static let goldBright = Color(hex: goldBrightHex)
    public static let ivory = Color(hex: ivoryHex)
    public static let sand = Color(hex: sandHex)

    public static let nsNavy = NSColor(hex: navyHex)
    public static let nsGold = NSColor(hex: goldHex)

    /// Generates the minimalist geometric Imhotep menu bar icon:
    /// a subtle pyramid chevron framing the Arabic letter 'ع'.
    /// Monochrome template when idle; illuminated Egyptian Gold when active.
    @MainActor
    public static func menuBarIcon(active: Bool) -> NSImage {
        let size = NSSize(width: 22, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            let strokeColor: NSColor = active ? nsGold : NSColor.labelColor
            strokeColor.setStroke()
            strokeColor.setFill()

            // Top pyramid chevron
            let topChevron = NSBezierPath()
            topChevron.move(to: NSPoint(x: 3.5, y: 14.5))
            topChevron.line(to: NSPoint(x: 11.0, y: 17.2))
            topChevron.line(to: NSPoint(x: 18.5, y: 14.5))
            topChevron.lineWidth = 1.35
            topChevron.lineCapStyle = .round
            topChevron.lineJoinStyle = .miter
            topChevron.stroke()

            // Bottom pyramid chevron
            let bottomChevron = NSBezierPath()
            bottomChevron.move(to: NSPoint(x: 3.5, y: 3.5))
            bottomChevron.line(to: NSPoint(x: 11.0, y: 0.8))
            bottomChevron.line(to: NSPoint(x: 18.5, y: 3.5))
            bottomChevron.lineWidth = 1.35
            bottomChevron.lineCapStyle = .round
            bottomChevron.lineJoinStyle = .miter
            bottomChevron.stroke()

            // Center Arabic 'ع' glyph
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 11.5, weight: .bold),
                .foregroundColor: strokeColor
            ]
            let glyph = NSAttributedString(string: "ع", attributes: attrs)
            let textSize = glyph.size()
            let textOrigin = NSPoint(
                x: (rect.width - textSize.width) / 2.0,
                y: (rect.height - textSize.height) / 2.0 + 0.5
            )
            glyph.draw(at: textOrigin)
            return true
        }
        // Template image adapts to light/dark menu bar when idle; gold stays vivid when active
        image.isTemplate = !active
        return image
    }
}

public extension Color {
    init(hex: Int, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

public extension NSColor {
    convenience init(hex: Int, alpha: CGFloat = 1.0) {
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        self.init(srgbRed: r, green: g, blue: b, alpha: alpha)
    }
}
