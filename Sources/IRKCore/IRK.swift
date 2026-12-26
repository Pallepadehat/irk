import Foundation

/// A 16-byte Bluetooth Identity Resolving Key, stored in the order macOS uses.
public struct IRK: Equatable {
    public static let length = 16
    private let keychainBytes: Data

    public init?(keychainBytes: Data) {
        guard keychainBytes.count == Self.length else { return nil }
        self.keychainBytes = Data(keychainBytes)
    }

    /// Exactly what the keychain holds. Home Assistant reverses base64 keys itself.
    public var base64: String { keychainBytes.base64EncodedString() }

    /// Reversed relative to the keychain, which is the order ESPresense and
    /// Home Assistant expect from a hex key.
    public var hex: String {
        keychainBytes.reversed().map { String(format: "%02x", $0) }.joined()
    }
}

public enum DecodeError: Error, Equatable, CustomStringConvertible {
    case notAKeychainRecord
    case noRemoteIRK
    case badLength(Int)

    public var description: String {
        switch self {
        case .notAKeychainRecord:
            return "this isn't a Bluetooth keychain record (expected XML, or a base64 key)"
        case .noRemoteIRK:
            return "this record has no Remote IRK, so the device didn't share one"
        case .badLength(let count):
            return "the Remote IRK is \(count) bytes, expected \(IRK.length)"
        }
    }
}

/// Reads the "Remote IRK" from a Bluetooth keychain record, or from a bare base64 key.
public func decodeIRK(from data: Data) throws -> IRK {
    if let plist = try? PropertyListSerialization.propertyList(from: data, format: nil),
       plist is [String: Any] {
        guard let bytes = findRemoteIRK(in: plist) else { throw DecodeError.noRemoteIRK }
        guard let irk = IRK(keychainBytes: bytes) else { throw DecodeError.badLength(bytes.count) }
        return irk
    }
    if let text = String(data: data, encoding: .utf8),
       let bytes = Data(base64Encoded: text.trimmingCharacters(in: .whitespacesAndNewlines)),
       let irk = IRK(keychainBytes: bytes) {
        return irk
    }
    throw DecodeError.notAKeychainRecord
}

private func findRemoteIRK(in value: Any) -> Data? {
    guard let dict = value as? [String: Any] else { return nil }
    if let match = dict.first(where: { $0.key.lowercased() == "remote irk" })?.value as? Data {
        return match
    }
    return dict.values.lazy.compactMap(findRemoteIRK).first
}
