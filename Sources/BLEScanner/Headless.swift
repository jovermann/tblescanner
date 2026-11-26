// Copyright (c) 2026 Johannes Overmann. Licensed under the Boost Software License 1.0.
import Foundation

/// Runs a bounded scan and prints progress and a final sorted summary.
enum HeadlessRunner {
    /// Execute a scan until the duration or requested frame count is reached.
    static func run(options: Options) {
        var state = ScanState()
        var scanner: BluetoothScanner?
        var timer: Timer?
        var demoTimer: Timer?
        var finished = false
        let start = Date()

        /// Finish once and print a stable, sorted device summary.
        func finish() {
            guard !finished else { return }
            finished = true
            scanner?.stop()
            timer?.invalidate()
            demoTimer?.invalidate()
            let records = state.sorted(by: options.sort, ascending: options.ascending)
            if options.json {
                let devices: [[String: Any]] = records.map { record in
                    ["identifier": record.id.uuidString, "name": record.displayName, "rssi": record.rssi,
                     "received": record.advertisementCount, "lastSeen": ISO8601DateFormatter().string(from: record.lastSeen),
                     "advertisingData": record.advertisingData]
                }
                let summary: [String: Any] = ["type": "summary", "totalAdvertisements": state.totalAdvertisements, "deviceCount": records.count, "devices": devices]
                if let bytes = try? JSONSerialization.data(withJSONObject: summary, options: [.sortedKeys]), let line = String(data: bytes, encoding: .utf8) { print(line) }
            } else {
                print("Total advertisements: \(state.totalAdvertisements); devices: \(state.devices.count)")
                for record in records {
                    print("\(record.advertisementCount)\t\(record.rssi) dBm\t\(record.id.uuidString)\t\(record.displayName)\t\(record.lastSeen.timeIntervalSince(start).rounded(to: 3)) s\t\(record.advertisingSummary)")
                }
            }
            fflush(stdout)
        }

        /// Count and optionally print a single advertising frame.
        func receive(_ id: UUID, _ name: String?, _ rssi: Int, _ data: [String: String], _ date: Date) {
            let record = state.receive(id: id, name: name, rssi: rssi, data: data, at: date)
            if options.json {
                let object: [String: Any] = ["identifier": id.uuidString, "name": record.displayName, "rssi": rssi, "received": record.advertisementCount, "advertisingData": data, "timestamp": ISO8601DateFormatter().string(from: date)]
                if let bytes = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]), let line = String(data: bytes, encoding: .utf8) { print(line) }
            } else if options.verbose {
                print("\(id.uuidString) \(record.displayName): \(rssi) dBm; received \(record.advertisementCount); \(record.advertisingSummary)")
            }
            if options.json || options.verbose { fflush(stdout) }
            if options.count > 0 && state.totalAdvertisements >= options.count { finish() }
        }

        timer = Timer.scheduledTimer(withTimeInterval: options.duration, repeats: false) { _ in finish() }
        if options.demo {
            let ids = [UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, UUID(uuidString: "00000000-0000-0000-0000-000000000002")!]
            var index = 0
            demoTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in
                let id = ids[index % 3 == 2 ? 1 : 0]
                receive(id, id == ids[0] ? "Demo sensor" : "Demo beacon", -45 - index, ["Manufacturer data": "01 02", "Local name": "Demo", "Connectable": "Yes"], Date())
                index += 1
            }
        } else {
            let liveScanner = BluetoothScanner()
            liveScanner.onAdvertisement = receive
            liveScanner.onStatus = { fputs("Bluetooth: \($0)\n", stderr) }
            scanner = liveScanner
            liveScanner.start()
        }
        while !finished { RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.1)) }
    }
}

/// Round a floating point value for concise summary output.
private extension Double {
    func rounded(to digits: Int) -> Double {
        let factor = pow(10, Double(digits))
        return (self * factor).rounded() / factor
    }
}
