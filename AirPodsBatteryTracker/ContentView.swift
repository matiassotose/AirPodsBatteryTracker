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
                VStack(alignment: .leading, spacing: 20) {
                    header
                    overallStatusCard
                    batteryCards
                    refreshButton
                    simulatedDataNote
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("AirPods Battery Tracker")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("AirPods Battery Tracker")
                .font(.largeTitle.bold())
                .foregroundStyle(.primary)

            Text("Monitorea el estado de cada componente mientras se exploran fuentes reales de datos.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var overallStatusCard: some View {
        HStack(spacing: 14) {
            Image(systemName: viewModel.overallStatus.systemImageName)
                .font(.title2)
                .foregroundStyle(viewModel.overallStatus.tintColor)
                .frame(width: 36, height: 36)
                .background(viewModel.overallStatus.tintColor.opacity(0.14), in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(viewModel.overallStatus.displayName)
                    .font(.headline)

                Text(viewModel.differenceDescription)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }

    private var batteryCards: some View {
        VStack(spacing: 12) {
            ForEach(viewModel.batteryInfo) { info in
                BatteryInfoCard(info: info)
            }
        }
    }

    private var refreshButton: some View {
        Button {
            viewModel.refreshBatteryData()
        } label: {
            Label("Actualizar datos", systemImage: "arrow.clockwise")
                .font(.headline)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
    }

    private var simulatedDataNote: some View {
        Label("Los datos actuales son simulados. iOS no ofrece una API pública documentada para leer directamente el porcentaje individual de AirPods y estuche desde apps de terceros.", systemImage: "info.circle")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct BatteryInfoCard: View {
    let info: AirPodBatteryInfo

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: info.side.systemImageName)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 38, height: 38)
                .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 6) {
                Text(info.side.displayName)
                    .font(.headline)

                HStack(spacing: 8) {
                    Image(systemName: info.batterySystemImageName)
                    Text(info.batteryDisplayText)
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 12)

            VStack(alignment: .trailing, spacing: 6) {
                Text(info.chargingState.displayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(info.chargingState.tintColor)

                Text(info.lastUpdated, style: .time)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView(viewModel: AirPodsBatteryViewModel(provider: MockBatteryDataProvider()))
    }
}
