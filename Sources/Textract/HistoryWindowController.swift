import AppKit

// MARK: - History Window Controller
final class HistoryWindowController: NSWindowController, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate {

    static let shared = HistoryWindowController()

    private var tableView: NSTableView!
    private var searchField: NSSearchField!
    private var emptyStateLabel: NSTextField!
    private var emptyStateIcon: NSImageView!
    private var countLabel: NSTextField!
    private var clearButton: NSButton!

    private var filteredItems: [HistoryItem] = []
    private var currentSearchQuery = ""

    private init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 520),
            styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        window.title = "Textract History"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .visible
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 380, height: 320)
        window.level = .floating
        window.center()
        window.setFrameAutosaveName("Textract_History_Window")

        super.init(window: window)

        setupUI()
        updateFilteredItems()
    }

    required init?(coder: NSCoder) { fatalError() }

    func show() {
        guard let window = window else { return }
        updateFilteredItems()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    // MARK: - UI Setup

    private func setupUI() {
        guard let contentView = window?.contentView else { return }

        // Root container view
        let root = NSView(frame: contentView.bounds)
        root.autoresizingMask = [.width, .height]
        contentView.addSubview(root)

        // 1. Search Bar at top
        let searchContainer = NSView()
        searchContainer.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(searchContainer)

        searchField = NSSearchField()
        searchField.placeholderString = "Search captured text..."
        searchField.delegate = self
        searchField.translatesAutoresizingMaskIntoConstraints = false
        searchContainer.addSubview(searchField)

        // 2. Table View in Scroll View
        let scrollView = NSScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false
        root.addSubview(scrollView)

        tableView = NSTableView()
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("HistoryColumn"))
        column.resizingMask = .autoresizingMask
        tableView.addTableColumn(column)
        tableView.headerView = nil
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowSizeStyle = .custom
        tableView.intercellSpacing = NSSize(width: 0, height: 8)
        tableView.backgroundColor = .clear
        tableView.doubleAction = #selector(tableRowDoubleClicked)
        tableView.target = self
        scrollView.documentView = tableView

        // 3. Bottom Bar
        let bottomBar = NSView()
        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(bottomBar)

        let divider = NSBox()
        divider.boxType = .separator
        divider.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(divider)

        countLabel = NSTextField(labelWithString: "0 items")
        countLabel.font = .systemFont(ofSize: 11)
        countLabel.textColor = .secondaryLabelColor
        countLabel.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(countLabel)

        clearButton = NSButton(title: "Clear All", target: self, action: #selector(clearAllHistory))
        clearButton.bezelStyle = .inline
        clearButton.font = .systemFont(ofSize: 11)
        clearButton.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(clearButton)

        // 4. Empty State View
        emptyStateIcon = NSImageView()
        let iconCfg = NSImage.SymbolConfiguration(pointSize: 36, weight: .regular)
        emptyStateIcon.image = NSImage(systemSymbolName: "text.viewfinder", accessibilityDescription: nil)?
            .withSymbolConfiguration(iconCfg)
        emptyStateIcon.contentTintColor = .tertiaryLabelColor
        emptyStateIcon.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(emptyStateIcon)

        emptyStateLabel = NSTextField(labelWithString: "No captures yet\nPress ⌘⇧O to capture text")
        emptyStateLabel.font = .systemFont(ofSize: 13, weight: .medium)
        emptyStateLabel.textColor = .secondaryLabelColor
        emptyStateLabel.alignment = .center
        emptyStateLabel.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(emptyStateLabel)

        // Auto Layout Constraints
        NSLayoutConstraint.activate([
            // Search container (below titlebar)
            searchContainer.topAnchor.constraint(equalTo: root.topAnchor, constant: 40),
            searchContainer.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            searchContainer.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -14),
            searchContainer.heightAnchor.constraint(equalToConstant: 32),

            searchField.leadingAnchor.constraint(equalTo: searchContainer.leadingAnchor),
            searchField.trailingAnchor.constraint(equalTo: searchContainer.trailingAnchor),
            searchField.centerYAnchor.constraint(equalTo: searchContainer.centerYAnchor),

            // Scroll View
            scrollView.topAnchor.constraint(equalTo: searchContainer.bottomAnchor, constant: 8),
            scrollView.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            scrollView.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -14),
            scrollView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),

            // Bottom Bar
            bottomBar.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            bottomBar.heightAnchor.constraint(equalToConstant: 36),

            divider.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            divider.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor),
            divider.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor),
            divider.heightAnchor.constraint(equalToConstant: 1),

            countLabel.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 14),
            countLabel.centerYAnchor.constraint(equalTo: bottomBar.centerYAnchor),

            clearButton.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -14),
            clearButton.centerYAnchor.constraint(equalTo: bottomBar.centerYAnchor),

            // Empty state
            emptyStateIcon.centerXAnchor.constraint(equalTo: root.centerXAnchor),
            emptyStateIcon.centerYAnchor.constraint(equalTo: root.centerYAnchor, constant: -20),

            emptyStateLabel.centerXAnchor.constraint(equalTo: root.centerXAnchor),
            emptyStateLabel.topAnchor.constraint(equalTo: emptyStateIcon.bottomAnchor, constant: 8),
        ])
    }

    // MARK: - Data Management

    func reloadData() {
        updateFilteredItems()
    }

    private func updateFilteredItems() {
        let allItems = HistoryManager.shared.items
        let q = currentSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        if q.isEmpty {
            filteredItems = allItems
        } else {
            filteredItems = allItems.filter { $0.text.lowercased().contains(q) }
        }

        let isEmpty = filteredItems.isEmpty
        emptyStateIcon.isHidden = !isEmpty
        emptyStateLabel.isHidden = !isEmpty

        if isEmpty && !q.isEmpty {
            emptyStateLabel.stringValue = "No results for \"\(currentSearchQuery)\""
        } else {
            emptyStateLabel.stringValue = "No captures yet\nPress ⌘⇧O to capture text"
        }

        countLabel.stringValue = "\(allItems.count) capture\(allItems.count == 1 ? "" : "s")"
        clearButton.isEnabled = !allItems.isEmpty

        tableView.reloadData()
    }

    // MARK: - Actions

    @objc private func clearAllHistory() {
        let alert = NSAlert()
        alert.messageText = "Clear Capture History?"
        alert.informativeText = "Are you sure you want to remove all captured text items? This cannot be undone."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Clear All")
        alert.addButton(withTitle: "Cancel")

        if alert.runModal() == .alertFirstButtonReturn {
            HistoryManager.shared.clearAll()
            updateFilteredItems()
        }
    }

    @objc private func tableRowDoubleClicked() {
        let row = tableView.clickedRow
        guard row >= 0, row < filteredItems.count else { return }
        let item = filteredItems[row]
        copyItem(item)
        window?.close()
    }

    private func copyItem(_ item: HistoryItem) {
        ClipboardService.copy(item.text)
        NSSound(named: "Tink")?.play()
        let preview = item.text.replacingOccurrences(of: "\n", with: " ")
        let truncated = preview.count > 38 ? String(preview.prefix(35)) + "…" : preview
        HUDToastWindow.show(icon: "checkmark.circle.fill", iconColor: .systemGreen,
                            title: "Copied to Clipboard",
                            subtitle: truncated)
    }

    // MARK: - NSTableViewDataSource & Delegate

    func numberOfRows(in tableView: NSTableView) -> Int {
        filteredItems.count
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        guard row < filteredItems.count else { return 80 }
        let item = filteredItems[row]
        // Estimate height based on character count / lines
        let lineCount = item.text.components(separatedBy: "\n").count
        if lineCount > 2 || item.text.count > 120 {
            return 95
        }
        return 75
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard row < filteredItems.count else { return nil }
        let item = filteredItems[row]

        let cellId = NSUserInterfaceItemIdentifier("HistoryCell")
        var cell = tableView.makeView(withIdentifier: cellId, owner: nil) as? HistoryCellView
        if cell == nil {
            cell = HistoryCellView()
            cell?.identifier = cellId
        }

        cell?.configure(with: item, onCopy: { [weak self] in
            self?.copyItem(item)
        }, onDelete: { [weak self] in
            HistoryManager.shared.delete(id: item.id)
            self?.updateFilteredItems()
        })

        return cell
    }

    // MARK: - NSSearchFieldDelegate

    func controlTextDidChange(_ obj: Notification) {
        currentSearchQuery = searchField.stringValue
        updateFilteredItems()
    }
}

