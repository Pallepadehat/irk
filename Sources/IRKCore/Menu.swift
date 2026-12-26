public enum Key: Equatable {
    case up, down, enter, quit, other
}

/// Splits raw terminal input into keys.
public func parseKeys(_ bytes: [UInt8]) -> [Key] {
    var keys: [Key] = []
    var rest = bytes[...]
    while let byte = rest.popFirst() {
        switch byte {
        case 0x1B:
            guard let next = rest.first, next == UInt8(ascii: "[") || next == UInt8(ascii: "O") else {
                keys.append(.quit)
                continue
            }
            rest.removeFirst()
            // Skip parameters such as the "1;2" in Shift-Up, up to the final letter.
            var final = rest.popFirst()
            while let byte = final, byte < 0x40 { final = rest.popFirst() }
            keys.append(final == UInt8(ascii: "A") ? .up : final == UInt8(ascii: "B") ? .down : .other)
        case UInt8(ascii: "k"): keys.append(.up)
        case UInt8(ascii: "j"): keys.append(.down)
        case 0x0D, 0x0A: keys.append(.enter)
        case 0x03, 0x04, UInt8(ascii: "q"): keys.append(.quit)
        default: keys.append(.other)
        }
    }
    return keys
}

/// A selection that wraps around, with a window that keeps it in view.
public struct Menu {
    public let count: Int
    public private(set) var selected = 0

    public init(count: Int) { self.count = count }

    public mutating func move(_ step: Int) {
        guard count > 0 else { return }
        selected = ((selected + step) % count + count) % count
    }

    public func visible(limit: Int) -> Range<Int> {
        let size = min(max(limit, 1), count)
        let start = min(max(selected - size / 2, 0), count - size)
        return start..<(start + size)
    }
}
