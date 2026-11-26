// Copyright (c) 2026 Johannes Overmann. Licensed under the Boost Software License 1.0.
import Foundation

/// One discovered peripheral and its most recent advertising frame.
struct DeviceRecord: Identifiable, Equatable {
    /// CoreBluetooth's stable identifier; macOS does not expose the BLE MAC address.
    let id: UUID
    /// Latest nonempty advertised or peripheral name.
    var name: String
    /// Signal strength of the most recent advertising frame.
    var rssi: Int
    /// Number of advertising callbacks received for this peripheral.
    var advertisementCount: Int
    /// Time of the most recent advertising callback.
    var lastSeen: Date
    /// Latest advertising fields, ordered by name for display and output.
    var advertisingData: [String: String]

    /// A readable name even for unnamed peripherals.
    var displayName: String { name.isEmpty ? "(unnamed)" : name }

    /// Whether the latest frame says the peripheral can be connected to.
    var connectableText: String { advertisingData["Connectable"] ?? "Unknown" }

    /// Complete manufacturer bytes from the latest advertising frame.
    var manufacturerBytes: String { advertisingData["Manufacturer data"] ?? "—" }

    /// Advertising fields in a stable alphabetical order.
    var sortedAdvertisingFields: [(key: String, value: String)] {
        advertisingData.sorted { $0.key.localizedStandardCompare($1.key) == .orderedAscending }
    }

    /// Compact stable advertising text for terminal output.
    var advertisingSummary: String {
        sortedAdvertisingFields.map { "\($0.key): \($0.value)" }.joined(separator: "; ")
    }

    /// Full details shown beside the table.
    func details(at now: Date) -> String {
        let age = max(0, now.timeIntervalSince(lastSeen))
        let fields = sortedAdvertisingFields.map { "\($0.key): \($0.value)" }.joined(separator: "\n")
        return "Name: \(displayName)\nIdentifier: \(id.uuidString)\nMAC address: unavailable via CoreBluetooth\nRSSI: \(rssi) dBm\nAdvertisements received: \(advertisementCount)\nLast seen: \(String(format: "%.1f", age)) s ago\nLast received: \(ISO8601DateFormatter().string(from: lastSeen))\n\nAdvertising data\n\(fields.isEmpty ? "(none)" : fields)"
    }
}

/// Mutable scan state, separate from Bluetooth hardware for deterministic tests.
struct ScanState {
    /// Known devices, indexed by CoreBluetooth identifier.
    private(set) var devices: [UUID: DeviceRecord] = [:]
    /// Total advertising callbacks, including repeats from known devices.
    private(set) var totalAdvertisements = 0

    /// Incorporate one advertising callback and return the resulting record.
    @discardableResult mutating func receive(id: UUID, name: String?, rssi: Int, data: [String: String], at date: Date) -> DeviceRecord {
        totalAdvertisements += 1
        var record = devices[id] ?? DeviceRecord(id: id, name: "", rssi: rssi, advertisementCount: 0, lastSeen: date, advertisingData: [:])
        if let name, !name.isEmpty { record.name = name }
        record.rssi = rssi
        record.advertisementCount += 1
        record.lastSeen = date
        record.advertisingData = data
        devices[id] = record
        return record
    }

    /// Remove all devices and reset the callback count.
    mutating func clear() {
        devices.removeAll()
        totalAdvertisements = 0
    }

    /// Return devices in the requested order with a stable identifier tie break.
    func sorted(by column: SortColumn = .received, ascending: Bool = false) -> [DeviceRecord] {
        devices.values.sorted { a, b in
            let comparison: ComparisonResult
            switch column {
            case .name: comparison = a.displayName.localizedStandardCompare(b.displayName)
            case .identifier: comparison = a.id.uuidString.compare(b.id.uuidString)
            case .rssi: comparison = compare(a.rssi, b.rssi)
            case .lastSeen: comparison = compare(a.lastSeen, b.lastSeen)
            case .received: comparison = compare(a.advertisementCount, b.advertisementCount)
            case .connectable: comparison = a.connectableText.localizedStandardCompare(b.connectableText)
            case .manufacturer: comparison = a.manufacturerBytes.localizedStandardCompare(b.manufacturerBytes)
            }
            return comparison == .orderedSame ? a.id.uuidString < b.id.uuidString : (ascending ? comparison == .orderedAscending : comparison == .orderedDescending)
        }
    }
}

/// Columns supported by both the table and the headless command.
enum SortColumn: String, CaseIterable {
    case name, identifier, rssi, lastSeen = "last-seen", received, connectable, manufacturer
}

/// Compare two values using their natural order.
private func compare<T: Comparable>(_ a: T, _ b: T) -> ComparisonResult {
    a == b ? .orderedSame : (a < b ? .orderedAscending : .orderedDescending)
}

/// Calculates the earliest legal publication time for a 200 ms display interval.
struct PublishThrottle {
    /// Most recent actual publication time.
    private(set) var lastPublished: Date?
    /// Minimum time between publications.
    let interval: TimeInterval

    /// Create a throttle with the display's default 200 ms interval.
    init(interval: TimeInterval = 0.2) { self.interval = interval }

    /// Return when the pending change may next be displayed.
    func nextDate(after now: Date) -> Date { max(now, (lastPublished ?? .distantPast).addingTimeInterval(interval)) }

    /// Record a publication at the given time.
    mutating func published(at date: Date) { lastPublished = date }
}
