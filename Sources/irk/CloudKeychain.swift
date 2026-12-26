import AppKit
import ApplicationServices
import IRKCore

/// Reads iCloud records by operating Keychain Access, because macOS only lets Apple's
/// own apps read them. The user allows this under Accessibility, and Keychain Access
/// still asks for their password before it gives up a key.
enum CloudKeychain {
    private static let bundleID = "com.apple.keychainaccess"
    private static let guid = "[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}"

    static var isAllowed: Bool { AXIsProcessTrusted() }

    /// Shows the macOS dialog that leads to the Accessibility settings.
    static func requestAccess() {
        let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
    }

    static func devices() throws -> [Device] {
        let window = try openWindow()
        var found: [Device] = []
        try eachRecord(in: window) { device in
            if !found.contains(where: { $0.address == device.address }) { found.append(device) }
            return true
        }
        return found
    }

    /// Selects the record and has Keychain Access copy it, then puts the clipboard back.
    static func record(for device: Device) throws -> Data {
        let window = try openWindow()
        var isSelected = false
        try eachRecord(in: window) { candidate in
            isSelected = candidate.address == device.address
            return !isSelected
        }
        guard isSelected else { throw Failure("this device is no longer in Keychain Access") }

        let app = try runningApp()
        app.activate()
        let pasteboard = NSPasteboard.general
        let previous = pasteboard.string(forType: .string)
        let before = pasteboard.changeCount
        // "Cannot complete" only means no reply yet, as when the password prompt is showing.
        guard let copy = copyPasswordItem(of: app),
              [.success, .cannotComplete].contains(AXUIElementPerformAction(copy, kAXPressAction as CFString)) else {
            throw Failure("Keychain Access couldn't copy this record")
        }
        let copied = waitUntil(seconds: 180) { pasteboard.changeCount != before }
        guard copied, let text = pasteboard.string(forType: .string) else {
            throw Failure("macOS didn't approve reading the key. Try again")
        }
        // The record holds pairing keys too, so don't leave it on the clipboard.
        pasteboard.clearContents()
        if let previous { pasteboard.setString(previous, forType: .string) }
        return Data(text.utf8)
    }

    static var isRunning: Bool { (try? runningApp()) != nil }

    static func quit() { _ = try? runningApp().terminate() }

    // MARK: Operating Keychain Access

    private static func runningApp() throws -> NSRunningApplication {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first else {
            throw Failure("Keychain Access isn't running")
        }
        return app
    }

    /// Opens Keychain Access and searches it for Bluetooth records.
    private static func openWindow() throws -> AXUIElement {
        let open = Process()
        open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        open.arguments = ["-g", "-b", bundleID]
        try open.run()
        open.waitUntilExit()

        var window: AXUIElement?
        _ = waitUntil(seconds: 10) {
            guard let app = try? runningApp() else { return false }
            let windows = AXUIElementCreateApplication(app.processIdentifier).elements("AXWindows")
            window = windows.first { search(in: $0) != nil && table(in: $0) != nil }
            return window != nil
        }
        guard let window, let search = search(in: window) else {
            throw Failure("couldn't open the Keychain Access window")
        }
        // Named "Local Items" on some versions of macOS.
        if let sidebar = window.first(where: { $0.role == "AXOutline" && $0.first(where: isCloudLabel) != nil }),
           let row = sidebar.children.first(where: { $0.first(where: isCloudLabel) != nil }) {
            AXUIElementSetAttributeValue(row, "AXSelected" as CFString, kCFBooleanTrue)
        }
        // The first category is "All Items".
        if let all = window.first(where: { $0.text("AXSubrole") == "AXToggle" }) {
            AXUIElementPerformAction(all, kAXPressAction as CFString)
        }
        AXUIElementSetAttributeValue(search, "AXValue" as CFString, "Bluetooth" as CFString)
        AXUIElementPerformAction(search, "AXConfirm" as CFString)

        var count = -1
        _ = waitUntil(seconds: 5, every: 0.4) {
            let now = table(in: window).map { rows(of: $0).count } ?? 0
            defer { count = now }
            return now == count
        }
        return window
    }

