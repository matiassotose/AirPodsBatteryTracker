import Foundation
import SwiftUI

struct AirPodBatteryInfo: Identifiable, Equatable {
    let side: AirPodSide
    let batteryPercentage: Int?
    let chargingState: ChargingState
    let lastUpdated: Date

    var id: AirPodSide { side }

    var batteryDisplayText: String {
        guard let batteryPercentage else {
            return String(localized: "battery.no_data")
        }

        return "\(batteryPercentage)%"
    }

    var batterySystemImageName: String {
        guard let batteryPercentage else {
            return "battery.0percent"
        }

        switch batteryPercentage {
        case 0...24:
            return "battery.25percent"
        case 25...74:
            return "battery.50percent"
        default:
            return "battery.100percent"
        }
    }
}

enum AirPodSide: String, CaseIterable {
    case left
    case right
    case `case`

    var displayName: String {
        switch self {
        case .left:
            return String(localized: "airpod.left")
        case .right:
            return String(localized: "airpod.right")
        case .`case`:
            return String(localized: "airpod.case")
        }
    }

    var systemImageName: String {
        switch self {
        case .left:
            return "airpod.left"
        case .right:
            return "airpod.right"
        case .`case`:
            return "airpods.chargingcase"
        }
    }
}

enum ChargingState: String {
    case charging
    case discharging
    case unknown

    var displayName: String {
        switch self {
        case .charging:
            return String(localized: "charging_state.charging")
        case .discharging:
            return String(localized: "charging_state.discharging")
        case .unknown:
            return String(localized: "charging_state.unknown")
        }
    }

    var tintColor: Color {
        switch self {
        case .charging:
            return .green
        case .discharging:
            return .orange
        case .unknown:
            return .secondary
        }
    }
}
