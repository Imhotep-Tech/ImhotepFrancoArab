import AppKit
import ApplicationServices
import Foundation

/// Locates the active text cursor (caret) on screen using the macOS Accessibility API,
/// with Chromium/Electron AXManualAccessibility support and a reliable mouse-cursor fallback.
@MainActor
enum CaretLocator {
    /// Returns the screen-coordinate anchor point (in AppKit bottom-left coordinates)
    /// directly below the current text caret, or near the mouse cursor if unavailable.
    static func caretAnchorPoint() -> NSPoint {
        if let axRect = accessibilityCaretRect() {
            return convertAXRectToAppKitAnchor(axRect)
        }
        // Fallback: anchor neatly near the current mouse cursor (never jump to screen corner!)
        let mouse = NSEvent.mouseLocation
        return NSPoint(x: mouse.x + 12, y: mouse.y - 18)
    }

    /// Clamps a panel frame to remain completely inside the active screen's visible frame.
    static func clampedOrigin(for panelSize: NSSize, near anchor: NSPoint) -> NSPoint {
        let screen = NSScreen.screens.first(where: { $0.frame.contains(anchor) })
            ?? NSScreen.main
            ?? NSScreen.screens.first

        guard let visible = screen?.visibleFrame else {
            return NSPoint(x: anchor.x, y: anchor.y - panelSize.height)
        }

        var x = anchor.x
        var y = anchor.y - panelSize.height - 6 // Directly below the writing line

        // Flip above the caret if not enough room below
        if y < visible.minY + 8 {
            y = anchor.y + 26
        }
        if x + panelSize.width > visible.maxX - 8 {
            x = visible.maxX - panelSize.width - 8
        }
        if x < visible.minX + 8 {
            x = visible.minX + 8
        }
        if y + panelSize.height > visible.maxY - 8 {
            y = visible.maxY - panelSize.height - 8
        }

        return NSPoint(x: x, y: y)
    }

    /// Enables `AXManualAccessibility` on the frontmost app so Chromium/Electron apps
    /// (Chrome, VS Code, Slack, Discord, etc.) expose real text caret bounds.
    private static func enableManualAccessibilityIfNeeded() {
        guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else { return }
        let appElement = AXUIElementCreateApplication(pid)
        AXUIElementSetAttributeValue(appElement, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    }

    private static func accessibilityCaretRect() -> CGRect? {
        enableManualAccessibilityIfNeeded()

        // Prefer querying focused element from the frontmost app directly (more reliable than systemWide)
        var focusedRef: CFTypeRef?
        if let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier {
            let appEl = AXUIElementCreateApplication(pid)
            _ = AXUIElementCopyAttributeValue(appEl, kAXFocusedUIElementAttribute as CFString, &focusedRef)
        }
        if focusedRef == nil {
            let systemWide = AXUIElementCreateSystemWide()
            _ = AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focusedRef)
        }

        guard let focusedRef else { return nil }
        // swiftlint:disable:next force_cast
        let element = focusedRef as! AXUIElement

        var rangeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeRef) == .success,
              let rangeRef,
              CFGetTypeID(rangeRef) == AXValueGetTypeID()
        else {
            return nil
        }

        // 1. Try exact selected text range
        if let rect = boundsForRange(element: element, rangeRef: rangeRef), isValidCaretRect(rect) {
            return rect
        }

        // 2. Classic macOS IME fallback: when range is zero-length at end of text,
        //    WebKit/Electron/Notes sometimes return (0,0,0,0). Query the preceding 1-char range
        //    and anchor at its right edge (maxX).
        var cfRange = CFRange(location: 0, length: 0)
        // swiftlint:disable:next force_cast
        if AXValueGetValue(rangeRef as! AXValue, .cfRange, &cfRange), cfRange.location > 0 {
            var prevRange = CFRange(location: cfRange.location - 1, length: 1)
            if let prevRangeVal = AXValueCreate(.cfRange, &prevRange),
               let prevRect = boundsForRange(element: element, rangeRef: prevRangeVal),
               isValidCaretRect(prevRect) {
                return CGRect(x: prevRect.maxX, y: prevRect.origin.y, width: 2, height: prevRect.height)
            }
        }

        return nil
    }

    private static func boundsForRange(element: AXUIElement, rangeRef: CFTypeRef) -> CGRect? {
        var boundsRef: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXBoundsForRangeParameterizedAttribute as CFString,
            rangeRef,
            &boundsRef
        ) == .success,
              let boundsRef,
              CFGetTypeID(boundsRef) == AXValueGetTypeID()
        else {
            return nil
        }

        // swiftlint:disable:next force_cast
        let axValue = boundsRef as! AXValue
        var rect = CGRect.zero
        guard AXValueGetValue(axValue, .cgRect, &rect) else {
            return nil
        }
        return rect
    }

    /// Rejects bogus/empty/full-window rects that apps return when caret geometry isn't exposed.
    private static func isValidCaretRect(_ rect: CGRect) -> Bool {
        guard rect.origin.x.isFinite,
              rect.origin.y.isFinite,
              rect.size.width.isFinite,
              rect.size.height.isFinite
        else {
            return false
        }

        // Reject (0,0) empty rects
        if rect.origin.x == 0 && rect.origin.y == 0 && rect.size.width == 0 && rect.size.height == 0 {
            return false
        }

        // Reject absurdly tall rects (whole window/document instead of a single line of text)
        if rect.size.height <= 0 || rect.size.height > 120 {
            return false
        }

        // Reject off-screen / sentinel coordinates
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 900
        let appKitPoint = NSPoint(x: rect.origin.x, y: primaryHeight - rect.origin.y)
        let onAnyScreen = NSScreen.screens.contains { $0.frame.insetBy(dx: -40, dy: -40).contains(appKitPoint) }
        return onAnyScreen
    }

    /// Accessibility coordinates use top-left origin relative to the primary display (screens[0]).
    /// AppKit uses bottom-left origin.
    private static func convertAXRectToAppKitAnchor(_ axRect: CGRect) -> NSPoint {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 900
        let lineHeight = min(max(axRect.height, 14), 48)
        let bottomY = primaryHeight - (axRect.origin.y + lineHeight)
        return NSPoint(x: axRect.origin.x, y: bottomY)
    }
}
