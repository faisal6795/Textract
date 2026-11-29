import AppKit

// MARK: - HUD Toast Window
/// A beautiful, modern frosted-glass HUD toast notification.
final class HUDToastWindow: NSPanel {

    private static var current: HUDToastWindow?

    static func show(icon: String, iconColor: NSColor, title: String, subtitle: String?) {
        current?.close()

        let hud = HUDToastWindow(icon: icon, iconColor: iconColor, title: title, subtitle: subtitle)
        current = hud
        hud.show()
    }

    // MARK: - Init

    private init(icon: String, iconColor: NSColor, title: String, subtitle: String?) {
        let size = NSSize(width: 320, height: subtitle != nil ? 64 : 52)
        let screenFrame = NSScreen.main?.visibleFrame ?? .zero
        let origin = NSPoint(
            x: screenFrame.midX - size.width / 2,
            y: screenFrame.maxY - size.height - 28
        )

        super.init(
            contentRect: NSRect(origin: origin, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        self.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.popUpMenuWindow)))
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = true
        self.isMovableByWindowBackground = false
        self.ignoresMouseEvents = true
        self.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]

        let container = HUDContentView(icon: icon, iconColor: iconColor, title: title, subtitle: subtitle)
        container.frame = NSRect(origin: .zero, size: size)
        self.contentView = container
    }

    // MARK: - Show / Dismiss

    private func show() {
        alphaValue = 0
        orderFrontRegardless()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.18
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            self.animator().alphaValue = 1.0
        }

        // Play subtle confirmation sound
        NSSound(named: "Tink")?.play()

        // Auto-dismiss
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            self?.dismiss()
        }
    }

    private func dismiss() {
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.25
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            self.animator().alphaValue = 0
        }, completionHandler: {
            self.orderOut(nil)
            if HUDToastWindow.current === self {
                HUDToastWindow.current = nil
            }
        })
    }
}

// MARK: - HUD Content View
private final class HUDContentView: NSView {

    private let iconColor: NSColor
    private let iconName: String
    private let titleText: String
    private let subtitleText: String?

    init(icon: String, iconColor: NSColor, title: String, subtitle: String?) {
        self.iconName = icon
        self.iconColor = iconColor
        self.titleText = title
        self.subtitleText = subtitle
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 14
        layer?.masksToBounds = true
        setupViews()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setupViews() {
        // Visual effect blur background
        let blur = NSVisualEffectView()
        blur.material = .hudWindow
        blur.blendingMode = .behindWindow
        blur.state = .active
        blur.wantsLayer = true
        blur.layer?.cornerRadius = 14
        blur.layer?.masksToBounds = true
        blur.translatesAutoresizingMaskIntoConstraints = false
        addSubview(blur)

        // Icon
        let iconSize: CGFloat = 24
        let cfg = NSImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        let iconView = NSImageView()
        iconView.image = NSImage(systemSymbolName: iconName, accessibilityDescription: nil)?
            .withSymbolConfiguration(cfg)
        iconView.contentTintColor = iconColor
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.imageScaling = .scaleProportionallyDown
        addSubview(iconView)

        // Title
        let titleField = label(text: titleText,
                               font: .systemFont(ofSize: 13, weight: .semibold),
                               color: .labelColor)
        addSubview(titleField)

        NSLayoutConstraint.activate([
            blur.leadingAnchor.constraint(equalTo: leadingAnchor),
            blur.trailingAnchor.constraint(equalTo: trailingAnchor),
            blur.topAnchor.constraint(equalTo: topAnchor),
            blur.bottomAnchor.constraint(equalTo: bottomAnchor),

            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: iconSize),
            iconView.heightAnchor.constraint(equalToConstant: iconSize),
        ])

        if let subtitle = subtitleText, !subtitle.isEmpty {
            let subtitleField = label(text: subtitle,
                                       font: .monospacedSystemFont(ofSize: 11, weight: .regular),
                                       color: .secondaryLabelColor)
            subtitleField.lineBreakMode = .byTruncatingTail
            addSubview(subtitleField)

            NSLayoutConstraint.activate([
                titleField.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 10),
                titleField.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
                titleField.topAnchor.constraint(equalTo: topAnchor, constant: 12),

                subtitleField.leadingAnchor.constraint(equalTo: titleField.leadingAnchor),
                subtitleField.trailingAnchor.constraint(equalTo: titleField.trailingAnchor),
                subtitleField.topAnchor.constraint(equalTo: titleField.bottomAnchor, constant: 2),
            ])
        } else {
            NSLayoutConstraint.activate([
                titleField.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 10),
                titleField.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
                titleField.centerYAnchor.constraint(equalTo: centerYAnchor),
            ])
        }
    }

    private func label(text: String, font: NSFont, color: NSColor) -> NSTextField {
        let f = NSTextField(labelWithString: text)
        f.font = font
        f.textColor = color
        f.translatesAutoresizingMaskIntoConstraints = false
        f.lineBreakMode = .byTruncatingTail
        f.cell?.truncatesLastVisibleLine = true
        return f
    }
}
