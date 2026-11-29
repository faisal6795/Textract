import AppKit
import Carbon

// MARK: - AppDelegate
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {

    private var statusItem: NSStatusItem?
    private var hotkey: HotkeyManager?
    private var overlayController: SelectionOverlayController?
    private var lastResultItem: NSMenuItem?
    private var copyLastItem: NSMenuItem?
    private var launchAtLoginItem: NSMenuItem?
    private var previousApp: NSRunningApplication?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        setupHotkey()
    }

    // MARK: - Menu Bar

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        guard let button = statusItem?.button else { return }

        // Bolder symbol configuration for crisp visibility
        let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .bold)
        button.image = NSImage(systemSymbolName: "text.viewfinder", accessibilityDescription: "Textract")?
            .withSymbolConfiguration(config)
        button.toolTip = "Textract — Click or press ⌘⇧O to capture text"
        button.action = #selector(statusItemClicked)
        button.target = self

        buildMenu()
    }

    private func buildMenu() {
        let menu = NSMenu()
        menu.minimumWidth = 260
        menu.delegate = self

        // Header branding
        let headerItem = NSMenuItem()
        let headerView = MenuHeaderView()
        headerItem.view = headerView
        menu.addItem(headerItem)
        menu.addItem(.separator())

        // Primary action: Capture Text
        let captureItem = NSMenuItem(
            title: "Capture Text  ⌘⇧O",
            action: #selector(startCapture),
            keyEquivalent: ""
        )
        captureItem.target = self
        captureItem.image = menuIcon("text.viewfinder", weight: .semibold)
        menu.addItem(captureItem)

        menu.addItem(.separator())

        // History Section Header
        let sectionLabel = NSMenuItem(title: "HISTORY", action: #selector(openHistory), keyEquivalent: "")
        sectionLabel.target = self
        sectionLabel.attributedTitle = attributed("HISTORY",
            font: .systemFont(ofSize: 10, weight: .bold),
            color: .tertiaryLabelColor)
        menu.addItem(sectionLabel)

        // Last result item (clickable to open history panel)
        let resultItem = NSMenuItem(title: "— nothing captured yet —", action: #selector(openHistory), keyEquivalent: "")
        resultItem.target = self
        resultItem.image = menuIcon("clock", weight: .medium)
        lastResultItem = resultItem
        menu.addItem(resultItem)

        // Copy Last Result
        let copyLastItem = NSMenuItem(title: "Copy Last Result", action: #selector(copyLast), keyEquivalent: "")
        copyLastItem.target = self
        copyLastItem.image = menuIcon("doc.on.doc", weight: .medium)
        copyLastItem.isEnabled = HistoryManager.shared.lastItem != nil
        self.copyLastItem = copyLastItem
        menu.addItem(copyLastItem)

        // Show All History
        let showHistoryItem = NSMenuItem(title: "Browse History Panel...", action: #selector(openHistory), keyEquivalent: "h")
        showHistoryItem.target = self
        showHistoryItem.image = menuIcon("list.bullet.rectangle.portrait", weight: .medium)
        menu.addItem(showHistoryItem)

        menu.addItem(.separator())

        // Preferences: Launch at Login
        let loginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        loginItem.target = self
        loginItem.state = LoginItemManager.isEnabled ? .on : .off
        self.launchAtLoginItem = loginItem
        menu.addItem(loginItem)

        menu.addItem(.separator())

        // Quit
        let quitItem = NSMenuItem(title: "Quit Textract", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quitItem.target = NSApp
        quitItem.image = menuIcon("power", weight: .medium)
        menu.addItem(quitItem)

        statusItem?.menu = menu
        refreshMenuState()
    }

    @objc private func statusItemClicked() { }

    func menuWillOpen(_ menu: NSMenu) {
        refreshMenuState()
    }

    private func refreshMenuState() {
        if let last = HistoryManager.shared.lastItem {
            let singleLine = last.text.replacingOccurrences(of: "\n", with: " ")
            let preview = singleLine.count > 34 ? String(singleLine.prefix(31)) + "…" : singleLine
            lastResultItem?.title = preview
            lastResultItem?.toolTip = "Click to open History: \"\(singleLine)\""
            copyLastItem?.isEnabled = true
        } else {
            lastResultItem?.title = "— nothing captured yet —"
            lastResultItem?.toolTip = nil
            copyLastItem?.isEnabled = false
        }

        launchAtLoginItem?.state = LoginItemManager.isEnabled ? .on : .off
    }

    // MARK: - Hotkey

    private func setupHotkey() {
        hotkey = HotkeyManager(modifiers: [.command, .shift], keyCode: UInt32(kVK_ANSI_O)) { [weak self] in
            DispatchQueue.main.async { self?.startCapture() }
        }
    }

    // MARK: - Capture Flow

    @objc func startCapture() {
        // Remember frontmost application before overlay activates
        let frontApp = NSWorkspace.shared.frontmostApplication
        if frontApp != NSRunningApplication.current {
            previousApp = frontApp
        }

        // Check screen recording permission
        guard ScreenCaptureService.hasPermission() else {
            ScreenCaptureService.requestPermission()
            showPermissionAlert()
            return
        }

        // Dismiss any existing overlay
        overlayController?.dismiss()

        let controller = SelectionOverlayController()
        overlayController = controller
        controller.onSelection = { [weak self] display, rect, scale in
            Task { @MainActor [weak self] in
                self?.overlayController = nil
                await self?.performCapture(display: display, rect: rect, scale: scale)
            }
        }
        controller.onCancel = { [weak self] in
            self?.overlayController = nil
            self?.restorePreviousAppFocus()
        }
        controller.present()
    }

    @MainActor
    private func performCapture(display: CGDirectDisplayID, rect: CGRect, scale: CGFloat) async {
        // Allow WindowServer a brief moment to remove the overlay window from screen
        try? await Task.sleep(nanoseconds: 60_000_000)

        // 1. Capture screenshot of selected region
        guard let cgImage = await ScreenCaptureService.capture(display: display, rect: rect, scale: scale) else {
            restorePreviousAppFocus()
            HUDToastWindow.show(icon: "xmark.circle.fill", iconColor: .systemRed,
                                title: "Capture Failed",
                                subtitle: "Could not capture the selected region.")
            return
        }

        // 2. Run OCR
        let text = await OCREngine.recognize(image: cgImage)

        if text.isEmpty {
            restorePreviousAppFocus()
            HUDToastWindow.show(icon: "text.badge.xmark", iconColor: .systemOrange,
                                title: "No Text Found",
                                subtitle: "No readable text detected in that area.")
            return
        }

        // 3. Copy to clipboard
        ClipboardService.copy(text)

        // 4. Record to persistent history
        HistoryManager.shared.add(text: text)

        // 5. Return focus immediately to previous app
        restorePreviousAppFocus()

        // 6. Refresh menu state
        refreshMenuState()

        // 7. Show HUD toast
        let preview = text.replacingOccurrences(of: "\n", with: " ")
        let truncated = preview.count > 45 ? String(preview.prefix(42)) + "…" : preview
        HUDToastWindow.show(icon: "checkmark.circle.fill", iconColor: .systemGreen,
                            title: "Copied to Clipboard",
                            subtitle: truncated)
    }

    private func restorePreviousAppFocus() {
        if let previousApp = self.previousApp, previousApp != NSRunningApplication.current {
            if #available(macOS 14.0, *) {
                previousApp.activate()
            } else {
                previousApp.activate(options: [.activateIgnoringOtherApps])
            }
        }
        self.previousApp = nil
    }

    // MARK: - History & Actions

    @objc private func openHistory() {
        HistoryWindowController.shared.show()
    }

    @objc private func copyLast() {
        guard let last = HistoryManager.shared.lastItem else { return }
        ClipboardService.copy(last.text)
        HUDToastWindow.show(icon: "checkmark.circle.fill", iconColor: .systemGreen,
                            title: "Re-copied to Clipboard",
                            subtitle: nil)
    }

    @objc private func toggleLaunchAtLogin() {
        let currentlyEnabled = LoginItemManager.isEnabled
        let newState = LoginItemManager.setEnabled(!currentlyEnabled)
        launchAtLoginItem?.state = newState ? .on : .off
    }

    // MARK: - Permission Alert

    private func showPermissionAlert() {
        let alert = NSAlert()
        alert.messageText = "Screen Recording Permission Required"
        alert.informativeText = "Textract needs Screen Recording access to read text from your screen.\n\nPlease enable Textract in System Settings → Privacy & Security → Screen & System Audio Recording."
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Cancel")
        alert.alertStyle = .warning
        if alert.runModal() == .alertFirstButtonReturn {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                NSWorkspace.shared.open(url)
            }
        }
    }

    // MARK: - Helpers

    private func menuIcon(_ name: String, weight: NSFont.Weight = .regular) -> NSImage? {
        let cfg = NSImage.SymbolConfiguration(pointSize: 13, weight: weight)
        return NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(cfg)
    }

    private func attributed(_ string: String, font: NSFont, color: NSColor) -> NSAttributedString {
        NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: color])
    }
}
