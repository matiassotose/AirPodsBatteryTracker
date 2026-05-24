import CoreBluetooth
import SwiftUI

struct BluetoothDiagnosticsView: View {
    @ObservedObject private var provider = SystemBatteryDataProvider.shared
    @State private var pendingInspection: BluetoothPeripheralDiagnostic?
    @State private var isShowingInspectionConfirmation = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                statusCard
                actionsCard
                researchSummaryCard
                peripheralsSection
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(String(localized: "diagnostics.title"))
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            String(localized: "diagnostics.inspect_confirmation_title"),
            isPresented: $isShowingInspectionConfirmation,
            titleVisibility: .visible
        ) {
            Button(String(localized: "diagnostics.inspect_services")) {
                if let pendingInspection {
                    provider.inspectServices(for: pendingInspection.id)
                }
            }

            Button(String(localized: "button.cancel"), role: .cancel) {}
        } message: {
            Text(
                String(
                    format: String(localized: "diagnostics.inspect_confirmation_message"),
                    pendingInspection?.name ?? String(localized: "diagnostics.unknown_peripheral"),
                    pendingInspection?.id.uuidString ?? ""
                )
            )
        }
        .onDisappear {
            provider.cancelConnections()
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("diagnostics.status_section")
                .font(.subheadline.weight(.semibold))

            DiagnosticRow(
                title: String(localized: "diagnostics.authorization"),
                value: provider.bluetoothAuthorization.displayName
            )
            DiagnosticRow(
                title: String(localized: "diagnostics.bluetooth_state"),
                value: provider.bluetoothState.displayName
            )
            DiagnosticRow(
                title: String(localized: "diagnostics.scan_status"),
                value: provider.isScanning
                    ? String(localized: "diagnostics.scanning")
                    : String(localized: "diagnostics.not_scanning")
            )
            DiagnosticRow(
                title: String(localized: "diagnostics.iphone_battery_reference"),
                value: provider.iPhoneBatteryPercentage.map { "\($0)%" } ?? String(localized: "battery.no_data")
            )
        }
        .diagnosticCard()
    }

    private var actionsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("diagnostics.scan_explanation")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Button {
                    provider.startScanning()
                } label: {
                    Label(String(localized: "diagnostics.start_scan"), systemImage: "antenna.radiowaves.left.and.right")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(provider.isScanning)

                Button {
                    provider.stopScanning()
                } label: {
                    Label(String(localized: "diagnostics.stop_scan"), systemImage: "stop.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(!provider.isScanning)
            }
        }
        .diagnosticCard()
    }

    private var researchSummaryCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("diagnostics.research_summary_title")
                .font(.subheadline.weight(.semibold))

            Text("diagnostics.research_summary")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .diagnosticCard()
    }

    private var peripheralsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("diagnostics.peripherals_section")
                .font(.headline)
                .padding(.horizontal, 2)

            if provider.discoveredPeripherals.isEmpty {
                Text("diagnostics.no_peripherals")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
            } else {
                ForEach(provider.discoveredPeripherals) { peripheral in
                    PeripheralDiagnosticCard(peripheral: peripheral) {
                        pendingInspection = peripheral
                        isShowingInspectionConfirmation = true
                    }
                }
            }
        }
    }
}

private struct PeripheralDiagnosticCard: View {
    let peripheral: BluetoothPeripheralDiagnostic
    let inspectAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(peripheral.name)
                            .font(.subheadline.weight(.semibold))

