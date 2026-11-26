// Copyright (c) 2026 Johannes Overmann. Licensed under the Boost Software License 1.0.
import CoreBluetooth
import Foundation
import XCTest
@testable import BLEScanner

/// Tests hardware independent scan behavior and command line actions.
final class BLEScannerTests: XCTestCase {
    /// Stable identifiers used by sorting and counting tests.
    private let a = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
    /// Second stable identifier.
    private let b = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!

    /// Repeated callbacks increment both counts, replace advertising data, and retain a useful name.
    func testReceiveAndClear() {
        var state = ScanState()
        let first = Date(timeIntervalSince1970: 100)
        state.receive(id: a, name: "Sensor", rssi: -60, data: ["Local name": "Sensor"], at: first)
        state.receive(id: a, name: nil, rssi: -40, data: ["Manufacturer data": "AA BB"], at: first.addingTimeInterval(1))
        state.receive(id: b, name: nil, rssi: -90, data: [:], at: first)
        XCTAssertEqual(state.totalAdvertisements, 3)
        XCTAssertEqual(state.devices[a]?.advertisementCount, 2)
        XCTAssertEqual(state.devices[a]?.name, "Sensor")
        XCTAssertEqual(state.devices[a]?.rssi, -40)
        XCTAssertEqual(state.devices[a]?.lastSeen, first.addingTimeInterval(1))
        XCTAssertEqual(state.devices[a]?.advertisingData, ["Manufacturer data": "AA BB"])
        XCTAssertEqual(state.devices[b]?.displayName, "(unnamed)")
        state.clear()
        XCTAssertTrue(state.devices.isEmpty)
        XCTAssertEqual(state.totalAdvertisements, 0)
    }

    /// Every supported column sorts in either direction, with busiest first by default.
    func testSorting() {
        var state = ScanState()
        let date = Date(timeIntervalSince1970: 100)
        state.receive(id: a, name: "Zulu", rssi: -80, data: ["Connectable": "No", "Manufacturer data": "01 02"], at: date)
        state.receive(id: b, name: "Alpha", rssi: -30, data: ["Connectable": "Yes", "Manufacturer data": "AA BB"], at: date.addingTimeInterval(2))
        state.receive(id: b, name: nil, rssi: -30, data: ["Connectable": "Yes", "Manufacturer data": "AA BB"], at: date.addingTimeInterval(3))
        XCTAssertEqual(state.sorted().map(\.id), [b, a])
        for (column, ascendingFirst) in [(SortColumn.name, b), (.identifier, a), (.rssi, a), (.lastSeen, a), (.received, a), (.connectable, a), (.manufacturer, a)] {
            XCTAssertEqual(state.sorted(by: column, ascending: true).first?.id, ascendingFirst, "\(column)")
            XCTAssertEqual(state.sorted(by: column, ascending: false).first?.id, ascendingFirst == a ? b : a, "\(column)")
        }
    }

    /// Detail text includes all requested fields and latest advertising values.
    func testDetails() {
        let date = Date(timeIntervalSince1970: 100)
        let record = DeviceRecord(id: a, name: "Sensor", rssi: -45, advertisementCount: 7, lastSeen: date, advertisingData: ["Service UUIDs": "180F", "Manufacturer data": "AA BB", "Connectable": "Yes"])
        let details = record.details(at: date.addingTimeInterval(2.5))
        for text in ["Sensor", a.uuidString, "MAC address: unavailable", "-45 dBm", "Advertisements received: 7", "2.5 s ago", "Manufacturer data: AA BB"] {
            XCTAssertTrue(details.contains(text), text)
        }
        XCTAssertEqual(record.connectableText, "Yes")
        XCTAssertEqual(record.manufacturerBytes, "AA BB")
        XCTAssertEqual(record.sortedAdvertisingFields.map(\.key), ["Connectable", "Manufacturer data", "Service UUIDs"])
        XCTAssertTrue(details.range(of: "Connectable: Yes\nManufacturer data: AA BB\nService UUIDs: 180F") != nil)
        XCTAssertEqual(record.advertisingSummary, "Connectable: Yes; Manufacturer data: AA BB; Service UUIDs: 180F")
        let empty = DeviceRecord(id: b, name: "", rssi: -80, advertisementCount: 1, lastSeen: date, advertisingData: [:])
        XCTAssertEqual(empty.connectableText, "Unknown")
        XCTAssertEqual(empty.manufacturerBytes, "—")
    }

