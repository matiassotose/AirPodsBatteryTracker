import Combine
import Foundation
import SwiftUI

@MainActor
final class AirPodsBatteryViewModel: ObservableObject {
    @Published private(set) var batteryInfo: [AirPodBatteryInfo] = []

    private let provider: BatteryDataProvider

    init() {
        self.provider = MockBatteryDataProvider()
        refreshBatteryData()
    }

    init(provider: BatteryDataProvider) {
        self.provider = provider
        refreshBatteryData()
    }

    var overallStatus: BatteryComparisonStatus {
        guard leftBatteryPercentage != nil, rightBatteryPercentage != nil else {
            return .waitingForData
        }

        return hasEqualAirPodsBattery ? .equalBatteries : .differenceDetected
    }

    var hasEqualAirPodsBattery: Bool {
        guard let leftBatteryPercentage, let rightBatteryPercentage else {
            return false
        }

        return leftBatteryPercentage == rightBatteryPercentage
    }

    var batteryDifference: Int? {
        guard let leftBatteryPercentage, let rightBatteryPercentage else {
            return nil
        }

        return abs(leftBatteryPercentage - rightBatteryPercentage)
    }

    var differenceDescription: String {
        guard let batteryDifference else {
            return "Esperando lectura del AirPod izquierdo y derecho."
        }

        if batteryDifference == 0 {
            return "Ambos AirPods tienen el mismo porcentaje."
        }

        return "Diferencia actual: \(batteryDifference) puntos porcentuales."
    }

    func refreshBatteryData() {
        // Replace this provider implementation with SystemBatteryDataProvider
        // or another experiment when a public, compilable data source is found.
        batteryInfo = provider.fetchBatteryInfo().sorted { $0.side.sortOrder < $1.side.sortOrder }
    }

    private var leftBatteryPercentage: Int? {
        batteryInfo.first { $0.side == .left }?.batteryPercentage
    }

    private var rightBatteryPercentage: Int? {
        batteryInfo.first { $0.side == .right }?.batteryPercentage
    }
}

enum BatteryComparisonStatus {
    case equalBatteries
    case differenceDetected
    case waitingForData

    var displayName: String {
        switch self {
        case .equalBatteries:
            return "Baterías iguales"
        case .differenceDetected:
            return "Diferencia detectada"
        case .waitingForData:
            return "Esperando datos"
        }
    }

    var systemImageName: String {
        switch self {
        case .equalBatteries:
            return "checkmark.circle.fill"
        case .differenceDetected:
            return "exclamationmark.triangle.fill"
        case .waitingForData:
            return "clock.fill"
        }
    }

    var tintColor: Color {
        switch self {
        case .equalBatteries:
            return .green
        case .differenceDetected:
            return .orange
        case .waitingForData:
            return .secondary
        }
    }
}

private extension AirPodSide {
    var sortOrder: Int {
        switch self {
        case .left:
            return 0
        case .right:
            return 1
        case .`case`:
            return 2
        }
    }
}
