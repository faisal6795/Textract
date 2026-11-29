import AppKit

// MARK: - Clipboard Service
enum ClipboardService {

    static func copy(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
    }

    static func lastCopied() -> String? {
        NSPasteboard.general.string(forType: .string)
    }
}
