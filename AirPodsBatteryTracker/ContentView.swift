//
//  ContentView.swift
//  AirPodsBatteryTracker
//
//  Created by Matias Soto Sepulveda on 23-05-26.
//

import SwiftUI

@MainActor
struct ContentView: View {
    @StateObject private var viewModel: AirPodsBatteryViewModel

    init() {
        _viewModel = StateObject(wrappedValue: AirPodsBatteryViewModel())
    }

    init(viewModel: AirPodsBatteryViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    header
                    overallStatusCard
                    trackingSection
                    batteryCards
                    refreshButton
                    bluetoothDiagnosticsLink
                    simulatedDataNote
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 14)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(String(localized: "app.title"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var header: some View {
        Text("app.subtitle")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var overallStatusCard: some View {
        HStack(spacing: 10) {
            Image(systemName: viewModel.overallStatus.systemImageName)
                .font(.headline)
                .foregroundStyle(viewModel.overallStatus.tintColor)
                .frame(width: 30, height: 30)
                .background(viewModel.overallStatus.tintColor.opacity(0.14), in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(viewModel.overallStatus.displayName)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)

                Text(viewModel.differenceDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer()
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }

    @ViewBuilder
    private var trackingSection: some View {
        if viewModel.hasReachedEquality {
            TrackingCompletionCard(viewModel: viewModel)
        } else if viewModel.isTracking {
            TrackingActiveCard(viewModel: viewModel)
        } else if viewModel.canStartTracking || viewModel.shouldShowNotificationPermissionButton {
            TrackingStartCard(viewModel: viewModel)
        }
    }

    private var batteryCards: some View {
        VStack(spacing: 8) {
            ForEach(viewModel.batteryInfo) { info in
                BatteryInfoCard(info: info)
            }
        }
    }

    private var refreshButton: some View {
        Button {
            viewModel.refreshBatteryData()
        } label: {
            Label(String(localized: "button.refresh_data"), systemImage: "arrow.clockwise")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.regular)
    }

    private var simulatedDataNote: some View {
        Label(String(localized: "mock_data.note"), systemImage: "info.circle")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 2)
    }

    private var bluetoothDiagnosticsLink: some View {
        NavigationLink {
            BluetoothDiagnosticsView()
        } label: {
            Label(String(localized: "diagnostics.title"), systemImage: "antenna.radiowaves.left.and.right")
                .font(.caption.weight(.semibold))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }
}

private struct TrackingStartCard: View {
    @ObservedObject var viewModel: AirPodsBatteryViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(String(localized: "tracking.ready.title"), systemImage: "dot.radiowaves.left.and.right")
                .font(.subheadline.weight(.semibold))

            Text("tracking.ready.message")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 8) {
                if viewModel.shouldShowNotificationPermissionButton {
                    Button {
                        viewModel.requestNotificationPermission()
                    } label: {
                        Label(viewModel.notificationPermissionButtonTitle, systemImage: "bell.badge")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(viewModel.notificationsEnabled)
                }

                Text(viewModel.notificationPermissionStatusText)
                    .font(.caption2)
                    .foregroundStyle(viewModel.notificationsEnabled ? .green : .secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if viewModel.notificationsEnabled {
                    Button {
                        viewModel.sendTestNotification()
                    } label: {
                        Label(String(localized: "button.send_test_notification"), systemImage: "paperplane")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                if let notificationDeliveryMessage = viewModel.notificationDeliveryMessage {
                    Text(notificationDeliveryMessage)
                        .font(.caption2)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                if viewModel.canStartTracking {
                    Button {
                        viewModel.startTracking()
                    } label: {
                        Label(String(localized: "button.start_tracking"), systemImage: "play.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                }
            }
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct TrackingActiveCard: View {
    @ObservedObject var viewModel: AirPodsBatteryViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(String(localized: "tracking.active.title"), systemImage: "record.circle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.green)

            VStack(spacing: 6) {
                TrackingMetricRow(
                    title: String(localized: "tracking.initial_difference"),
                    value: formattedDifference(viewModel.initialDifference)
                )
                TrackingMetricRow(
                    title: String(localized: "tracking.current_difference"),
                    value: formattedDifference(viewModel.lastKnownDifference)
                )

                if let trackingStartedAt = viewModel.trackingStartedAt {
                    TrackingMetricRow(
                        title: String(localized: "tracking.started_at"),
                        value: trackingStartedAt.formatted(date: .omitted, time: .shortened)
                    )
                }
            }

            Button(role: .destructive) {
                viewModel.stopTracking()
            } label: {
                Label(String(localized: "button.stop_tracking"), systemImage: "stop.fill")
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }

    private func formattedDifference(_ difference: Int?) -> String {
        guard let difference else {
            return String(localized: "tracking.difference_unavailable")
        }

        return String(
            format: String(localized: "tracking.difference_points.format"),
            difference
        )
    }
}

private struct TrackingCompletionCard: View {
    @ObservedObject var viewModel: AirPodsBatteryViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(String(localized: "tracking.equalized.title"), systemImage: "checkmark.seal.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.green)

            Text("tracking.equalized.message")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)

            Button {
                viewModel.resetTracking()
            } label: {
                Label(String(localized: "button.reset"), systemImage: "arrow.counterclockwise")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.regular)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct TrackingMetricRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer(minLength: 12)

            Text(value)
                .font(.caption.weight(.semibold))
                .multilineTextAlignment(.trailing)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
    }
}

private struct BatteryInfoCard: View {
    let info: AirPodBatteryInfo

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: info.side.systemImageName)
                .font(.headline)
                .foregroundStyle(.tint)
                .frame(width: 32, height: 32)
                .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 3) {
                Text(info.side.displayName)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                HStack(spacing: 8) {
                    Image(systemName: info.batterySystemImageName)
                    Text(info.batteryDisplayText)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 3) {
                Text(info.chargingState.displayName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(info.chargingState.tintColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Text(info.lastUpdated, style: .time)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView(viewModel: AirPodsBatteryViewModel(provider: MockBatteryDataProvider()))
    }
}
