import Combine
import CoreBluetooth
import Foundation
import UIKit

@MainActor
protocol BatteryDataProvider: AnyObject {
    func fetchBatteryInfo() -> [AirPodBatteryInfo]
}

enum BatteryProviderFactory {
    // Development switch:
    // false keeps the product flow on deterministic mock data.
    // true uses the experimental CoreBluetooth provider below.
    static let useExperimentalSystemProvider = false

    static func make() -> BatteryDataProvider {
        if useExperimentalSystemProvider {
            return SystemBatteryDataProvider.shared
        }

        return MockBatteryDataProvider()
    }
}

final class MockBatteryDataProvider: BatteryDataProvider {
    private var step = 0
    private let leftSequence = [76, 75, 74, 75, 76, 77, 78, 79, 80, 80, 81, 82]
    private let rightSequence = [84, 83, 82, 82, 82, 82, 81, 80, 80, 80, 81, 82]
    private let caseSequence = [56, 55, 54, 53, 54, 56, 59, 62, 65, 68, 72, 76]

    func fetchBatteryInfo() -> [AirPodBatteryInfo] {
        let now = Date()
        let index = step % leftSequence.count
        step += 1

        let leftPercentage = leftSequence[index]
        let rightPercentage = rightSequence[index]

        return [
            AirPodBatteryInfo(
                side: .left,
                batteryPercentage: leftPercentage,
                chargingState: leftChargingState(for: index),
                lastUpdated: now
            ),
            AirPodBatteryInfo(
                side: .right,
                batteryPercentage: rightPercentage,
                chargingState: rightChargingState(for: index),
                lastUpdated: now
            ),
            AirPodBatteryInfo(
                side: .`case`,
                batteryPercentage: caseSequence[index],
                chargingState: index < 3 ? .discharging : .charging,
                lastUpdated: now
            )
        ]
    }

    private func leftChargingState(for index: Int) -> ChargingState {
        switch index {
        case 0...2:
            return .discharging
        case 3...9:
            return .charging
        default:
            return .discharging
        }
    }

    private func rightChargingState(for index: Int) -> ChargingState {
        switch index {
        case 0...4:
            return .discharging
        case 5...10:
            return .charging
        default:
            return .discharging
        }
    }
}

struct BluetoothPeripheralDiagnostic: Identifiable {
    let id: UUID
    var name: String
    var rssi: Int?
    var services: [BluetoothServiceDiagnostic]
    var isInspecting: Bool = false
    var didInspectServices: Bool = false
    var inspectionError: String?

    var looksLikeAirPods: Bool {
        name.localizedCaseInsensitiveContains("AirPods")
    }

    var isPersonalAppleDevice: Bool {
        let lowercasedName = name.lowercased()
        return lowercasedName.contains("iphone")
            || lowercasedName.contains("ipad")
            || lowercasedName.contains("mac")
            || lowercasedName.contains("watch")
            || lowercasedName.contains("phone")
            || lowercasedName.contains("laptop")
            || lowercasedName.contains("computer")
            || lowercasedName.contains("pc")
            || lowercasedName.contains("windows")
    }

    var isInspectable: Bool {
        looksLikeAirPods || !isPersonalAppleDevice
    }

    var hasBatteryService: Bool {
        services.contains { $0.uuid.uppercased() == "180F" }
    }

    var hasBatteryLevelCharacteristic: Bool {
        services.contains { service in
            service.characteristics.contains { $0.uuid.uppercased() == "2A19" }
        }
    }

    var discoveredBatteryLevel: Int? {
        services
            .flatMap(\.characteristics)
            .compactMap(\.batteryLevel)
            .first
    }

    var conclusion: BluetoothDiagnosticConclusion {
        if hasBatteryService {
            return .batteryServiceAvailable
        }

        if looksLikeAirPods, didInspectServices {
            return .airPodsWithoutPublicBattery
        }

        return .noBatteryData
    }
}

struct BluetoothServiceDiagnostic: Identifiable {
    let id = UUID()
    let uuid: String
    var characteristics: [BluetoothCharacteristicDiagnostic]
}

struct BluetoothCharacteristicDiagnostic: Identifiable {
    let id = UUID()
    let uuid: String
    let properties: String
    let batteryLevel: Int?
}

