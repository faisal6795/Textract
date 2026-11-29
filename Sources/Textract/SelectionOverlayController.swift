import AppKit
import CoreGraphics

// MARK: - Selection Overlay Controller
final class SelectionOverlayController {

    var onSelection: ((CGDirectDisplayID, CGRect, CGFloat) -> Void)?
    var onCancel: (() -> Void)?

    private var windows: [SelectionOverlayWindow] = []
    private var isDismissed = false
    private var cursorPushed = false

    func present() {
        guard !isDismissed else { return }

        // Activate app so overlay can receive keyboard and mouse events
        NSApp.activate(ignoringOtherApps: true)

        for screen in NSScreen.screens {
            let win = SelectionOverlayWindow(screen: screen)
            win.selectionCompleted = { [weak self] displayID, rect, scale in
                self?.finish(displayID: displayID, rect: rect, scale: scale)
            }
            win.selectionCancelled = { [weak self] in
                self?.dismiss()
                self?.onCancel?()
            }
            win.makeKeyAndOrderFront(nil)
            windows.append(win)
        }

        if !cursorPushed {
            NSCursor.crosshair.push()
            cursorPushed = true
        }

        // Animate fade-in
        windows.forEach { w in
            w.alphaValue = 0
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.12
                w.animator().alphaValue = 1.0
            }
        }
    }

    func dismiss() {
        guard !isDismissed else { return }
        isDismissed = true

        if cursorPushed {
            NSCursor.pop()
            cursorPushed = false
        }

        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
    }

    private func finish(displayID: CGDirectDisplayID, rect: CGRect, scale: CGFloat) {
        dismiss()
        onSelection?(displayID, rect, scale)
    }
}

// MARK: - Selection Overlay Window
// Inherits from NSWindow with designated initializer override.
final class SelectionOverlayWindow: NSWindow {

    var selectionCompleted: ((CGDirectDisplayID, CGRect, CGFloat) -> Void)?
    var selectionCancelled: (() -> Void)?

    private let targetScreen: NSScreen
    private let overlayView: SelectionOverlayView

    init(screen: NSScreen) {
        self.targetScreen = screen
        self.overlayView = SelectionOverlayView(frame: NSRect(origin: .zero, size: screen.frame.size))

        // Call NSWindow's designated initializer directly
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        self.setFrame(screen.frame, display: true)
        self.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.screenSaverWindow)))
        self.backgroundColor = .clear
        self.isOpaque = false
        self.hasShadow = false
        self.ignoresMouseEvents = false
        self.alphaValue = 0
        self.contentView = overlayView
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        self.isReleasedWhenClosed = false

        overlayView.onComplete = { [weak self] rect in
            guard let self else { return }
            let displayID = self.targetScreen.displayID
            let scaleFactor = self.targetScreen.backingScaleFactor
            let screenHeight = self.targetScreen.frame.height

            // Convert AppKit (bottom-left origin) to ScreenCaptureKit logical display coordinates (top-left origin, in points)
            let captureX = rect.minX
            let captureY = max(0, screenHeight - rect.maxY)
            let logicalRect = CGRect(x: captureX, y: captureY, width: rect.width, height: rect.height)

            self.selectionCompleted?(displayID, logicalRect, scaleFactor)
        }

        overlayView.onCancel = { [weak self] in
            self?.selectionCancelled?()
        }
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

// MARK: - Selection Overlay View
final class SelectionOverlayView: NSView {

    var onComplete: ((NSRect) -> Void)?
    var onCancel: (() -> Void)?

    private var startPoint: NSPoint?
    private var currentRect: NSRect = .zero
    private var isDragging = false

    private let dimensionsLabel = NSTextField(labelWithString: "")

