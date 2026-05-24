import Foundation
import UIKit
import UserNotifications

final class BatteryNotificationService: NSObject, UNUserNotificationCenterDelegate {
    override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    func getAuthorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    @MainActor
    func openAppNotificationSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else {
            return
        }

        UIApplication.shared.open(url)
    }

    func sendEqualityNotification(leftPercentage: Int, rightPercentage: Int) async -> Bool {
        let status = await getAuthorizationStatus()

        guard status.allowsNotifications else {
            return false
        }

        let content = UNMutableNotificationContent()
        content.title = String(localized: "notification.equality.title")
        content.body = String(
            format: String(localized: "notification.equality.body.format"),
            min(leftPercentage, rightPercentage)
        )
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "airpods-battery-equality-\(UUID().uuidString)",
            content: content,
            trigger: nil
        )

        do {
            try await UNUserNotificationCenter.current().add(request)
            return true
        } catch {
            return false
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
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
