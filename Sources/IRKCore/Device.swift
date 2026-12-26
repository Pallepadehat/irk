import Foundation

public struct Device: Equatable {
    public let account: String
    public let address: String
    public var name: String?
    /// Stored only in iCloud, so it has to be read through Keychain Access.
    public var isCloud = false

    public init(account: String, address: String, name: String? = nil) {
        self.account = account
        self.address = address
        self.name = name
    }

    /// Parses accounts such as "Public AA:BB:CC:DD:EE:FF Random 11:22:33:44:55:66".
    /// Records with only a random address are skipped: they can't be matched to a device.
    public init?(account: String, names: [String: String] = [:]) {
        let pattern = "Public:?\\s+((?:[0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2})"
        guard let range = account.range(of: pattern, options: .regularExpression) else { return nil }
        let address = normalizeAddress(String(account[range].suffix(17)))
        self.init(account: account, address: address, name: names[address])
    }
}

public func normalizeAddress(_ text: String) -> String {
    text.uppercased().replacingOccurrences(of: "-", with: ":")
}

/// An exact address or name wins; otherwise any device whose name contains the query.
public func findDevices(matching query: String, in devices: [Device]) -> [Device] {
    let address = normalizeAddress(query)
    let exact = devices.filter {
        $0.address == address || $0.name?.caseInsensitiveCompare(query) == .orderedSame
    }
    if !exact.isEmpty { return exact }
    return devices.filter { $0.name?.localizedCaseInsensitiveContains(query) == true }
}

/// Maps addresses to names from `system_profiler -json SPBluetoothDataType`.
public func parseDeviceNames(_ json: Data) -> [String: String] {
    guard let root = try? JSONSerialization.jsonObject(with: json) as? [String: Any],
          let sections = root["SPBluetoothDataType"] as? [[String: Any]] else { return [:] }
    var names: [String: String] = [:]
    for section in sections {
        for key in ["device_connected", "device_not_connected"] {
            for entry in section[key] as? [[String: Any]] ?? [] {
                for (name, info) in entry {
                    if let address = (info as? [String: Any])?["device_address"] as? String {
                        names[normalizeAddress(address)] = name
                    }
                }
            }
        }
    }
    return names
}