enum BluetoothDiagnosticConclusion {
    case batteryServiceAvailable
    case airPodsWithoutPublicBattery
    case noBatteryData

    var displayName: String {
        switch self {
        case .batteryServiceAvailable:
            return String(localized: "diagnostics.conclusion_battery_available")
        case .airPodsWithoutPublicBattery:
            return String(localized: "diagnostics.conclusion_airpods_no_public_battery")
        case .noBatteryData:
            return String(localized: "diagnostics.conclusion_no_battery")
        }
    }
}

final class SystemBatteryDataProvider: NSObject, ObservableObject, BatteryDataProvider {
    static let shared = SystemBatteryDataProvider()

    @Published private(set) var bluetoothAuthorization = CBManager.authorization
    @Published private(set) var bluetoothState: CBManagerState = .unknown
    @Published private(set) var discoveredPeripherals: [BluetoothPeripheralDiagnostic] = []
    @Published private(set) var iPhoneBatteryPercentage: Int?
    @Published private(set) var isScanning = false

    private let batteryServiceUUID = CBUUID(string: "180F")
    private let batteryLevelCharacteristicUUID = CBUUID(string: "2A19")
    private var centralManager: CBCentralManager?
    private var peripheralsByID: [UUID: CBPeripheral] = [:]
    private var diagnosticsByID: [UUID: BluetoothPeripheralDiagnostic] = [:]
    private var scanStopTask: Task<Void, Never>?

    override private init() {
        super.init()
    }

    func fetchBatteryInfo() -> [AirPodBatteryInfo] {
        updateIPhoneBatteryReference()

        // Public API experiment status:
        // - CoreBluetooth can scan BLE peripherals and read the standard
        //   Battery Service (0x180F) / Battery Level characteristic (0x2A19)
        //   when a peripheral exposes it to third-party apps.
        // - UIDevice exposes only the iPhone battery and is intentionally kept
        //   as a diagnostic reference, not as AirPods data.
        // - AirPods battery percentages shown by iOS are not exposed through a
        //   documented public API that distinguishes left, right, and case for
        //   third-party apps. If CoreBluetooth finds a battery characteristic,
        //   this provider reports it in diagnostics but does not invent a
        //   mapping to AirPod left/right/case.
        // - This provider never scans, connects, or reads services from
        //   fetchBatteryInfo(); Bluetooth diagnostics require explicit user
        //   action in BluetoothDiagnosticsView.
        let now = Date()

        return AirPodSide.allCases.map { side in
            AirPodBatteryInfo(
                side: side,
                batteryPercentage: nil,
                chargingState: .unknown,
                lastUpdated: now
            )
        }
    }

