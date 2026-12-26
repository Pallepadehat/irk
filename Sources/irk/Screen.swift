import Foundation
import IRKCore

/// Draws frames in place on the controlling terminal and reads keys from it.
/// Using /dev/tty keeps `curl ... | sh` and `irk | pbcopy` working.
final class Screen {
    private let tty: Int32
    private var original = termios()
    private var height = 0

    init?() {
        guard ProcessInfo.processInfo.environment["TERM"] != "dumb" else { return nil }
        tty = Darwin.open("/dev/tty", O_RDWR)
        guard tty >= 0 else { return nil }
        guard tcgetattr(tty, &original) == 0 else { Darwin.close(tty); return nil }
        var raw = original
        raw.c_lflag &= ~tcflag_t(ICANON | ECHO | ISIG)
        withUnsafeMutableBytes(of: &raw.c_cc) {
            $0[Int(VMIN)] = 0
            $0[Int(VTIME)] = 0
        }
        tcsetattr(tty, TCSAFLUSH, &raw)
        write("\u{1B}[?25l\u{1B}[?7l") // hide the cursor, don't wrap long lines
    }

    func close() {
        write("\u{1B}[?7h\u{1B}[?25h")
        tcsetattr(tty, TCSAFLUSH, &original)
        Darwin.close(tty)
    }

    var rows: Int {
        var size = winsize()
        return ioctl(tty, TIOCGWINSZ, &size) == 0 && size.ws_row > 0 ? Int(size.ws_row) : 24
    }

    func draw(_ lines: [String]) {
        let up = height > 0 ? "\u{1B}[\(height)A" : ""
        write("\r" + up + lines.map { $0 + "\u{1B}[K\r\n" }.joined() + "\u{1B}[J")
        height = lines.count
    }

    func keys() -> [Key] {
        var buffer = [UInt8](repeating: 0, count: 64)
        let count = read(tty, &buffer, buffer.count)
        return count > 0 ? parseKeys(Array(buffer.prefix(count))) : []
    }

    private func write(_ text: String) {
        var bytes = Array(text.utf8)[...]
        while !bytes.isEmpty {
            let count = bytes.withUnsafeBytes { Darwin.write(tty, $0.baseAddress, $0.count) }
            if count < 0 && errno == EINTR { continue }
            guard count > 0 else { return }
            bytes = bytes.dropFirst(count)
        }
    }
}
