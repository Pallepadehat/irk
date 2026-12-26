import AppKit
import Foundation
import IRKCore

let version = "0.1.0"
let usage = """
irk \(version) - get the Bluetooth Identity Resolving Key of your Apple devices

USAGE
  irk                       Guided: open Keychain Access and decode what you copy
  irk list                  List devices paired directly with this Mac
  irk get <name|address>    Read the key of a device from that list
  irk decode [file]         Decode a record from a file or stdin

OPTIONS
  --hex        Print only the hex key
  --base64     Print only the base64 key
  -h, --help
  -v, --version
"""

enum Format { case text, hex, base64 }

func note(_ text: String) {
    FileHandle.standardError.write(Data((text + "\n").utf8))
}

func show(_ irk: IRK, as format: Format) {
    switch format {
    case .text: print("hex     \(irk.hex)\nbase64  \(irk.base64)")
    case .hex: print(irk.hex)
    case .base64: print(irk.base64)
    }
}

func list() throws {
    let devices = try Keychain.devices()
    guard !devices.isEmpty else {
        note("No devices paired directly with this Mac. For iCloud devices, run: irk")
        return
    }
    for device in devices { print("\(device.address)  \(device.name ?? "(unknown)")") }
}

func get(_ query: String, as format: Format) throws {
    let matches = findDevices(matching: query, in: try Keychain.devices())
    guard let device = matches.first else {
        throw Failure("no paired device matches \"\(query)\". If it syncs through iCloud, run: irk")
    }
    guard matches.count == 1 else {
        let options = matches.map { "  \($0.address)  \($0.name ?? "")" }.joined(separator: "\n")
        throw Failure("\"\(query)\" matches several devices, use an address:\n\(options)")
    }
    note("macOS may ask for permission to read \(device.name ?? device.address).")
    show(try decodeIRK(from: Keychain.record(for: device)), as: format)
}

func decode(_ path: String?, as format: Format) throws {
    let data: Data
    if let path, path != "-" {
        data = try Data(contentsOf: URL(fileURLWithPath: path))
    } else {
        if isatty(STDIN_FILENO) != 0 { note("Paste the record, then press Control-D.") }
        data = FileHandle.standardInput.readDataToEndOfFile()
    }
    show(try decodeIRK(from: data), as: format)
}

func guide(as format: Format) throws {
    note("""
    Opening Keychain Access.

      1. Select "Local Items" in the sidebar ("iCloud" before macOS 26).
      2. Search for: Bluetooth
      3. Open the record whose account shows "Public" and your device's address.
         On the device: Settings > General > About > Bluetooth.
      4. Tick "Show password", then select all of the XML and copy it.

    Waiting for you to copy it. Press Control-C to stop.
    """)
    let pasteboard = NSPasteboard.general
    var seen = pasteboard.changeCount

    let open = Process()
    open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    open.arguments = ["-b", "com.apple.keychainaccess"]
    try open.run()
    open.waitUntilExit()
    if open.terminationStatus != 0 { note("Couldn't open Keychain Access. Please open it yourself.") }

    while true {
        Thread.sleep(forTimeInterval: 0.4)
        guard pasteboard.changeCount != seen else { continue }
        seen = pasteboard.changeCount
        guard let text = pasteboard.string(forType: .string) else { continue }
        do {
            let irk = try decodeIRK(from: Data(text.utf8))
            // The record also holds pairing keys, so don't leave it lying around.
            pasteboard.clearContents()
            note("Found it. The clipboard has been cleared.\n")
            show(irk, as: format)
            return
        } catch DecodeError.notAKeychainRecord {
            continue
        } catch {
            note("\(error). Try another record.")
        }
    }
}

func run() throws {
    var format = Format.text
    var arguments: [String] = []
    for argument in CommandLine.arguments.dropFirst() {
        switch argument {
        case "-h", "--help": print(usage); return
        case "-v", "--version": print(version); return
        case "--hex": format = .hex
        case "--base64": format = .base64
        case let option where option.hasPrefix("-") && option != "-":
            throw Failure("unknown option \(option). See: irk --help")
        default: arguments.append(argument)
        }
    }
    let rest = Array(arguments.dropFirst())
    switch (arguments.first, rest.count) {
    case (nil, _): try guide(as: format)
    case ("list", 0): try list()
    case ("get", 1): try get(rest[0], as: format)
    case ("decode", 0...1): try decode(rest.first, as: format)
    default: throw Failure("unexpected arguments. See: irk --help")
    }
}

do {
    try run()
} catch {
    switch error {
    case let error as Failure: note("irk: \(error)")
    case let error as DecodeError: note("irk: \(error)")
    default: note("irk: \(error.localizedDescription)")
    }
    exit(1)
}
