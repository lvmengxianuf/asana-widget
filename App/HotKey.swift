import Carbon.HIToolbox
import Foundation

/// Global shortcut ⌃⌥A via Carbon (works inside the sandbox, no accessibility permission needed).
final class HotKey {
    static let displayString = "⌃⌥A"

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    nonisolated(unsafe) private static var action: (() -> Void)?

    func register(action: @escaping () -> Void) {
        HotKey.action = action
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { HotKey.action?() }
            return noErr
        }, 1, &spec, nil, &handlerRef)

        let id = EventHotKeyID(signature: OSType(0x4153_4E57), id: 1) // 'ASNW'
        let status = RegisterEventHotKey(
            UInt32(kVK_ANSI_A), UInt32(controlKey | optionKey), id,
            GetApplicationEventTarget(), 0, &hotKeyRef
        )
        if status != noErr {
            log.error("global hotkey registration failed: \(status, privacy: .public)")
        }
    }
}
