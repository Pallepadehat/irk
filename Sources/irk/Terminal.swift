import Foundation
import IRKCore

/// Styled output. Everything falls back to plain text when it isn't going to a
/// terminal, or when NO_COLOR is set.
enum Terminal {
    private static let allowed: Bool = {
        let environment = ProcessInfo.processInfo.environment
        return (environment["NO_COLOR"] ?? "").isEmpty && environment["TERM"] != "dumb"
    }()
    static let fancyOut = allowed && isatty(STDOUT_FILENO) != 0
    static let fancyErr = allowed && isatty(STDERR_FILENO) != 0

    /// Bluetooth blues into violet, from the 256-colour palette.
    private static let ramp = [51, 45, 39, 33, 69, 63, 99, 135, 171]
    private static let accent = 45
    private static let muted = 245

    private static let logo = [
        "██╗██████╗ ██╗  ██╗",
        "██║██╔══██╗██║ ██╔╝      ▄▀▀▀▄",
        "██║██████╔╝█████╔╝       █   █▄▄▄▄▄▄▄▄    )  )  )",
        "██║██╔══██╗██╔═██╗       █   █▀▀▀▀█▀█▀    )  )  )",
        "██║██║  ██║██║  ██╗      ▀▄▄▄▀",
        "╚═╝╚═╝  ╚═╝╚═╝  ╚═╝",
    ]

    // MARK: Building blocks

    private static func color(_ text: String, _ code: Int, bold: Bool = false) -> String {
        "\u{1B}[\(bold ? "1;" : "")38;5;\(code)m\(text)\u{1B}[0m"
    }

    private static func write(_ text: String, to handle: FileHandle = .standardError) {
        handle.write(Data(text.utf8))
    }

    private static func pause(_ seconds: Double) { Thread.sleep(forTimeInterval: seconds) }

    /// Colours each character by its column, with an optional highlight passing through.
    private static func gradient(_ text: String, row: Int = 0, width: Int = 50, highlight: Int? = nil) -> String {
        text.enumerated().map { column, character in
            guard character != " " else { return " " }
            if let highlight, abs(column + row - highlight) < 3 { return color("\(character)", 231, bold: true) }
            return color("\(character)", ramp[min(column * ramp.count / width, ramp.count - 1)])
        }.joined()
    }

    /// Hides the cursor, and makes sure Control-C brings it back.
    private static func hideCursor() {
        signal(SIGINT) { _ in
            let restore: StaticString = "\r\u{1B}[K\u{1B}[?25h"
            _ = Darwin.write(STDERR_FILENO, restore.utf8Start, restore.utf8CodeUnitCount)
            _exit(130)
        }
        write("\u{1B}[?25l")
    }

    private static func showCursor() { write("\u{1B}[?25h") }

    // MARK: Pieces of the interface

    static func banner() {
        guard fancyErr else { return }
        hideCursor()
        write("\n")
        let frames = Array(stride(from: 0, through: 60, by: 4)).map(Optional.some) + [nil]
        for (index, highlight) in frames.enumerated() {
            if index > 0 { write("\u{1B}[\(logo.count)A") }
            write(logo.enumerated().map { row, line in
                "\r  " + gradient(line, row: row, highlight: highlight) + "\n"
            }.joined())
            pause(0.03)
        }
        write("\n  " + color("Unmask your own Bluetooth devices", 255, bold: true)
            + color("  v\(version)", muted) + "\n\n")
        showCursor()
    }

    static func steps(_ steps: [(title: String, detail: String)]) {
        for (index, step) in steps.enumerated() {
            if fancyErr {
                write("  " + color("\(index + 1)", accent, bold: true) + "  " + step.title + "\n")
                if !step.detail.isEmpty { write("     " + color(step.detail, muted) + "\n") }
            } else {
                write("  \(index + 1). \(step.title)\n")
                if !step.detail.isEmpty { write("     \(step.detail)\n") }
            }
        }
        write("\n")
    }

    static func info(_ text: String) {
        write(fancyErr ? "  " + color(text, muted) + "\n" : text + "\n")
    }

    static func success(_ text: String) {
        write(fancyErr ? "\r\u{1B}[K  " + color("✓", 84, bold: true) + " \(text)\n" : text + "\n")
    }

    static func warning(_ text: String) {
        write(fancyErr ? "\r\u{1B}[K  " + color("!", 221, bold: true) + " \(text)\n" : text + "\n")
    }

    static func error(_ text: String) {
        write(fancyErr ? "\r\u{1B}[K  " + color("✗", 203, bold: true) + " \(text)\n" : "irk: \(text)\n")
    }

    /// Animates a signal until `poll` returns a value. Polls about every 0.4 seconds.
    static func wait<T>(_ text: String, poll: () -> T?) -> T {
        if fancyErr { hideCursor() } else { write(text + "\n") }
        defer { if fancyErr { write("\r\u{1B}[K"); showCursor() } }
        var tick = 0
        while true {
            if tick % 4 == 0, let value = poll() { return value }
            if fancyErr {
                let waves = (0..<4).map { index in
                    color(")", index == tick / 2 % 6 ? 231 : index < tick / 2 % 6 ? ramp[index * 2] : 238)
                }.joined(separator: " ")
                write("\r  " + color("●", accent) + " \(waves)  \(text)\u{1B}[K")
            }
            tick += 1
            pause(0.1)
        }
    }

    static func result(_ irk: IRK) {
        guard fancyOut else {
            print("hex     \(irk.hex)\nbase64  \(irk.base64)")
            return
        }
        let rows = [("hex", irk.hex), ("base64", irk.base64)]
        let inner = 46
        func card(revealed: Int) -> String {
            var lines = [gradient("╭─ IDENTITY RESOLVING KEY " + String(repeating: "─", count: inner - 25) + "╮")]
            let left = color("│", ramp[0]), right = color("│", ramp[ramp.count - 1])
            for (label, value) in rows {
                let shown = String(value.enumerated().map { index, character in
                    index < revealed ? character : "0123456789abcdef".randomElement()!
                })
                let padding = String(repeating: " ", count: inner - 10 - value.count)
                lines.append(left + "  " + color(label.padding(toLength: 6, withPad: " ", startingAt: 0), muted)
                    + "  " + color(shown, revealed >= value.count ? 231 : accent, bold: true) + padding + right)
            }
            lines.append(gradient("╰" + String(repeating: "─", count: inner) + "╯"))
            return lines.map { "\r  \($0)\n" }.joined()
        }
        write("\n", to: .standardOutput)
        for revealed in stride(from: 0, through: 32, by: 2) {
            if revealed > 0 { write("\u{1B}[4A", to: .standardOutput) }
            write(card(revealed: revealed), to: .standardOutput)
            pause(0.035)
        }
        write("\n", to: .standardOutput)
    }

    static func devices(_ devices: [Device]) {
        for device in devices {
            let name = device.name ?? "(unknown)"
            print(fancyOut ? "  " + color("●", accent) + " " + color(device.address, muted) + "  \(name)"
                : "\(device.address)  \(name)")
        }
        if fancyOut { print() }
    }
}