    func startScanning() {
        if centralManager == nil {
            isScanning = true
            centralManager = CBCentralManager(delegate: self, queue: .main)
            bluetoothAuthorization = CBManager.authorization
            scheduleScanStop()
            return
        }

        guard bluetoothState == .poweredOn, centralManager?.isScanning == false else {
            return
        }

        // Scan without service filters for diagnostics. Many peripherals do
        // not advertise Battery Service even when they expose it after connect.
        centralManager?.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
        )
        isScanning = true
        scheduleScanStop()
    }

    func stopScanning() {
        centralManager?.stopScan()
        scanStopTask?.cancel()
        scanStopTask = nil
        isScanning = false
    }

    func inspectServices(for peripheralID: UUID) {
        guard let peripheral = peripheralsByID[peripheralID],
              var diagnostic = diagnosticsByID[peripheralID],
              diagnostic.isInspectable else {
            return
        }

        stopScanning()
        diagnostic.isInspecting = true
        diagnostic.inspectionError = nil
        diagnosticsByID[peripheralID] = diagnostic
        publishDiagnostics()

        peripheral.delegate = self

        if peripheral.state == .connected {
            peripheral.discoverServices(nil)
        } else {
            centralManager?.connect(peripheral)
        }
    }

    func cancelConnections() {
        stopScanning()

        peripheralsByID.values.forEach { peripheral in
            if peripheral.state == .connecting || peripheral.state == .connected {
                centralManager?.cancelPeripheralConnection(peripheral)
            }
        }
    }

    private func scheduleScanStop() {
        scanStopTask?.cancel()
        scanStopTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(9))

            await MainActor.run {
                self?.stopScanning()
            }
        }
    }

    private func updateIPhoneBatteryReference() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let level = UIDevice.current.batteryLevel
        iPhoneBatteryPercentage = level >= 0 ? Int((level * 100).rounded()) : nil
    }

    private func upsertPeripheral(_ peripheral: CBPeripheral, rssi: NSNumber?) {
        let id = peripheral.identifier
        peripheralsByID[id] = peripheral

        var diagnostic = diagnosticsByID[id] ?? BluetoothPeripheralDiagnostic(
            id: id,
            name: peripheral.name ?? String(localized: "diagnostics.unknown_peripheral"),
            rssi: nil,
            services: []
        )
        diagnostic.name = peripheral.name ?? diagnostic.name
        diagnostic.rssi = rssi?.intValue ?? diagnostic.rssi
        diagnosticsByID[id] = diagnostic
        publishDiagnostics()
    }

    private func publishDiagnostics() {
        discoveredPeripherals = diagnosticsByID.values.sorted { lhs, rhs in
            if lhs.looksLikeAirPods != rhs.looksLikeAirPods {
                return lhs.looksLikeAirPods
            }

            if lhs.isInspectable != rhs.isInspectable {
                return lhs.isInspectable
            }

            return lhs.name < rhs.name
        }
    }

    private func updateServices(for peripheral: CBPeripheral) {
        guard var diagnostic = diagnosticsByID[peripheral.identifier] else {
            return
        }

        diagnostic.services = peripheral.services?.map { service in
            BluetoothServiceDiagnostic(
                uuid: service.uuid.uuidString,
                characteristics: service.characteristics?.map { characteristic in
                    BluetoothCharacteristicDiagnostic(
                        uuid: characteristic.uuid.uuidString,
                        properties: characteristic.properties.description,
                        batteryLevel: batteryLevel(from: characteristic)
                    )
                } ?? []
            )
        } ?? []
        diagnostic.didInspectServices = true
        diagnostic.isInspecting = false

        diagnosticsByID[peripheral.identifier] = diagnostic
        publishDiagnostics()
    }

    private func batteryLevel(from characteristic: CBCharacteristic) -> Int? {
        guard characteristic.uuid == batteryLevelCharacteristicUUID,
              let byte = characteristic.value?.first else {
            return nil
        }

        return min(Int(byte), 100)
    }
}

extension SystemBatteryDataProvider: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        bluetoothAuthorization = CBManager.authorization
        bluetoothState = central.state

        if central.state == .poweredOn, isScanning {
            startScanning()
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        upsertPeripheral(peripheral, rssi: RSSI)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices(nil)
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        if var diagnostic = diagnosticsByID[peripheral.identifier] {
            diagnostic.isInspecting = false
            diagnostic.inspectionError = error?.localizedDescription ?? String(localized: "diagnostics.inspect_failed")
            diagnosticsByID[peripheral.identifier] = diagnostic
            publishDiagnostics()
        }
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        if var diagnostic = diagnosticsByID[peripheral.identifier] {
            diagnostic.isInspecting = false
            diagnosticsByID[peripheral.identifier] = diagnostic
            publishDiagnostics()
        }
    }
}

extension SystemBatteryDataProvider: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        updateServices(for: peripheral)

        peripheral.services?.forEach { service in
            peripheral.discoverCharacteristics(nil, for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        updateServices(for: peripheral)

        service.characteristics?.forEach { characteristic in
            if characteristic.uuid == batteryLevelCharacteristicUUID,
               characteristic.properties.contains(.read) {
                peripheral.readValue(for: characteristic)
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        updateServices(for: peripheral)
    }
}

private extension CBCharacteristicProperties {
    var description: String {
        var values: [String] = []

        if contains(.read) { values.append("read") }
        if contains(.write) { values.append("write") }
        if contains(.notify) { values.append("notify") }
        if contains(.indicate) { values.append("indicate") }

        return values.isEmpty ? "unknown" : values.joined(separator: ", ")
    }
}
