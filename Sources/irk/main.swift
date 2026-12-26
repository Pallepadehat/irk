import Foundation
import IRKCore

let version = "0.4.0"
let usage = """
irk \(version) - get a Bluetooth device's IRK for Home Assistant

USAGE
  irk                   Pick a device and get its key
  irk list              List devices
  irk get <device>      Print the key of a device, by name or address
  irk decode [file]     Print the key from a keychain record (file or stdin)

OPTIONS
  --base64              Print the key as base64 instead of hex
  -h, --help
  -v, --version
"""
let noDevices = "no devices found. Pair one with this Mac in System Settings > Bluetooth first"

func find(_ query: String) throws -> Device {
    let matches = findDevices(matching: query, in: try Keychain.devices())
    guard let device = matches.first else { throw Failure("no device matches \"\(query)\". See: irk list") }
    guard matches.count == 1 else {
        let options = matches.map { "  \($0.address)  \($0.name ?? "")" }.joined(separator: "\n")
        throw Failure("\"\(query)\" matches several devices, use an address:\n\(options)")
    }
    return device
}

func run() throws {
    var base64 = false
    var arguments: [String] = []
    for argument in CommandLine.arguments.dropFirst() {
        switch argument {
        case "-h", "--help": print(usage); return
        case "-v", "--version": print(version); return
        case "--base64": base64 = true
        case let option where option.hasPrefix("-") && option != "-":
            throw Failure("unknown option \(option). See: irk --help")
        default: arguments.append(argument)
        }
    }
    func show(_ irk: IRK) { print(base64 ? irk.base64 : irk.hex) }

    let rest = Array(arguments.dropFirst())
    switch (arguments.first, rest.count) {
    case (nil, _):
        guard let irk = try Picker.run() else { exit(130) }
        // The picker already shows the hex key on screen.
        if base64 || isatty(STDOUT_FILENO) == 0 { show(irk) }
    case ("list", 0):
        let devices = try Keychain.devices()
        guard !devices.isEmpty else { throw Failure(noDevices) }
        for device in devices { print("\(device.address)  \(device.name ?? "Unknown")") }
    case ("get", 1):
        show(try decodeIRK(from: Keychain.record(for: find(rest[0]))))
    case ("decode", 0...1):
        let data = try rest.first.flatMap { $0 == "-" ? nil : $0 }
            .map { try Data(contentsOf: URL(fileURLWithPath: $0)) }
            ?? FileHandle.standardInput.readDataToEndOfFile()
        show(try decodeIRK(from: data))
    default:
        throw Failure("unexpected arguments. See: irk --help")
    }
}

do {
    try run()
} catch {
    let message = error is Failure || error is DecodeError ? "\(error)" : error.localizedDescription
    FileHandle.standardError.write(Data("irk: \(message)\n".utf8))
    exit(1)
}
