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
        let devices = try wait(for: Background(Keychain.devices), minimumTicks: Style.introTicks) { [] }
        guard !devices.isEmpty else { throw Failure(noDevices) }

        var menu = Menu(count: devices.count)
        var message: String?
        while true {
            let device = try choose(from: devices, menu: &menu, message: message)
            let name = device.name ?? device.address
            do {
                let record = try wait(for: Background { try Keychain.record(for: device) }) {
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

    private func choose(from devices: [Device], menu: inout Menu, message: String?) throws -> Device {
        let start = tick
        let width = devices.map { ($0.name ?? "Unknown").count }.max() ?? 0
        while true {
            for key in screen.keys() {
                switch key {
                case .up: menu.move(-1)
                case .down: menu.move(1)
                case .enter: return devices[menu.selected]
                case .quit: throw Quit()
                case .other: break
                }
            }
            let age = tick - start
            let range = menu.visible(limit: screen.rows - (showsLogo ? 12 : 5))
            var body = range.map { index -> String in
                let slide = 8 - (age - (index - range.lowerBound) * 2) * 2
                guard slide < 8 else { return "" }
                let name = (devices[index].name ?? "Unknown").padding(toLength: width, withPad: " ", startingAt: 0)
                let selected = index == menu.selected
                return String(repeating: " ", count: max(slide, 0))
                    + (selected ? Style.color("❯ ", Style.accent, bold: true) : "  ")
                    + Style.color(name, selected ? Style.white : 248, bold: selected)
                    + "   " + Style.color(devices[index].address, selected ? Style.accent : 239)
            }
            body += ["", message.map { Style.color($0, 221) }
                ?? Style.color("↑↓ move   ⏎ select   q quit", Style.muted)]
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