    /// Publication times remain at least 200 ms apart while the first is immediate.
    func testThrottle() {
        var throttle = PublishThrottle()
        let start = Date(timeIntervalSince1970: 100)
        XCTAssertEqual(throttle.nextDate(after: start), start)
        throttle.published(at: start)
        XCTAssertEqual(throttle.nextDate(after: start.addingTimeInterval(0.05)), start.addingTimeInterval(0.2))
        XCTAssertEqual(throttle.nextDate(after: start.addingTimeInterval(0.25)), start.addingTimeInterval(0.25))
    }

    /// Well known advertising values display names, UUIDs, and full bytes.
    func testAdvertisingFormatting() {
        let uuid = CBUUID(string: "180F")
        let fields = AdvertisingFormatter.fields([
            CBAdvertisementDataLocalNameKey: "Beacon",
            CBAdvertisementDataManufacturerDataKey: Data([0, 15, 255]),
            CBAdvertisementDataServiceUUIDsKey: [uuid],
            CBAdvertisementDataServiceDataKey: [uuid: Data([1, 2])],
            CBAdvertisementDataIsConnectable: true,
            "Other": 42
        ])
        XCTAssertEqual(fields["Local name"], "Beacon")
        XCTAssertEqual(fields["Manufacturer data"], "00 0F FF")
        XCTAssertEqual(fields["Service UUIDs"], "180F")
        XCTAssertEqual(fields["Service data"], "180F: 01 02")
        XCTAssertEqual(fields["Other"], "42")
        XCTAssertEqual(fields["Connectable"], "Yes")
        XCTAssertEqual(AdvertisingFormatter.fields([CBAdvertisementDataIsConnectable: false])["Connectable"], "No")
    }

    /// Headless actions parse correctly and invalid inputs fail before scanning.
    func testOptions() throws {
        let options = try Options.parse(["--headless", "--duration", "1.5", "--count", "3", "--sort", "rssi", "--ascending", "--json", "--demo", "-v"])
        XCTAssertTrue(options.headless)
        XCTAssertEqual(options.duration, 1.5)
        XCTAssertEqual(options.count, 3)
        XCTAssertEqual(options.sort, .rssi)
        XCTAssertTrue(options.ascending && options.json && options.demo && options.verbose)
        XCTAssertEqual(try Options.parse([]).sort, .received)
        XCTAssertEqual(try Options.parse(["--headless", "--sort", "connectable"]).sort, .connectable)
        XCTAssertEqual(try Options.parse(["--headless", "--sort", "manufacturer"]).sort, .manufacturer)
        for args in [["--bad"], ["--duration"], ["--duration", "0"], ["--duration", "NaN"], ["--count", "-1"], ["--sort", "bogus"], ["--json"], ["--demo"]] {
            XCTAssertThrowsError(try Options.parse(args), "\(args)")
        }
        XCTAssertTrue(Options.usage.contains("Usage: BLEScanner [OPTIONS]"))
    }

    /// The published model coalesces a burst and exposes the latest frame.
    func testViewModelCoalescing() {
        let model = ScannerViewModel()
        for number in 0..<5 { model.receive(id: a, name: "Sensor", rssi: -50 + number, data: [:], at: Date()) }
        let expectation = expectation(description: "coalesced publication")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            XCTAssertEqual(model.rows.count, 1)
            XCTAssertEqual(model.rows.first?.advertisementCount, 5)
            XCTAssertEqual(model.totalAdvertisements, 5)
            model.clear()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                XCTAssertTrue(model.rows.isEmpty)
                XCTAssertEqual(model.totalAdvertisements, 0)
                expectation.fulfill()
            }
        }
        waitForExpectations(timeout: 2)
    }

    /// The real executable exits after the requested count and prints sorted output.
    func testHeadlessDemoProcess() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let executable = root.appendingPathComponent(".build/debug/BLEScanner")
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: executable.path))
        let process = Process()
        process.executableURL = executable
        process.arguments = ["--headless", "--demo", "--count", "5", "--json"]
        let output = Pipe()
        process.standardOutput = output
        try process.run()
        process.waitUntilExit()
        let text = String(data: output.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        XCTAssertEqual(process.terminationStatus, 0)
        let lines = text.split(separator: "\n")
        XCTAssertEqual(lines.count, 6)
        for line in lines.prefix(5) {
            let object = try JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any]
            XCTAssertNotNil(object?["advertisingData"])
            XCTAssertNotNil(object?["rssi"])
        }
        let summary = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(lines[5].utf8)) as? [String: Any])
        XCTAssertEqual(summary["type"] as? String, "summary")
        XCTAssertEqual(summary["totalAdvertisements"] as? Int, 5)
        XCTAssertEqual(summary["deviceCount"] as? Int, 2)
        let devices = try XCTUnwrap(summary["devices"] as? [[String: Any]])
        XCTAssertEqual(devices.map { $0["name"] as? String }, ["Demo sensor", "Demo beacon"])
    }
}
