import AppKit
import Foundation
import IRKCore

/// Runs blocking work off the main thread so the interface can keep moving.
private final class Background<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: Result<T, Error>?

    init(_ work: @escaping () throws -> T) {
        DispatchQueue.global().async {
            let result = Result(catching: work)
            self.lock.lock()
            self.stored = result
            self.lock.unlock()
        }
    }

    var result: Result<T, Error>? {
        lock.lock()
        defer { lock.unlock() }
        return stored
    }
}

private struct Quit: Error {}

/// The interactive interface: pick a device, approve the macOS prompt, get its key.
final class Picker {
    private let screen: Screen
    private var tick = 0

    private init(screen: Screen) { self.screen = screen }

    /// Returns nil when the user quits.
    static func run() throws -> IRK? {
        guard let screen = Screen() else {
            throw Failure("this needs a terminal. In scripts, use: irk list, irk get <device>")
        }
        defer { screen.close() }
        do {
            return try Picker(screen: screen).start()
        } catch is Quit {
            return nil
        }
    }

    private func start() throws -> IRK {
        let launchedKeychainAccess = !CloudKeychain.isRunning
        var openedCloud = false
        defer { if openedCloud && launchedKeychainAccess { CloudKeychain.quit() } }

        var devices = try wait(for: Background(Keychain.devices), minimumTicks: Style.introTicks) { [] }
        var menu = Menu(count: devices.count + 1)
        var message: String?
        while true {
            let choice = try choose(from: devices, offerCloud: !openedCloud, menu: &menu, message: message)
            message = nil
            do {
                guard let device = choice else {
                    let found = try loadCloudDevices(excluding: devices)
                    openedCloud = true
                    message = found.isEmpty ? "No other devices in iCloud" : nil
                    let firstNew = devices.count
                    devices += found
                    menu = Menu(count: devices.count)
                    if !found.isEmpty { menu.move(firstNew) }
                    continue
                }
                let name = device.name ?? device.address
                let record = try wait(for: Background {
                    try device.isCloud ? CloudKeychain.record(for: device) : Keychain.record(for: device)
                }) {
                    [Style.color(name, Style.white, bold: true),
                     Style.color("Approve the macOS prompt to read its key", Style.muted)]
                }
                let irk = try decodeIRK(from: record)
                try finish(irk, name: name)
                return irk
            } catch let error as Quit {
                throw error
            } catch {
                message = "\(error)"
            }
        }
    }

    private func loadCloudDevices(excluding known: [Device]) throws -> [Device] {
        if !CloudKeychain.isAllowed {
            CloudKeychain.requestAccess()
            while !CloudKeychain.isAllowed {
                if screen.keys().contains(.quit) { throw Quit() }
                frame([
                    Style.color("Allow your terminal to use Keychain Access", Style.white, bold: true),
                    Style.color("System Settings > Privacy & Security > Accessibility", Style.muted),
                    "",
                    Style.color("You can turn it off again afterwards.   q quit", Style.muted),
                ])
            }
        }
        let found = try wait(for: Background {
            let names = Keychain.deviceNames()
            return try CloudKeychain.devices().map { device in
                var device = device
                device.isCloud = true
                device.name = names[device.address]
                return device
            }
        }) { [Style.color("Looking in iCloud", Style.white, bold: true)] }
        return found.filter { device in !known.contains { $0.address == device.address } }
    }

    /// Returns nil when the user asks for their iCloud devices.
    private func choose(
        from devices: [Device], offerCloud: Bool, menu: inout Menu, message: String?
    ) throws -> Device? {
        let start = tick
        var rows = devices.map { (name: $0.name ?? ($0.isCloud ? "iCloud device" : "Unknown"), detail: $0.address) }
        if offerCloud { rows.append((name: "iCloud devices…", detail: "")) }
        let width = rows.map(\.name.count).max() ?? 0
        guard !rows.isEmpty else { throw Failure(noDevices) }
        // iCloud doesn't say which device is which, so point to where the address is shown.
        let hasUnnamed = devices.contains { $0.isCloud && $0.name == nil }
        while true {
            for key in screen.keys() {
                switch key {
                case .up: menu.move(-1)
                case .down: menu.move(1)
                case .enter: return menu.selected < devices.count ? devices[menu.selected] : nil
                case .quit: throw Quit()
                case .other: break
                }
            }
            let age = tick - start
            let range = menu.visible(limit: screen.rows - (showsLogo ? 13 : 6))
            var body = range.map { index -> String in
                let slide = 8 - (age - (index - range.lowerBound) * 2) * 2
                guard slide < 8 else { return "" }
                let name = rows[index].name.padding(toLength: width, withPad: " ", startingAt: 0)
                let selected = index == menu.selected
                return String(repeating: " ", count: max(slide, 0))
                    + (selected ? Style.color("❯ ", Style.accent, bold: true) : "  ")
                    + Style.color(name, selected ? Style.white : 248, bold: selected)
                    + "   " + Style.color(rows[index].detail, selected ? Style.accent : 239)
            }
            body.append("")
            if let message {
                body.append(Style.color(message, 221))
            } else if hasUnnamed {
                body.append(Style.color("Match the address in Settings > General > About > Bluetooth", Style.muted))
            }
            body.append(Style.color("↑↓ move   ⏎ select   q quit", Style.muted))
            frame(body)
        }
    }

    /// Reveals the key, then offers to copy it.
    private func finish(_ irk: IRK, name: String) throws {
        let start = tick
        var hint = "⏎ copy   q quit"
        var closing = false
        while true {
            let revealed = tick - start
            let key = String(irk.hex.enumerated().map { index, character in
                index < revealed ? character : "0123456789abcdef".randomElement()!
            })
            let done = revealed >= irk.hex.count
            frame([
                Style.color(name, Style.white, bold: true) + Style.color("   IRK for Home Assistant", Style.muted),
                "",
                Style.color(key, done ? 84 : Style.accent, bold: true),
                "",
                Style.color(hint, Style.muted),
            ])
            if closing { return }
            for pressed in screen.keys() where done {
                if pressed == .enter {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(irk.hex, forType: .string)
                    hint = "✓ Copied. Paste it into Home Assistant > Private BLE Device"
                    closing = true
                } else if pressed == .quit {
                    hint = "Paste it into Home Assistant > Private BLE Device"
                    closing = true
                }
            }
        }
    }

    private func wait<T>(for work: Background<T>, minimumTicks: Int = 0, body: () -> [String]) throws -> T {
        while true {
            if tick >= minimumTicks, let result = work.result { return try result.get() }
            if screen.keys().contains(.quit) { throw Quit() }
            frame(body())
        }
    }

    /// Short windows get no logo, so the list always fits.
    private var showsLogo: Bool { screen.rows >= 16 }

    private func frame(_ body: [String]) {
        let logo = showsLogo ? [""] + Style.logo(tick: tick) : []
        screen.draw(logo + [""] + body.map { "  " + $0 } + [""])
        tick += 1
        Thread.sleep(forTimeInterval: 0.04)
    }
}
