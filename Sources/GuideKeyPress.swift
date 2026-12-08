// Display a key event delivered to the shortcut guide's recorder. GPL-3.0.
import AppKit
import Carbon.HIToolbox

enum GuideKeyPress {
    static func label(for event: NSEvent) -> String? {
        let flags = event.modifierFlags
        let key: String
        switch Int(event.keyCode) {
        case kVK_Return: key = "Return"
        case kVK_ANSI_KeypadEnter: key = "Enter"
        case kVK_Tab: key = "Tab"
        case kVK_Space: key = "Пробел"
        case kVK_Escape: key = "Esc"
        case kVK_Delete: key = "⌫"
        case kVK_ForwardDelete: key = "⌦"
        case kVK_LeftArrow: key = "←"
        case kVK_RightArrow: key = "→"
        case kVK_UpArrow: key = "↑"
        case kVK_DownArrow: key = "↓"
        case kVK_Home: key = "Home"
        case kVK_End: key = "End"
        case kVK_PageUp: key = "Page Up"
        case kVK_PageDown: key = "Page Down"
        default:
            if let special = event.specialKey,
               (NSEvent.SpecialKey.f1.rawValue...NSEvent.SpecialKey.f35.rawValue).contains(special.rawValue) {
                key = "F\(special.rawValue - NSEvent.SpecialKey.f1.rawValue + 1)"
            } else {
                let base = event.characters(byApplyingModifiers: []) ?? event.charactersIgnoringModifiers ?? ""
                // Display the Latin key legend for shortcuts entered on a Cyrillic or other non-Latin layout.
                let name = base.utf8.count == 1 && base.first?.isASCII == true ? base : (asciiKey(event.keyCode) ?? base)
                guard !name.isEmpty, name.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) }) else { return nil }
                key = name.uppercased()
            }
        }
        var result = ""
        if flags.contains(.function), event.specialKey == nil { result += "fn " }
        if flags.contains(.control) { result += "⌃" }
        if flags.contains(.option) { result += "⌥" }
        if flags.contains(.shift) { result += "⇧" }
        if flags.contains(.command) { result += "⌘" }
        return result + key
    }

    private static func asciiKey(_ keyCode: UInt16) -> String? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue()
        return withExtendedLifetime(source) {
            guard let bytes = CFDataGetBytePtr(data) else { return nil }
            let layout = UnsafeRawPointer(bytes).assumingMemoryBound(to: UCKeyboardLayout.self)
            var deadKey: UInt32 = 0
            var length = 0
            var chars = [UniChar](repeating: 0, count: 8)
            let status = UCKeyTranslate(layout, keyCode, UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                                        OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKey, chars.count, &length, &chars)
            guard status == noErr, length > 0 else { return nil }
            return String(utf16CodeUnits: chars, count: length)
        }
    }
}
