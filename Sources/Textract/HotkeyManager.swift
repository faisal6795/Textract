import Carbon
import AppKit

// MARK: - Global Hotkey Manager
final class HotkeyManager {

    enum Modifier {
        case command, shift, option, control
        var carbonFlag: UInt32 {
            switch self {
            case .command: return UInt32(cmdKey)
            case .shift:   return UInt32(shiftKey)
            case .option:  return UInt32(optionKey)
            case .control: return UInt32(controlKey)
            }
        }
    }

    private var hotKeyRef: EventHotKeyRef?
    private static var handlers: [UInt32: () -> Void] = [:]
    private static var nextID: UInt32 = 1
    private let myID: UInt32
    private var eventHandler: EventHandlerRef?

    init(modifiers: [Modifier], keyCode: UInt32, handler: @escaping () -> Void) {
        myID = HotkeyManager.nextID
        HotkeyManager.nextID += 1
        HotkeyManager.handlers[myID] = handler

        let hotKeyID = EventHotKeyID(signature: OSType(0x534F4352 /* SOCR */), id: myID)
        let carbonMods = modifiers.reduce(0) { $0 | $1.carbonFlag }

        var eventSpec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                      eventKind: UInt32(kEventHotKeyPressed))

        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ -> OSStatus in
            var hkID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject),
                              EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &hkID)
            if let h = HotkeyManager.handlers[hkID.id] {
                DispatchQueue.main.async { h() }
            }
            return noErr
        }, 1, &eventSpec, nil, &eventHandler)

        RegisterEventHotKey(keyCode, carbonMods, hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)
    }

    deinit {
        if let ref = hotKeyRef { UnregisterEventHotKey(ref) }
        HotkeyManager.handlers.removeValue(forKey: myID)
        if let eh = eventHandler { RemoveEventHandler(eh) }
    }
}