// MARK: - History Cell View
private final class HistoryCellView: NSTableCellView {

    private let card = NSView()
    private let timeLabel = NSTextField(labelWithString: "")
    private let charLabel = NSTextField(labelWithString: "")
    private let textView = NSTextField(labelWithString: "")
    private let copyButton = NSButton()
    private let deleteButton = NSButton()

    private var onCopy: (() -> Void)?
    private var onDelete: (() -> Void)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setupViews() {
        card.wantsLayer = true
        card.layer?.cornerRadius = 8
        card.layer?.backgroundColor = NSColor.controlBackgroundColor.withAlphaComponent(0.65).cgColor
        card.layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.4).cgColor
        card.layer?.borderWidth = 1
        card.translatesAutoresizingMaskIntoConstraints = false
        addSubview(card)

        // Time label
        timeLabel.font = .systemFont(ofSize: 10, weight: .medium)
        timeLabel.textColor = .secondaryLabelColor
        timeLabel.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(timeLabel)

        // Chars count
        charLabel.font = .systemFont(ofSize: 10)
        charLabel.textColor = .tertiaryLabelColor
        charLabel.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(charLabel)

        // Copy button
        let copyCfg = NSImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        copyButton.image = NSImage(systemSymbolName: "doc.on.doc", accessibilityDescription: "Copy")?
            .withSymbolConfiguration(copyCfg)
        copyButton.title = " Copy"
        copyButton.imagePosition = .imageLeading
        copyButton.bezelStyle = .inline
        copyButton.font = .systemFont(ofSize: 11, weight: .medium)
        copyButton.target = self
        copyButton.action = #selector(copyClicked)
        copyButton.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(copyButton)

