//
//  AppDelegate.swift
//  The List
//

import UIKit
import UserNotifications

class AppDelegate: NSObject, UIApplicationDelegate {
    static var settings: AgentSettings?
    static weak var syncService: AgentSyncService?
    private static let notificationPromptedKey = "notifications.promptedAfterValue"

    static func requestNotificationsAfterFirstValue() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: notificationPromptedKey) else { return }
        defaults.set(true, forKey: notificationPromptedKey)

        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            if let error { print("[APNs] Authorization error: \(error)") }
            guard granted else { return }
            DispatchQueue.main.async {
                UIApplication.shared.registerForRemoteNotifications()
            }
        }
    }

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        return true
    }

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        UserDefaults.standard.set(deviceToken, forKey: "apnsDeviceToken")
        Task { @MainActor in
            guard let settings = AppDelegate.settings, settings.isConfigured else { return }
            let client = AgentClient(settings: settings)
            await client.registerDevice(token: deviceToken)
        }
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        print("[APNs] Failed to register for remote notifications: \(error)")
    }

    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        if userInfo["taskId"] != nil {
            Task { await AppDelegate.syncService?.tick() }
        }
        completionHandler(.newData)
    }
}
