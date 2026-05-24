import Foundation

protocol BatteryDataProvider {
    func fetchBatteryInfo() -> [AirPodBatteryInfo]
}

struct MockBatteryDataProvider: BatteryDataProvider {
    func fetchBatteryInfo() -> [AirPodBatteryInfo] {
        let now = Date()

        return [
            AirPodBatteryInfo(
                side: .left,
                batteryPercentage: Int.random(in: 72...86),
                chargingState: .discharging,
                lastUpdated: now
            ),
            AirPodBatteryInfo(
                side: .right,
                batteryPercentage: Int.random(in: 72...86),
                chargingState: .discharging,
                lastUpdated: now
            ),
            AirPodBatteryInfo(
                side: .case,
                batteryPercentage: Int.random(in: 40...100),
                chargingState: Bool.random() ? .charging : .unknown,
                lastUpdated: now
            )
        ]
    }
}

struct SystemBatteryDataProvider: BatteryDataProvider {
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