    /// Selects each record in turn, since the address only shows for the selected one.
    /// Stops when `body` returns false, leaving that record selected.
    private static func eachRecord(in window: AXUIElement, body: (Device) -> Bool) throws {
        guard let table = table(in: window) else { throw Failure("couldn't read the Keychain Access list") }
        for row in rows(of: table) {
            guard let id = row.children.lazy.compactMap({ $0.text("AXValue").firstMatch(of: guid) }).first
            else { continue }
            AXUIElementSetAttributeValue(table, "AXSelectedRows" as CFString, [row] as CFArray)
            var device: Device?
            // Wait for the details to show this record, so an address is never paired with the wrong one.
            _ = waitUntil(seconds: 1, every: 0.03) {
                let details = window.all { $0.role == "AXStaticText" }.map { $0.text("AXValue") }
                guard details.contains(id) else { return false }
                device = details.lazy.compactMap { Device(account: $0) }.first
                return device != nil
            }
            if let device, !body(device) { return }
        }
    }

    private static func isCloudLabel(_ element: AXUIElement) -> Bool {
        ["iCloud", "Local Items"].contains(element.text("AXValue"))
    }

    private static func search(in window: AXUIElement) -> AXUIElement? {
        window.first { $0.text("AXSubrole") == "AXSearchField" }
    }

    /// The record list, told apart from the sidebar by its columns.
    private static func table(in window: AXUIElement) -> AXUIElement? {
        window.first { ["AXOutline", "AXTable"].contains($0.role) && $0.elements("AXColumns").count > 1 }
    }

    private static func rows(of table: AXUIElement) -> [AXUIElement] {
        table.children.filter { $0.role == "AXRow" }
    }

    /// "Copy Password to Clipboard", found by its Shift-Command-C shortcut so it works in any language.
    private static func copyPasswordItem(of app: NSRunningApplication) -> AXUIElement? {
        let shift = 1
        let menuBar = AXUIElementCreateApplication(app.processIdentifier).elements("AXMenuBar").first
        // Skip the Apple menu and submenus, which are slow to walk.
        let menus = (menuBar?.children.dropFirst() ?? []).flatMap(\.children)
        return menus.lazy.flatMap(\.children).first {
            $0.text("AXMenuItemCmdChar") == "C" && $0.value("AXMenuItemCmdModifiers") as? Int == shift
        }
    }

    private static func waitUntil(seconds: Double, every interval: Double = 0.1, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        repeat {
            if condition() { return true }
            Thread.sleep(forTimeInterval: interval)
        } while Date() < deadline
        return false
    }
}

private extension AXUIElement {
    func value(_ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(self, name as CFString, &value) == .success ? value : nil
    }

    func text(_ name: String) -> String { value(name) as? String ?? "" }

    /// The elements of an attribute, whether it holds one or a list.
    func elements(_ name: String) -> [AXUIElement] {
        guard let value = value(name) else { return [] }
        if CFGetTypeID(value) == AXUIElementGetTypeID() { return [value as! AXUIElement] }
        return value as? [AXUIElement] ?? []
    }

    var role: String { text("AXRole") }
    var children: [AXUIElement] { elements("AXChildren") }

    func first(where match: (AXUIElement) -> Bool) -> AXUIElement? {
        if match(self) { return self }
        for child in children {
            if let found = child.first(where: match) { return found }
        }
        return nil
    }

    /// Every match, without descending into rows: lists can be long and are read separately.
    func all(where match: (AXUIElement) -> Bool) -> [AXUIElement] {
        if role == "AXRow" { return [] }
        return (match(self) ? [self] : []) + children.flatMap { $0.all(where: match) }
    }
}

private extension String {
    func firstMatch(of pattern: String) -> String? {
        range(of: pattern, options: .regularExpression).map { String(self[$0]) }
    }
}