                        if peripheral.looksLikeAirPods {
                            Text("diagnostics.airpods_badge")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.blue.opacity(0.16), in: Capsule())
                        }
                    }

                    Text(peripheral.id.uuidString)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer(minLength: 8)

                if let rssi = peripheral.rssi {
                    Text("\(rssi) dBm")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                DiagnosticCheckRow(
                    title: String(localized: "diagnostics.battery_service_180f"),
                    availability: peripheral.didInspectServices ? peripheral.hasBatteryService : nil
                )
                DiagnosticCheckRow(
                    title: String(localized: "diagnostics.battery_level_2a19"),
                    availability: peripheral.didInspectServices ? peripheral.hasBatteryLevelCharacteristic : nil
                )

                Label(peripheral.conclusion.displayName, systemImage: conclusionIcon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(conclusionColor)
            }

            if !peripheral.isInspectable {
                Label(String(localized: "diagnostics.not_inspectable_personal_device"), systemImage: "lock.shield")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Button {
                    inspectAction()
                } label: {
                    Label(inspectButtonTitle, systemImage: "magnifyingglass")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(peripheral.isInspecting)
            }

            if let inspectionError = peripheral.inspectionError {
                Text(inspectionError)
                    .font(.caption2)
                    .foregroundStyle(.red)
            }

            if peripheral.didInspectServices {
                servicesView
            }
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            if peripheral.looksLikeAirPods {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.blue.opacity(0.35), lineWidth: 1)
            }
        }
    }

    private var inspectButtonTitle: String {
        peripheral.isInspecting
            ? String(localized: "diagnostics.inspecting")
            : String(localized: "diagnostics.inspect_services")
    }

    private var conclusionIcon: String {
        switch peripheral.conclusion {
        case .batteryServiceAvailable:
            return "battery.100percent"
        case .airPodsWithoutPublicBattery:
            return "exclamationmark.triangle"
        case .noBatteryData:
            return "questionmark.circle"
        }
    }

    private var conclusionColor: Color {
        switch peripheral.conclusion {
        case .batteryServiceAvailable:
            return .green
        case .airPodsWithoutPublicBattery:
            return .orange
        case .noBatteryData:
            return .secondary
        }
    }

    @ViewBuilder
    private var servicesView: some View {
        if peripheral.services.isEmpty {
            Text("diagnostics.no_services")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(peripheral.services) { service in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(
                            String(
                                format: String(localized: "diagnostics.service_format"),
                                service.uuid
                            )
                        )
                        .font(.caption.weight(.semibold))

                        if service.characteristics.isEmpty {
                            Text("diagnostics.no_characteristics")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(service.characteristics) { characteristic in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(
                                        String(
                                            format: String(localized: "diagnostics.characteristic_format"),
                                            characteristic.uuid,
                                            characteristic.properties
                                        )
                                    )
                                    .font(.caption2)

                                    if let batteryLevel = characteristic.batteryLevel {
                                        Label("\(batteryLevel)%", systemImage: "battery.100percent")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(.green)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct DiagnosticCheckRow: View {
    let title: String
    let availability: Bool?

    var body: some View {
        Label {
            HStack {
                Text(title)

                Spacer(minLength: 8)

                Text(statusText)
                    .foregroundStyle(statusColor)
            }
        } icon: {
            Image(systemName: statusIcon)
                .foregroundStyle(statusColor)
        }
        .font(.caption)
    }

    private var statusText: String {
        switch availability {
        case .some(true):
            return String(localized: "diagnostics.found")
        case .some(false):
            return String(localized: "diagnostics.not_found")
        case nil:
            return String(localized: "diagnostics.pending_inspection")
        }
    }

    private var statusIcon: String {
        switch availability {
        case .some(true):
            return "checkmark.circle.fill"
        case .some(false):
            return "xmark.circle"
        case nil:
            return "clock"
        }
    }

    private var statusColor: Color {
        switch availability {
        case .some(true):
            return .green
        case .some(false):
            return .secondary
        case nil:
            return .secondary
        }
    }
}

private struct DiagnosticRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
            Spacer(minLength: 12)
            Text(value)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
        .font(.caption)
    }
}

private extension View {
    func diagnosticCard() -> some View {
        padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }
}

private extension CBManagerAuthorization {
    var displayName: String {
        switch self {
        case .allowedAlways:
            return String(localized: "diagnostics.authorization_allowed")
        case .denied:
            return String(localized: "diagnostics.authorization_denied")
        case .restricted:
            return String(localized: "diagnostics.authorization_restricted")
        case .notDetermined:
            return String(localized: "diagnostics.authorization_not_determined")
        @unknown default:
            return String(localized: "charging_state.unknown")
        }
    }
}

private extension CBManagerState {
    var displayName: String {
        switch self {
        case .poweredOn:
            return String(localized: "diagnostics.bluetooth_powered_on")
        case .poweredOff:
            return String(localized: "diagnostics.bluetooth_powered_off")
        case .resetting:
            return String(localized: "diagnostics.bluetooth_resetting")
        case .unauthorized:
            return String(localized: "diagnostics.bluetooth_unauthorized")
        case .unsupported:
            return String(localized: "diagnostics.bluetooth_unsupported")
        case .unknown:
            return String(localized: "charging_state.unknown")
        @unknown default:
            return String(localized: "charging_state.unknown")
        }
    }
}
