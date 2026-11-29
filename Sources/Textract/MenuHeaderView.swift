import AppKit

// MARK: - Menu Header View
/// A beautiful branded header shown at the top of the status menu.
final class MenuHeaderView: NSView {

    override init(frame: NSRect) {
        super.init(frame: NSRect(x: 0, y: 0, width: 240, height: 48))
        setupViews()
    }
    required init?(coder: NSCoder) { fatalError() }

    private func setupViews() {
        // App icon - bold & crisp
        let iconCfg = NSImage.SymbolConfiguration(pointSize: 22, weight: .bold)
        let iconView = NSImageView()
        iconView.image = NSImage(systemSymbolName: "text.viewfinder", accessibilityDescription: nil)?
            .withSymbolConfiguration(iconCfg)
        iconView.contentTintColor = .controlAccentColor
        iconView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(iconView)

        // App name
        let nameField = NSTextField(labelWithString: "Textract")
        nameField.font = .systemFont(ofSize: 14, weight: .semibold)
        nameField.textColor = .labelColor
        nameField.translatesAutoresizingMaskIntoConstraints = false
        addSubview(nameField)

        // Tagline
        let tagField = NSTextField(labelWithString: "Capture text anywhere on screen")
        tagField.font = .systemFont(ofSize: 11, weight: .regular)
        tagField.textColor = .secondaryLabelColor
        tagField.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tagField)

        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 28),
            iconView.heightAnchor.constraint(equalToConstant: 28),

            nameField.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 10),
            nameField.topAnchor.constraint(equalTo: topAnchor, constant: 10),

            tagField.leadingAnchor.constraint(equalTo: nameField.leadingAnchor),
            tagField.topAnchor.constraint(equalTo: nameField.bottomAnchor, constant: 1),
        ])
    }
}
