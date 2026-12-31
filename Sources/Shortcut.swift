import AppKit
import Carbon

/// A system-wide shortcut registered with Carbon, which needs no Accessibility permission.
final class Shortcut {
    var onPress: () -> Void = {}

    private(set) var choice = ShortcutChoice.default
    private(set) var isRegistered = false
    /// True when exclusive registration failed, so another app may already own the keys.
    private(set) var takenByAnotherApp = false
    /// Quiet note after a change that could not be kept.
    private(set) var lastChangeNote: String?

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private let hotKeyID = EventHotKeyID(signature: OSType(0x4F524253), id: 1) // 'ORBS'

    func start(_ next: ShortcutChoice = ShortcutLogic.load(from: .standard)) {
        stop()
        choice = next
        lastChangeNote = nil
        guard next.enabled else { return }

        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        let me = Unmanaged.passUnretained(self).toOpaque()
        let installed = InstallEventHandler(GetEventDispatcherTarget(),
                                            orbsHotKeyHandler, 1, &spec, me, &handlerRef)
        guard installed == noErr else { return }

        isRegistered = register(next)
    }

    /// Try a new shortcut. If it cannot be registered, put the previous one back.
    @discardableResult
    func apply(_ proposed: ShortcutChoice) -> ShortcutLogic.Change {
        let previous = choice
        if case .rejected(let reason) = ShortcutLogic.validate(proposed) {
            lastChangeNote = reason
            return .keptPrevious(previous, note: reason)
        }
        if !proposed.enabled {
            stop()
            choice = proposed
            lastChangeNote = nil
            ShortcutLogic.save(proposed, to: .standard)
            return .turnedOff
        }
        stop()
        // A newly chosen combo must be free. If it is taken, put the previous shortcut back.
        let ok = startRegistering(proposed, exclusiveOnly: true)
        let change = ShortcutLogic.apply(proposed: proposed, previous: previous, registered: ok)
        switch change {
        case .applied(let saved):
            choice = saved
            lastChangeNote = nil
            ShortcutLogic.save(saved, to: .standard)
        case .turnedOff:
            break
        case .keptPrevious(let kept, let note):
            lastChangeNote = note
            stop()
            if kept.enabled { _ = startRegistering(kept, exclusiveOnly: false) }
            choice = kept
        }
        return change
    }

    func stop() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        hotKeyRef = nil
        if let handlerRef { RemoveEventHandler(handlerRef) }
        handlerRef = nil
        isRegistered = false
        takenByAnotherApp = false
    }

    private func startRegistering(_ next: ShortcutChoice, exclusiveOnly: Bool) -> Bool {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        let me = Unmanaged.passUnretained(self).toOpaque()
        let installed = InstallEventHandler(GetEventDispatcherTarget(),
                                            orbsHotKeyHandler, 1, &spec, me, &handlerRef)
        guard installed == noErr else { return false }
        choice = next
        isRegistered = register(next, exclusiveOnly: exclusiveOnly)
        return isRegistered
    }

    private func register(_ next: ShortcutChoice, exclusiveOnly: Bool = false) -> Bool {
        var status = RegisterEventHotKey(next.keyCode, next.carbonModifiers,
                                         hotKeyID, GetEventDispatcherTarget(),
                                         OptionBits(kEventHotKeyExclusive), &hotKeyRef)
        if status != noErr {
            takenByAnotherApp = true
            if exclusiveOnly { return false }
            status = RegisterEventHotKey(next.keyCode, next.carbonModifiers,
                                         hotKeyID, GetEventDispatcherTarget(),
                                         OptionBits(kEventHotKeyNoOptions), &hotKeyRef)
        }
        let ok = status == noErr && hotKeyRef != nil
        if !ok { takenByAnotherApp = true }
        return ok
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

extension ShortcutChoice {
    /// Carbon modifiers from an AppKit key event.
    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var modifiers: UInt32 = 0
        if flags.contains(.command) { modifiers |= command }
        if flags.contains(.shift) { modifiers |= shift }
        if flags.contains(.option) { modifiers |= option }
        if flags.contains(.control) { modifiers |= control }
        return modifiers
    }

    var menuModifierMask: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if carbonModifiers & Self.command != 0 { flags.insert(.command) }
        if carbonModifiers & Self.shift != 0 { flags.insert(.shift) }
        if carbonModifiers & Self.option != 0 { flags.insert(.option) }
        if carbonModifiers & Self.control != 0 { flags.insert(.control) }
        return flags
    }

    var menuKeyEquivalent: String {
        keyCode == Self.space ? " " : Self.keyName(keyCode).lowercased()
    }
}
