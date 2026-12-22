// Only touch the current user's presentation preferences and input sources.
import Carbon
import Foundation

guard CommandLine.arguments.count == 2, ["check", "apply"].contains(CommandLine.arguments[1]) else {
    exit(2)
}
let apply = CommandLine.arguments[1] == "apply"
var differences = 0

func defaults(_ args: [String]) throws -> String? {
    let process = Process()
    let output = Pipe()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
    process.arguments = args
    process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    try process.run()
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { return nil }
    return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
}

// Automatic appearance replaces the style below again at its next switch.
let automatic = ["NSGlobalDomain", "AppleInterfaceStyleSwitchesAutomatically"]
if apply, try defaults(["read"] + automatic) == "1" {
    _ = try defaults(["delete"] + automatic)
}
if try defaults(["read"] + automatic) == "1" {
    differences += 1
    print("AppleInterfaceStyleSwitchesAutomatically: 1 (expected unset)")
}

// defaults prints a Boolean as 1 or 0 but only accepts words such as true to write one.
let settings = [
    ("NSGlobalDomain", "AppleInterfaceStyle", "-string", "Dark", "Dark"),
    ("com.apple.dock", "autohide", "-bool", "true", "1"),
    ("com.apple.dock", "tilesize", "-int", "50", "50"),
    ("com.apple.finder", "FXPreferredViewStyle", "-string", "Nlsv", "Nlsv"),
]
for (domain, key, type, value, target) in settings {
    let read = ["read", domain, key]
    if apply, try defaults(read) != target {
        _ = try defaults(["write", domain, key, type, value])
    }
    let actual = try defaults(read)
    if actual != target { differences += 1 }
    print("\(key): \(actual ?? "unset") (expected \(target))")
}

// Enable missing layouts without replacing other sources or selecting a keyboard.
let sources = TISCreateInputSourceList(nil, true).takeRetainedValue() as! [TISInputSource]
func enabled(_ source: TISInputSource) -> Bool {
    guard let value = TISGetInputSourceProperty(source, kTISPropertyInputSourceIsEnabled) else { return false }
    return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(value).takeUnretainedValue())
}
func source(_ id: String) -> TISInputSource? {
    sources.first { item in
        guard let value = TISGetInputSourceProperty(item, kTISPropertyInputSourceID) else { return false }
        return Unmanaged<CFString>.fromOpaque(value).takeUnretainedValue() as String == id
    }
}
// macOS only enables an input mode after the input method that owns it.
let inputs = [
    ("ABC", ["com.apple.keylayout.ABC"]),
    ("Korean 2-Set", ["com.apple.inputmethod.Korean", "com.apple.inputmethod.Korean.2SetKorean"]),
]
for (name, ids) in inputs {
    let parts = ids.compactMap(source)
    if apply {
        for part in parts where !enabled(part) { TISEnableInputSource(part) }
    }
    let active = parts.count == ids.count && parts.allSatisfy(enabled)
    print("\(name): \(active ? "enabled" : "add in System Settings > Keyboard")")
    if !active { differences += 1 }
}
if apply { print("Log out and back in to refresh the appearance, Dock and Finder.") }
exit(differences == 0 ? 0 : 1)
