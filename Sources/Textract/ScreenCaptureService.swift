import AppKit
import ScreenCaptureKit
import CoreGraphics

// MARK: - Screen Capture Service
enum ScreenCaptureService {

    static func hasPermission() -> Bool {
        CGPreflightScreenCaptureAccess()
    }

    static func requestPermission() {
        CGRequestScreenCaptureAccess()
    }

    /// Captures a region `rect` (in display logical points, top-left origin) from the given display.
    static func capture(display: CGDirectDisplayID, rect: CGRect, scale: CGFloat = 2.0) async -> CGImage? {
        // Method 1: ScreenCaptureKit
        if let scImage = await captureWithSCK(display: display, rect: rect, scale: scale) {
            return scImage
        }

        // Method 2: Fallback using CoreGraphics (CGDisplayCreateImageForRect)
        return captureWithCG(display: display, rect: rect)
    }

    private static func captureWithSCK(display: CGDirectDisplayID, rect: CGRect, scale: CGFloat) async -> CGImage? {
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
            guard let scDisplay = content.displays.first(where: { $0.displayID == display }) else {
                return nil
            }

            let filter = SCContentFilter(display: scDisplay, excludingWindows: [])
            let config = SCStreamConfiguration()
            config.sourceRect = rect
            config.width = max(1, Int(rect.width * scale))
            config.height = max(1, Int(rect.height * scale))
            config.showsCursor = false
            config.captureResolution = .best
            config.colorSpaceName = CGColorSpace.displayP3 as CFString

            let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
            return image
        } catch {
            return nil
        }
    }

    private static func captureWithCG(display: CGDirectDisplayID, rect: CGRect) -> CGImage? {
        return CGDisplayCreateImage(display, rect: rect)
    }
}
