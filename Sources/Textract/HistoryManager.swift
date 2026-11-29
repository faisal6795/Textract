import Foundation
import Combine

// MARK: - History Item
struct HistoryItem: Identifiable, Codable, Equatable {
    let id: UUID
    let text: String
    let timestamp: Date

    init(id: UUID = UUID(), text: String, timestamp: Date = Date()) {
        self.id = id
        self.text = text
        self.timestamp = timestamp
    }
}

// MARK: - History Manager
final class HistoryManager: ObservableObject {
    static let shared = HistoryManager()

    private let storageKey = "com.faisalansari.textract.history"
    private let maxItems = 50

    @Published var items: [HistoryItem] = []

    private init() {
        load()
    }

    func add(text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        // Avoid adding duplicate if it matches the most recent entry
        if let first = items.first, first.text == trimmed {
            return
        }

        let newItem = HistoryItem(text: trimmed)
        items.insert(newItem, at: 0)

        if items.count > maxItems {
            items = Array(items.prefix(maxItems))
        }

        save()
    }

    func delete(id: UUID) {
        items.removeAll { $0.id == id }
        save()
    }

    func clearAll() {
        items.removeAll()
        save()
    }

    var lastItem: HistoryItem? {
        items.first
    }

    // MARK: - Persistence

    private func save() {
        if let encoded = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(encoded, forKey: storageKey)
        }
    }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([HistoryItem].self, from: data) {
            self.items = decoded
        }
    }
}
