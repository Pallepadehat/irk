import Foundation
import IRKCore
import Security

struct Failure: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

enum Keychain {
    private static let service = "BluetoothLE"

    static func devices() throws -> [Device] {
        var result: CFTypeRef?
        let status = SecItemCopyMatching([
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecMatchLimit: kSecMatchLimitAll,
            kSecReturnAttributes: true,
        ] as CFDictionary, &result)
        if status == errSecItemNotFound { return [] }
        try check(status)

        let names = deviceNames()
        return (result as? [[CFString: Any]] ?? [])
            .compactMap { $0[kSecAttrAccount] as? String }
            .compactMap { Device(account: $0, names: names) }
            .sorted { ($0.name ?? "~", $0.address) < ($1.name ?? "~", $1.address) }
    }

    /// macOS asks the user for approval before this returns.
    static func record(for device: Device) throws -> Data {
        var result: CFTypeRef?
        try check(SecItemCopyMatching([
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: device.account,
            kSecMatchLimit: kSecMatchLimitOne,
            kSecReturnData: true,
        ] as CFDictionary, &result))
        guard let data = result as? Data else { throw Failure("the keychain returned no data") }
        return data
    }

    private static func check(_ status: OSStatus) throws {
        guard status != errSecSuccess else { return }
        if status == errSecUserCanceled || status == errSecAuthFailed {
            throw Failure("macOS didn't approve reading the key. Try again")
        }
        let message = SecCopyErrorMessageString(status, nil) as String? ?? "unknown error"
        throw Failure("keychain: \(message) (\(status))")
    }

    private static func deviceNames() -> [String: String] {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        process.arguments = ["-json", "SPBluetoothDataType"]
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return [:] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return parseDeviceNames(data)
    }
}
