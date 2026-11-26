// Copyright (c) 2026 Johannes Overmann. Licensed under the Boost Software License 1.0.
import CoreBluetooth
import Foundation

/// Turn CoreBluetooth advertising values into readable, lossless text fields.
enum AdvertisingFormatter {
    /// Format one advertising dictionary with well known field names.
    static func fields(_ advertisement: [String: Any]) -> [String: String] {
        var result: [String: String] = [:]
        for (key, value) in advertisement {
            let label: String
            switch key {
            case CBAdvertisementDataLocalNameKey: label = "Local name"
            case CBAdvertisementDataManufacturerDataKey: label = "Manufacturer data"
            case CBAdvertisementDataServiceDataKey: label = "Service data"
            case CBAdvertisementDataServiceUUIDsKey: label = "Service UUIDs"
            case CBAdvertisementDataOverflowServiceUUIDsKey: label = "Overflow service UUIDs"
            case CBAdvertisementDataSolicitedServiceUUIDsKey: label = "Solicited service UUIDs"
            case CBAdvertisementDataTxPowerLevelKey: label = "TX power"
            case CBAdvertisementDataIsConnectable: label = "Connectable"
            default: label = key
            }
            if key == CBAdvertisementDataIsConnectable, let number = value as? NSNumber {
                result[label] = number.boolValue ? "Yes" : "No"
            } else {
                result[label] = describe(value)
            }
        }
        return result
    }

    /// Format a nested advertising value, preserving all bytes as hexadecimal.
    static func describe(_ value: Any) -> String {
        if let data = value as? Data { return data.map { String(format: "%02X", $0) }.joined(separator: " ") }
        if let ids = value as? [CBUUID] { return ids.map(\.uuidString).joined(separator: ", ") }
        if let map = value as? [CBUUID: Data] {
            return map.sorted { $0.key.uuidString < $1.key.uuidString }
                .map { "\($0.key.uuidString): \(describe($0.value))" }.joined(separator: "; ")
        }
        return String(describing: value)
    }
}

/// CoreBluetooth adapter that continuously reports every duplicate advertisement.
final class BluetoothScanner: NSObject, CBCentralManagerDelegate {
    /// Callback for each received advertising frame.
    var onAdvertisement: ((UUID, String?, Int, [String: String], Date) -> Void)?
    /// Callback for changes in Bluetooth availability.
    var onStatus: ((String) -> Void)?
    /// Whether scanning was requested by the user.
    private(set) var wantsScanning = true
    /// Central manager running delegate callbacks on the main queue.
    private var manager: CBCentralManager!

    /// Initialize CoreBluetooth on the main queue.
    override init() {
        super.init()
        manager = CBCentralManager(delegate: self, queue: .main)
    }

    /// Begin or resume scanning whenever Bluetooth is available.
    func start() {
        wantsScanning = true
        if manager.state == .poweredOn {
            manager.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
            onStatus?("Scanning")
        }
    }

    /// Stop Bluetooth scanning until start is called again.
    func stop() {
        wantsScanning = false
        manager.stopScan()
        onStatus?("Paused")
    }

    /// Resume scanning when Bluetooth powers on and report other states.
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn: if wantsScanning { start() }
        case .poweredOff: onStatus?("Bluetooth is off")
        case .unauthorized: onStatus?("Bluetooth permission denied")
        case .unsupported: onStatus?("Bluetooth is unsupported")
        case .resetting: onStatus?("Bluetooth is resetting")
        case .unknown: onStatus?("Waiting for Bluetooth")
        @unknown default: onStatus?("Unknown Bluetooth state")
        }
    }

    /// Forward each duplicate advertisement to the application state.
    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let fields = AdvertisingFormatter.fields(advertisementData)
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name
        onAdvertisement?(peripheral.identifier, name, RSSI.intValue, fields, Date())
    }
}
