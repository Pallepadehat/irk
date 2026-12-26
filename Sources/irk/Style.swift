import Foundation

enum Style {
    private static let plain = !(ProcessInfo.processInfo.environment["NO_COLOR"] ?? "").isEmpty
    static let accent = 45, muted = 243, white = 231

    /// Bluetooth blues into violet, from the 256-colour palette.
    private static let ramp = [51, 45, 39, 33, 69, 63, 99, 135]
    private static let letters = [
        "██╗██████╗ ██╗  ██╗",
        "██║██╔══██╗██║ ██╔╝",
        "██║██████╔╝█████╔╝ ",
        "██║██╔══██╗██╔═██╗ ",
        "██║██║  ██║██║  ██╗",
        "╚═╝╚═╝  ╚═╝╚═╝  ╚═╝",
    ]
    /// A signal: a dot and two arcs. Digits say which part a cell belongs to.
    private static let signal: [(shape: String, part: String)] = [
        ("       ╮", "       2"),
        ("    ╮  │", "    1  2"),
        (" ●  │  │", " 0  1  2"),
        ("    ╯  │", "    1  2"),
        ("       ╯", "       2"),
        ("", ""),
    ]
    static let introTicks = 24

    static func color(_ text: String, _ code: Int, bold: Bool = false) -> String {
        plain ? text : "\u{1B}[\(bold ? "1;" : "")38;5;\(code)m\(text)\u{1B}[0m"
    }

    /// The letters wipe in, the signal follows, then keeps pulsing outwards.
    static func logo(tick: Int) -> [String] {
        zip(letters, signal).enumerated().map { row, line in
            let edge = tick * 2 - row
            let word = line.0.enumerated().map { column, character -> String in
                guard column <= edge, character != " " else { return " " }
                return color("\(character)", edge - column < 3 ? white : ramp[column * 6 / 19])
            }.joined()
            let waves = zip(line.1.shape, line.1.part).map { character, part -> String in
                guard let index = part.wholeNumberValue, tick >= 13 + index * 3 else { return " " }
                let lit = (tick - 13) / 3 % 9 == index
                return color("\(character)", lit ? white : ramp[5 + index])
            }.joined()
            return "  " + word + "  " + waves
        }
    }
}
