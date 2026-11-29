import AppKit

// MARK: - Entry Point
// Maintain a strong reference so ARC never deallocates the delegate.
private var strongDelegate: AppDelegate?

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
strongDelegate = delegate
app.delegate = delegate
app.run()