    override init(frame: NSRect) {
        super.init(frame: frame)
        setupLabel()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setupLabel() {
        dimensionsLabel.font = .monospacedSystemFont(ofSize: 11, weight: .semibold)
        dimensionsLabel.textColor = .white
        dimensionsLabel.backgroundColor = NSColor(white: 0.1, alpha: 0.75)
        dimensionsLabel.isBezeled = false
        dimensionsLabel.isEditable = false
        dimensionsLabel.isHidden = true
        dimensionsLabel.wantsLayer = true
        dimensionsLabel.layer?.cornerRadius = 5
        dimensionsLabel.layer?.masksToBounds = true
        addSubview(dimensionsLabel)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        guard let ctx = NSGraphicsContext.current?.cgContext else { return }

        // Full-screen dimmed backdrop
        ctx.setFillColor(NSColor.black.withAlphaComponent(0.35).cgColor)
        ctx.fill(bounds)

        guard isDragging, currentRect.width > 2, currentRect.height > 2 else { return }

        // Cut out selected region
        ctx.clear(currentRect)

        // Subtle glow border
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: 8, color: NSColor.white.withAlphaComponent(0.4).cgColor)
        let borderPath = CGPath(roundedRect: currentRect.insetBy(dx: 0.5, dy: 0.5),
                                cornerWidth: 3, cornerHeight: 3, transform: nil)
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.95).cgColor)
        ctx.setLineWidth(1.5)
        ctx.addPath(borderPath)
        ctx.strokePath()
        ctx.restoreGState()

        // Corner handles
        drawCornerHandles(ctx: ctx, rect: currentRect)
    }

    private func drawCornerHandles(ctx: CGContext, rect: CGRect) {
        let len: CGFloat = 12
        let lw: CGFloat  = 2.5
        ctx.setStrokeColor(NSColor.white.cgColor)
        ctx.setLineWidth(lw)
        ctx.setLineCap(.round)
        let corners: [(CGPoint, CGPoint, CGPoint)] = [
            (CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.minX + len, y: rect.minY), CGPoint(x: rect.minX, y: rect.minY + len)),
            (CGPoint(x: rect.maxX, y: rect.minY), CGPoint(x: rect.maxX - len, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY + len)),
            (CGPoint(x: rect.minX, y: rect.maxY), CGPoint(x: rect.minX + len, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY - len)),
            (CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.maxX - len, y: rect.maxY), CGPoint(x: rect.maxX, y: rect.maxY - len)),
        ]
        for (origin, h, v) in corners {
            ctx.move(to: h); ctx.addLine(to: origin); ctx.addLine(to: v)
        }
        ctx.strokePath()
    }

    private func updateDimensionsLabel() {
        let w = Int(currentRect.width)
        let h = Int(currentRect.height)
        dimensionsLabel.stringValue = "  \(w) × \(h)  "
        dimensionsLabel.sizeToFit()
        dimensionsLabel.isHidden = false

        let padding: CGFloat = 8
        var labelOrigin = NSPoint(
            x: currentRect.midX - dimensionsLabel.frame.width / 2,
            y: currentRect.maxY + padding
        )
        if labelOrigin.y + dimensionsLabel.frame.height > bounds.maxY - 4 {
            labelOrigin.y = currentRect.minY - dimensionsLabel.frame.height - padding
        }
        dimensionsLabel.frame.origin = labelOrigin
    }

    // MARK: - Mouse Events

    override func mouseDown(with event: NSEvent) {
        startPoint = convert(event.locationInWindow, from: nil)
        isDragging = false
        currentRect = .zero
        dimensionsLabel.isHidden = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = startPoint else { return }
        let current = convert(event.locationInWindow, from: nil)
        currentRect = NSRect(
            x: min(start.x, current.x),
            y: min(start.y, current.y),
            width: abs(current.x - start.x),
            height: abs(current.y - start.y)
        )
        isDragging = true
        needsDisplay = true
        updateDimensionsLabel()
    }

    override func mouseUp(with event: NSEvent) {
        guard isDragging, currentRect.width > 8, currentRect.height > 8 else {
            if isDragging { onCancel?() }
            return
        }
        onComplete?(currentRect)
    }

    override func rightMouseDown(with event: NSEvent) {
        onCancel?()
    }

    override func keyDown(with event: NSEvent) {
        // Escape (53) or Command-.
        if event.keyCode == 53 || (event.modifierFlags.contains(.command) && event.charactersIgnoringModifiers == ".") {
            onCancel?()
        }
    }

    override var acceptsFirstResponder: Bool { true }
}

// MARK: - NSScreen helper
extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID) ?? CGMainDisplayID()
    }
}