        // Delete button
        let trashCfg = NSImage.SymbolConfiguration(pointSize: 11, weight: .regular)
        deleteButton.image = NSImage(systemSymbolName: "trash", accessibilityDescription: "Delete")?
            .withSymbolConfiguration(trashCfg)
        deleteButton.isBordered = false
        deleteButton.contentTintColor = .secondaryLabelColor
        deleteButton.target = self
        deleteButton.action = #selector(deleteClicked)
        deleteButton.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(deleteButton)

        // Text preview
        textView.font = .systemFont(ofSize: 12)
        textView.textColor = .labelColor
        textView.maximumNumberOfLines = 3
        textView.cell?.truncatesLastVisibleLine = true
        textView.cell?.isSelectable = true
        textView.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(textView)

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            card.leadingAnchor.constraint(equalTo: leadingAnchor),
            card.trailingAnchor.constraint(equalTo: trailingAnchor),
            card.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),

            timeLabel.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
            timeLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 10),

            charLabel.centerYAnchor.constraint(equalTo: timeLabel.centerYAnchor),
            charLabel.leadingAnchor.constraint(equalTo: timeLabel.trailingAnchor, constant: 8),

            deleteButton.centerYAnchor.constraint(equalTo: timeLabel.centerYAnchor),
            deleteButton.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -8),
            deleteButton.widthAnchor.constraint(equalToConstant: 20),
            deleteButton.heightAnchor.constraint(equalToConstant: 20),

            copyButton.centerYAnchor.constraint(equalTo: timeLabel.centerYAnchor),
            copyButton.trailingAnchor.constraint(equalTo: deleteButton.leadingAnchor, constant: -8),

            textView.topAnchor.constraint(equalTo: timeLabel.bottomAnchor, constant: 6),
            textView.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 10),
            textView.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -10),
            textView.bottomAnchor.constraint(lessThanOrEqualTo: card.bottomAnchor, constant: -8),
        ])
    }

    func configure(with item: HistoryItem, onCopy: @escaping () -> Void, onDelete: @escaping () -> Void) {
        self.onCopy = onCopy
        self.onDelete = onDelete

        timeLabel.stringValue = formatRelativeTime(from: item.timestamp)
        charLabel.stringValue = "\(item.text.count) chars"
        textView.stringValue = item.text

        // Reset copy button state
        copyButton.title = " Copy"
        let copyCfg = NSImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        copyButton.image = NSImage(systemSymbolName: "doc.on.doc", accessibilityDescription: nil)?
            .withSymbolConfiguration(copyCfg)
    }

    @objc private func copyClicked() {
        onCopy?()
        copyButton.title = " Copied!"
        let checkCfg = NSImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        copyButton.image = NSImage(systemSymbolName: "checkmark", accessibilityDescription: nil)?
            .withSymbolConfiguration(checkCfg)

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            self?.copyButton.title = " Copy"
            let origCfg = NSImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
            self?.copyButton.image = NSImage(systemSymbolName: "doc.on.doc", accessibilityDescription: nil)?
                .withSymbolConfiguration(origCfg)
        }
    }

    @objc private func deleteClicked() {
        onDelete?()
    }

    private func formatRelativeTime(from date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
