import Foundation

protocol BatteryDataProvider: AnyObject {
    func fetchBatteryInfo() -> [AirPodBatteryInfo]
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

final class SystemBatteryDataProvider: BatteryDataProvider {
    func fetchBatteryInfo() -> [AirPodBatteryInfo] {
        // Future experiment point:
        // iOS public APIs do not document direct access to individual AirPod
        // left, right, and case battery percentages for third-party apps.
        // Any real implementation should stay within public APIs such as
        // CoreBluetooth/IOBluetooth equivalents available on the platform,
        // and avoid private frameworks or undocumented selectors.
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
}
