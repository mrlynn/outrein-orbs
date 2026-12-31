import AppKit
import Carbon

/// A system-wide shortcut registered with Carbon, which needs no Accessibility permission.
final class Shortcut {
    var onPress: () -> Void = {}

    private(set) var isRegistered = false
    /// True when exclusive registration failed, so another app may already own the keys.
    private(set) var takenByAnotherApp = false

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private let hotKeyID = EventHotKeyID(signature: OSType(0x4F524253), id: 1) // 'ORBS'

    func start() {
        stop()
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        let me = Unmanaged.passUnretained(self).toOpaque()
        let installed = InstallEventHandler(GetEventDispatcherTarget(),
                                            orbsHotKeyHandler, 1, &spec, me, &handlerRef)
        guard installed == noErr else { return }

        var status = RegisterEventHotKey(ShortcutLogic.keyCode, ShortcutLogic.carbonModifiers,
                                         hotKeyID, GetEventDispatcherTarget(),
                                         OptionBits(kEventHotKeyExclusive), &hotKeyRef)
        if status != noErr {
            takenByAnotherApp = true
            // Another app holds the keys. Register without exclusive use so Orbs still works if it can.
            status = RegisterEventHotKey(ShortcutLogic.keyCode, ShortcutLogic.carbonModifiers,
                                         hotKeyID, GetEventDispatcherTarget(),
                                         OptionBits(kEventHotKeyNoOptions), &hotKeyRef)
        }
        isRegistered = status == noErr && hotKeyRef != nil
        if !isRegistered { takenByAnotherApp = true }
    }

    func stop() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        hotKeyRef = nil
        if let handlerRef { RemoveEventHandler(handlerRef) }
        handlerRef = nil
        isRegistered = false
    }

    fileprivate func handlePress() {
        DispatchQueue.main.async { [weak self] in self?.onPress() }
    }

    deinit { stop() }
}

/// Carbon calls this from the event loop. Match our hot-key id, then hop to the main queue.
private func orbsHotKeyHandler(_ next: EventHandlerCallRef?,
                               _ event: EventRef?,
                               _ userData: UnsafeMutableRawPointer?) -> OSStatus {
    guard let userData, let event else { return OSStatus(eventNotHandledErr) }
    var carbonID = EventHotKeyID()
    let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                   EventParamType(typeEventHotKeyID), nil,
                                   MemoryLayout<EventHotKeyID>.size, nil, &carbonID)
    guard status == noErr, carbonID.id == 1 else { return OSStatus(eventNotHandledErr) }
    Unmanaged<Shortcut>.fromOpaque(userData).takeUnretainedValue().handlePress()
    return noErr
}
