# Textract

A lightweight macOS menu-bar app that grabs text from anywhere on your screen. Draw a box, and Textract copies the text inside it straight to your clipboard.

Built with Swift, AppKit, ScreenCaptureKit and Apple's Vision framework — no network calls, no telemetry, everything runs locally.

## Features

- **Region capture** — press `⌘⇧O` (or click the menu-bar icon) and drag a selection over any part of the screen.
- **On-device OCR** — Vision's accurate recognition level with automatic language detection and language correction.
- **Instant clipboard** — recognized text is copied automatically, then focus returns to the app you came from.
- **Persistent history** — the last 50 captures are stored and browsable in a searchable history window.
- **HUD toasts** — frosted-glass notifications confirm a copy, or explain that no text was found.
- **Multi-display support** — every connected display gets its own selection overlay.
- **Launch at login** — optional, managed through `SMAppService`.
- **Menu-bar only** — no Dock icon, no windows until you ask for them.

## Requirements

- macOS 14.0 or later
- Swift 5.9 toolchain (Xcode 15 or newer, or the Command Line Tools)

## Build & run

```bash
# Build the app bundle into dist/Textract.app
./scripts/build_app.sh

# Launch it
open dist/Textract.app
```

The script builds a release binary with SwiftPM, assembles the `.app` bundle, copies the icon and `Info.plist`, then signs the result. It uses `DEVELOPER_ID` (or `CODE_SIGN_IDENTITY`) if set, otherwise falls back to ad-hoc signing:

```bash
export DEVELOPER_ID="Developer ID Application: Your Name (TEAM_ID)"
./scripts/build_app.sh
```

Ad-hoc signing means macOS will ask for Screen Recording permission again after each rebuild. Signing with a stable Developer ID avoids that.

### Regenerating the icon

```bash
swift scripts/generate_icon.swift
iconutil -c icns /tmp/Textract_AppIcon.iconset -o Resources/AppIcon.icns
```

## Usage

1. Launch Textract. It lives in the menu bar.
2. Grant **Screen Recording** permission when prompted (System Settings → Privacy & Security → Screen & System Audio Recording).
3. Press `⌘⇧O`, drag over the text you want, and release.
4. The text is on your clipboard. Open **Browse History Panel…** (`⌘H`) to revisit earlier captures.

## Project structure

```
Package.swift                     SwiftPM manifest (executable target)
Resources/
  Info.plist                      App bundle metadata (LSUIElement menu-bar app)
  AppIcon.icns                    Compiled app icon
Sources/Textract/
  main.swift                      Entry point, accessory activation policy
  AppDelegate.swift               Menu bar item, menu, capture flow orchestration
  HotkeyManager.swift             Carbon-based global hotkey (⌘⇧O)
  SelectionOverlayController.swift Multi-screen drag-to-select overlay
  ScreenCaptureService.swift      ScreenCaptureKit capture with CoreGraphics fallback
  OCREngine.swift                 Vision text recognition
  ClipboardService.swift          Pasteboard helpers
  HistoryManager.swift            Codable history persisted in UserDefaults
  HistoryWindowController.swift   Searchable history browser
  HUDToastWindow.swift            Frosted-glass HUD notifications
  MenuHeaderView.swift            Branded header in the status menu
  LoginItemManager.swift          Launch-at-login via SMAppService
scripts/
  build_app.sh                    Release build + bundle assembly + signing
  generate_icon.swift             Renders the app icon with AppKit
```

## License

[MIT](LICENSE) © Faisal Ansari
