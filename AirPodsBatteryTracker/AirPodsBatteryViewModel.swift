import Combine
import Foundation
import SwiftUI
import UserNotifications

@MainActor
final class AirPodsBatteryViewModel: ObservableObject {
    @Published private(set) var batteryInfo: [AirPodBatteryInfo] = []
    @Published private(set) var isTracking = false
    @Published private(set) var trackingStartedAt: Date?
    @Published private(set) var initialDifference: Int?
    @Published private(set) var lastKnownDifference: Int?
    @Published private(set) var hasReachedEquality = false
    @Published private(set) var notificationAuthorizationStatus: UNAuthorizationStatus = .notDetermined
    @Published private(set) var notificationsEnabled = false
    @Published private(set) var notificationPermissionWasRequested = false
    @Published private(set) var notificationDeliveryMessage: String?

    private let provider: BatteryDataProvider
    private let notificationService: BatteryNotificationService
    private var hasSentEqualityNotification = false

    init() {
        self.provider = BatteryProviderFactory.make()
        self.notificationService = BatteryNotificationService()
        refreshBatteryData()
        refreshNotificationAuthorizationStatus()
    }

    init(provider: BatteryDataProvider) {
        self.provider = provider
        self.notificationService = BatteryNotificationService()
        refreshBatteryData()
        refreshNotificationAuthorizationStatus()
    }

    init(provider: BatteryDataProvider, notificationService: BatteryNotificationService) {
        self.provider = provider
        self.notificationService = notificationService
        refreshBatteryData()
        refreshNotificationAuthorizationStatus()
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
            return String(localized: "difference.waiting")
        }

        if batteryDifference == 0 {
            return String(localized: "difference.equal")
        }

        return String(
            format: String(localized: "difference.current.format"),
            batteryDifference
        )
    }

    var canStartTracking: Bool {
        !isTracking && !hasReachedEquality && batteryDifference != nil && hasEqualAirPodsBattery == false
    }

    var shouldShowNotificationPermissionButton: Bool {
        !notificationsEnabled
    }

    var notificationPermissionButtonTitle: String {
        switch notificationAuthorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return String(localized: "notifications.permission.allowed")
        case .denied:
            return String(localized: "notifications.permission.open_settings")
        default:
            return String(localized: "notifications.permission.request")
        }
    }

    var notificationPermissionStatusText: String {
        switch notificationAuthorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return String(localized: "notifications.status.allowed")
        case .denied:
            return String(localized: "notifications.status.denied")
        default:
            return notificationPermissionWasRequested
                ? String(localized: "notifications.status.denied")
                : String(localized: "notifications.permission.request")
        }
    }

    func refreshBatteryData() {
        // Replace this provider implementation with SystemBatteryDataProvider
        // or another experiment when a public, compilable data source is found.
        batteryInfo = provider.fetchBatteryInfo().sorted { $0.side.sortOrder < $1.side.sortOrder }
        updateTrackingAfterRefresh()
    }

    func startTracking() {
        guard let batteryDifference, batteryDifference > 0 else {
            return
        }

        isTracking = true
        trackingStartedAt = Date()
        initialDifference = batteryDifference
        lastKnownDifference = batteryDifference
        hasReachedEquality = false
        hasSentEqualityNotification = false
        notificationDeliveryMessage = nil
    }

    func stopTracking() {
        isTracking = false
    }

    func resetTracking() {
        isTracking = false
        trackingStartedAt = nil
        initialDifference = nil
        lastKnownDifference = nil
        hasReachedEquality = false
        hasSentEqualityNotification = false
        notificationDeliveryMessage = nil
    }

    func requestNotificationPermission() {
        if notificationAuthorizationStatus == .denied {
            notificationService.openAppNotificationSettings()
            return
        }

        Task {
            notificationPermissionWasRequested = true
            _ = await notificationService.requestAuthorization()
            await updateNotificationAuthorizationStatus()
        }
    }

    func sendTestNotification() {
        Task {
            let leftPercentage = leftBatteryPercentage ?? 100
            let rightPercentage = rightBatteryPercentage ?? leftPercentage
            let didSend = await notificationService.sendEqualityNotification(
                leftPercentage: leftPercentage,
                rightPercentage: rightPercentage
            )

            await updateNotificationAuthorizationStatus()

            if didSend {
                notificationDeliveryMessage = nil
            } else {
                notificationDeliveryMessage = String(localized: "notifications.send_failed")
            }
        }
    }

    func refreshNotificationAuthorizationStatus() {
        Task {
            await updateNotificationAuthorizationStatus()
        }
    }

    private var leftBatteryPercentage: Int? {
        batteryInfo.first { $0.side == .left }?.batteryPercentage
    }

    private var rightBatteryPercentage: Int? {
        batteryInfo.first { $0.side == .right }?.batteryPercentage
    }

    private func updateTrackingAfterRefresh() {
        guard isTracking else {
            return
        }

        lastKnownDifference = batteryDifference

        guard hasEqualAirPodsBattery, let leftBatteryPercentage, let rightBatteryPercentage else {
            return
        }

        hasReachedEquality = true
        isTracking = false
        sendEqualityNotificationIfNeeded(leftPercentage: leftBatteryPercentage, rightPercentage: rightBatteryPercentage)
    }

    private func sendEqualityNotificationIfNeeded(leftPercentage: Int, rightPercentage: Int) {
        guard !hasSentEqualityNotification else {
            return
        }

        hasSentEqualityNotification = true

        Task {
            let didSend = await notificationService.sendEqualityNotification(
                leftPercentage: leftPercentage,
                rightPercentage: rightPercentage
            )
            await updateNotificationAuthorizationStatus()

            if !didSend {
                notificationDeliveryMessage = String(localized: "notifications.send_failed")
            }
        }
    }

    private func updateNotificationAuthorizationStatus() async {
        let status = await notificationService.getAuthorizationStatus()
        notificationAuthorizationStatus = status
        notificationsEnabled = status.allowsNotifications
        notificationPermissionWasRequested = notificationPermissionWasRequested || status != .notDetermined
    }
}

private extension UNAuthorizationStatus {
    var allowsNotifications: Bool {
        switch self {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied, .notDetermined:
            return false
        @unknown default:
            return false
        }
    }
}

enum BatteryComparisonStatus {
    case equalBatteries
    case differenceDetected
    case waitingForData

    var displayName: String {
        switch self {
        case .equalBatteries:
            return String(localized: "status.equal_batteries")
        case .differenceDetected:
            return String(localized: "status.difference_detected")
        case .waitingForData:
            return String(localized: "status.waiting_for_data")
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
