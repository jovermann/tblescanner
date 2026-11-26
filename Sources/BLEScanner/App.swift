// Copyright (c) 2026 Johannes Overmann. Licensed under the Boost Software License 1.0.
import Foundation
import SwiftUI

/// Shares incoming scanner data with a display updated at most every 200 ms.
final class ScannerViewModel: ObservableObject {
    /// Published table rows.
    @Published private(set) var rows: [DeviceRecord] = []
    /// Published total number of advertising callbacks.
    @Published private(set) var totalAdvertisements = 0
    /// Published Bluetooth status.
    @Published private(set) var status = "Waiting for Bluetooth"
    /// Source of truth for every received frame.
    private(set) var state = ScanState()
    /// Enforces the maximum refresh rate.
    private var throttle = PublishThrottle()
    /// Pending refresh work, if a refresh is already scheduled.
    private var refresh: DispatchWorkItem?
    /// Bluetooth hardware adapter.
    private var scanner: BluetoothScanner?

    /// Connect to Bluetooth and subscribe to its advertising frames.
    func start() {
        if scanner == nil {
            let scanner = BluetoothScanner()
            scanner.onAdvertisement = { [weak self] id, name, rssi, data, date in
                self?.receive(id: id, name: name, rssi: rssi, data: data, at: date)
            }
            scanner.onStatus = { [weak self] value in self?.status = value }
            self.scanner = scanner
        }
        scanner?.start()
    }

    /// Toggle between continuous scanning and a paused state.
    func toggleScanning() {
        if scanner?.wantsScanning == true { scanner?.stop() } else { start() }
    }

    /// Remove all collected devices and counts.
    func clear() {
        state.clear()
        scheduleRefresh()
    }

    /// Include one frame and schedule a coalesced display refresh.
    func receive(id: UUID, name: String?, rssi: Int, data: [String: String], at date: Date) {
        state.receive(id: id, name: name, rssi: rssi, data: data, at: date)
        scheduleRefresh()
    }

    /// Publish immediately when permitted, or once at the next permitted time.
    private func scheduleRefresh() {
        guard refresh == nil else { return }
        let now = Date()
        let due = throttle.nextDate(after: now)
        let work = DispatchWorkItem { [weak self] in self?.publish() }
        refresh = work
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0, due.timeIntervalSince(now)), execute: work)
    }

    /// Send the latest accumulated state to SwiftUI.
    private func publish() {
        refresh = nil
        throttle.published(at: Date())
        rows = state.sorted()
        totalAdvertisements = state.totalAdvertisements
    }
}

/// Main scanner window with sortable devices and complete advertising details.
struct ScannerView: View {
    /// Shared scanner state.
    @StateObject private var model = ScannerViewModel()
    /// Identifier of the selected device.
    @State private var selection: UUID?
    /// User controlled table sorting; busiest devices appear first by default.
    @State private var sortOrder = [KeyPathComparator(\DeviceRecord.advertisementCount, order: .reverse)]
    /// Current time for the age column and details panel.
    @State private var now = Date()

    /// Selected record, if still present.
    private var selectedRecord: DeviceRecord? { model.rows.first { $0.id == selection } }
    /// Rows ordered by the active table column and direction.
    private var sortedRows: [DeviceRecord] { model.rows.sorted(using: sortOrder) }

    /// Scanner table, actions, status and details.
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(model.status)
                Spacer()
                Text("\(model.rows.count) devices · \(model.totalAdvertisements) advertisements")
                Button(model.status == "Paused" ? "Resume" : "Pause") { model.toggleScanning() }
                Button("Clear") { model.clear(); selection = nil }
            }
            .padding(10)
            HSplitView {
                Table(sortedRows, selection: $selection, sortOrder: $sortOrder) {
                    TableColumn("Name", value: \.displayName)
                    TableColumn("Identifier (MAC unavailable)", value: \.id.uuidString)
                    TableColumn("RSSI", value: \.rssi) { Text("\($0.rssi) dBm") }
                    TableColumn("Last seen", value: \.lastSeen) { record in
                        Text(String(format: "%.1f s", max(0, now.timeIntervalSince(record.lastSeen))))
                    }
                    TableColumn("Received", value: \.advertisementCount) { Text("\($0.advertisementCount)") }
                    TableColumn("Connectable", value: \.connectableText)
                    TableColumn("Manufacturer bytes", value: \.manufacturerBytes)
                }
                .frame(minWidth: 1050)
                ScrollView {
                    Text(selectedRecord?.details(at: now) ?? "Select a device to see its details and advertising data.")
                        .font(.system(.body, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .textSelection(.enabled)
                }
                .frame(minWidth: 320)
            }
        }
        .frame(minWidth: 1400, minHeight: 500)
        .onAppear {
            model.start()
            NSApp.activate(ignoringOtherApps: true)
        }
        .onReceive(Timer.publish(every: 0.2, on: .main, in: .common).autoconnect()) { now = $0 }
    }
}

/// Selects the SwiftUI app or the bounded command line mode.
enum BLEScannerEntry {
    /// Parsed launch options.
    private static let options: Options = {
        do { return try Options.parse(Array(CommandLine.arguments.dropFirst())) }
        catch {
            fputs("\(error)\n\n\(Options.usage)\n", stderr)
            exit(2)
        }
    }()

    /// Enter the headless run loop before SwiftUI launches when requested.
    static func main() {
        let options = self.options
        if options.help { print(Options.usage); return }
        if options.version { print("BLEScanner 0.0.1"); return }
        if options.headless { HeadlessRunner.run(options: options); return }
        BLEScannerGUI.main()
    }
}

/// SwiftUI lifecycle used only for graphical launches.
struct BLEScannerGUI: App {
    /// Main graphical window.
    var body: some Scene {
        WindowGroup("BLE Scanner") { ScannerView() }
    }
}
