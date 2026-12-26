import AppKit
import Foundation
import IRKCore

let version = "0.2.0"
let usage = """
Get the Bluetooth Identity Resolving Key of your Apple devices.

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

func show(_ irk: IRK, as format: Format) {
    switch format {
    case .text: Terminal.result(irk)
    case .hex: print(irk.hex)
    case .base64: print(irk.base64)
    }
}

func list() throws {
    let devices = try Keychain.devices()
    guard !devices.isEmpty else {
        Terminal.info("No devices paired directly with this Mac. For iCloud devices, run irk without arguments.")
        return
    }
    Terminal.devices(devices)
}

func get(_ query: String, as format: Format) throws {
    let matches = findDevices(matching: query, in: try Keychain.devices())
    guard let device = matches.first else {
        throw Failure("no paired device matches \"\(query)\". If it syncs through iCloud, run irk without arguments")
    }
    guard matches.count == 1 else {
        let options = matches.map { "  \($0.address)  \($0.name ?? "")" }.joined(separator: "\n")
        throw Failure("\"\(query)\" matches several devices, use an address:\n\(options)")
    }
    Terminal.info("macOS may ask for permission to read \(device.name ?? device.address).")
    show(try decodeIRK(from: Keychain.record(for: device)), as: format)
}

func decode(_ path: String?, as format: Format) throws {
    let data: Data
    if let path, path != "-" {
        data = try Data(contentsOf: URL(fileURLWithPath: path))
    } else {
        if isatty(STDIN_FILENO) != 0 { Terminal.info("Paste the record, then press Control-D.") }
        data = FileHandle.standardInput.readDataToEndOfFile()
    }
    show(try decodeIRK(from: data), as: format)
}

func guide(as format: Format) throws {
    Terminal.steps([
        ("Select \"Local Items\" in the sidebar", "It's called \"iCloud\" before macOS 26"),
        ("Search for \"Bluetooth\"", ""),
        ("Open the \"Public\" record with your device's address",
         "On the device: Settings > General > About > Bluetooth"),
        ("Tick \"Show password\", then select all of the XML and copy it", ""),
    ])
    let pasteboard = NSPasteboard.general
    var seen = pasteboard.changeCount

    let open = Process()
    open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    open.arguments = ["-b", "com.apple.keychainaccess"]
    try open.run()
    open.waitUntilExit()
    if open.terminationStatus != 0 {
        Terminal.warning("Couldn't open Keychain Access. Please open it yourself.")
    }

    let irk: IRK = Terminal.wait("Waiting for you to copy it. Control-C to stop.") {
        guard pasteboard.changeCount != seen else { return nil }
        seen = pasteboard.changeCount
        guard let text = pasteboard.string(forType: .string) else { return nil }
        do {
            return try decodeIRK(from: Data(text.utf8))
        } catch DecodeError.notAKeychainRecord {
            return nil
        } catch {
            Terminal.warning("\(error). Try another record.")
            return nil
        }
    }
    // The record also holds pairing keys, so don't leave it lying around.
    pasteboard.clearContents()
    Terminal.success("Found it. The clipboard has been cleared.")
    show(irk, as: format)
}

func run() throws {
    var format = Format.text
    var arguments: [String] = []
    for argument in CommandLine.arguments.dropFirst() {
        switch argument {
        case "-h", "--help": Terminal.banner(); print(usage); return
        case "-v", "--version": print(version); return
        case "--hex": format = .hex
        case "--base64": format = .base64
        case let option where option.hasPrefix("-") && option != "-":
            throw Failure("unknown option \(option). See: irk --help")
        default: arguments.append(argument)
        }
    }
    let rest = Array(arguments.dropFirst())
    if format == .text { Terminal.banner() }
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
    case let error as Failure: Terminal.error("\(error)")
    case let error as DecodeError: Terminal.error("\(error)")
    default: Terminal.error(error.localizedDescription)
    }
    exit(1)
}
