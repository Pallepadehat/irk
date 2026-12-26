import XCTest
@testable import IRKCore

final class IRKCoreTests: XCTestCase {
    // Made-up key: bytes 00 01 02 ... 0f.
    let base64 = "AAECAwQFBgcICQoLDA0ODw=="
    let hex = "0f0e0d0c0b0a09080706050403020100"

    func record(_ body: String) -> Data {
        Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict>\(body)</dict></plist>
        """.utf8)
    }

    func testDecodesRecordAndReversesHex() throws {
        let irk = try decodeIRK(from: record("""
        <key>Local IRK</key><data>/////////////////////w==</data>
        <key>Remote IRK</key><data>
        \(base64)
        </data>
        """))
        XCTAssertEqual(irk.base64, base64)
        XCTAssertEqual(irk.hex, hex)
    }

    func testDecodesNestedRecord() throws {
        let nested = record("<key>Keys</key><dict><key>Remote IRK</key><data>\(base64)</data></dict>")
        XCTAssertEqual(try decodeIRK(from: nested).hex, hex)
    }

    func testDecodesBareBase64() throws {
        XCTAssertEqual(try decodeIRK(from: Data("\(base64)\n".utf8)).hex, hex)
    }

    func testRejectsBadInput() {
        func assertThrows(_ data: Data, _ expected: DecodeError) {
            XCTAssertThrowsError(try decodeIRK(from: data)) { XCTAssertEqual($0 as? DecodeError, expected) }
        }
        assertThrows(Data("hello".utf8), .notAKeychainRecord)
        assertThrows(Data(), .notAKeychainRecord)
        assertThrows(record("<key>Local IRK</key><data>\(base64)</data>"), .noRemoteIRK)
        assertThrows(record("<key>Remote IRK</key><data>AAEC</data>"), .badLength(3))
    }

    func testParsesAccounts() {
        let names = ["AA:BB:CC:DD:EE:FF": "Watch"]
        let device = Device(account: "Public aa-bb-cc-dd-ee-ff Random 11:22:33:44:55:66", names: names)
        XCTAssertEqual(device?.address, "AA:BB:CC:DD:EE:FF")
        XCTAssertEqual(device?.name, "Watch")
        XCTAssertEqual(Device(account: "Public: AA:BB:CC:DD:EE:FF")?.address, "AA:BB:CC:DD:EE:FF")
        XCTAssertNil(Device(account: "Random 11:22:33:44:55:66"))
    }

    func testFindsDevices() {
        let watch = Device(account: "a", address: "AA:BB:CC:DD:EE:01", name: "Watch")
        let old = Device(account: "b", address: "AA:BB:CC:DD:EE:02", name: "Old Watch")
        XCTAssertEqual(findDevices(matching: "watch", in: [watch, old]), [watch])
        XCTAssertEqual(findDevices(matching: "wat", in: [watch, old]), [watch, old])
        XCTAssertEqual(findDevices(matching: "aa-bb-cc-dd-ee-02", in: [watch, old]), [old])
        XCTAssertEqual(findDevices(matching: "phone", in: [watch, old]), [])
    }

    func testParsesDeviceNames() {
        let json = Data(#"{"SPBluetoothDataType":[{"device_not_connected":[{"Watch":{"device_address":"AA:BB:CC:DD:EE:FF"}}]}]}"#.utf8)
        XCTAssertEqual(parseDeviceNames(json), ["AA:BB:CC:DD:EE:FF": "Watch"])
        XCTAssertEqual(parseDeviceNames(Data("nope".utf8)), [:])
    }

    func testParsesKeys() {
        XCTAssertEqual(parseKeys(Array("\u{1B}[A\u{1B}OBjk\rqx".utf8)), [.up, .down, .down, .up, .enter, .quit, .other])
        XCTAssertEqual(parseKeys(Array("\u{1B}[1;2A\u{1B}[3~".utf8)), [.up, .other])
        XCTAssertEqual(parseKeys([0x1B]), [.quit])
        XCTAssertEqual(parseKeys([0x03]), [.quit])
    }

    func testMenuWrapsAndScrolls() {
        var menu = Menu(count: 5)
        XCTAssertEqual(menu.visible(limit: 3), 0..<3)
        menu.move(-1)
        XCTAssertEqual(menu.selected, 4)
        XCTAssertEqual(menu.visible(limit: 3), 2..<5)
        XCTAssertEqual(menu.visible(limit: 9), 0..<5)
        menu.move(1)
        XCTAssertEqual(menu.selected, 0)
        XCTAssertEqual(menu.visible(limit: -4), 0..<1)
    }
}
