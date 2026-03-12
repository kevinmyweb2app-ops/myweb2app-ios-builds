import UIKit
import UserNotifications
import AppTrackingTransparency
import CoreSpotlight
import MobileCoreServices

@main
class AppDelegate: UIResponder, UIApplicationDelegate, UNUserNotificationCenterDelegate {

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Register for push notifications
        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            if granted {
                DispatchQueue.main.async {
                    application.registerForRemoteNotifications()
                }
            }
            if let error = error {
                print("[My Web2App] Push auth error: \(error.localizedDescription)")
            }
        }

        // OneSignal initialization (if configured)
        

        // Setup Quick Actions (App Shortcuts)
        setupQuickActions(application)

        // Request ATT authorization for analytics (iOS 14+)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            if #available(iOS 14, *) {
                ATTrackingManager.requestTrackingAuthorization { status in
                    switch status {
                    case .authorized:
                        print("[My Web2App] Tracking authorized")
                    case .denied:
                        print("[My Web2App] Tracking denied")
                    case .restricted:
                        print("[My Web2App] Tracking restricted")
                    case .notDetermined:
                        print("[My Web2App] Tracking not determined")
                    @unknown default:
                        break
                    }
                }
            }
        }

        return true
    }

    // MARK: - Quick Actions (App Shortcuts)
    private func setupQuickActions(_ application: UIApplication) {
        application.shortcutItems = [
            UIApplicationShortcutItem(
                type: "home",
                localizedTitle: "Home",
                localizedSubtitle: nil,
                icon: UIApplicationShortcutIcon(type: .home),
                userInfo: nil
            ),
            UIApplicationShortcutItem(
                type: "refresh",
                localizedTitle: "Refresh",
                localizedSubtitle: nil,
                icon: UIApplicationShortcutIcon(type: .update),
                userInfo: nil
            )
        ]
    }

    func application(_ application: UIApplication, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        switch shortcutItem.type {
        case "home":
            NotificationCenter.default.post(name: NSNotification.Name("QuickAction"), object: "home")
        case "refresh":
            NotificationCenter.default.post(name: NSNotification.Name("QuickAction"), object: "refresh")
        default:
            break
        }
        completionHandler(true)
    }

    // MARK: UISceneSession Lifecycle
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {
    }

    // MARK: - Deep Links (Universal Links)
    func application(_ application: UIApplication, continue userActivity: NSUserActivity, restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void) -> Bool {
        // Handle Spotlight search result tap
        if userActivity.activityType == CSSearchableItemActionType,
           let uniqueId = userActivity.userInfo?[CSSearchableItemActivityIdentifier] as? String {
            NotificationCenter.default.post(name: NSNotification.Name("DeepLink"), object: URL(string: uniqueId))
            return true
        }

        guard userActivity.activityType == NSUserActivityTypeBrowsingWeb,
              let url = userActivity.webpageURL else {
            return false
        }
        NotificationCenter.default.post(name: NSNotification.Name("DeepLink"), object: url)
        return true
    }

    // MARK: - APNs Registration
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        let token = deviceToken.map { String(format: "%02.2hhx", $0) }.joined()
        print("[My Web2App] APNs device token: \(token)")
        PushHandler.shared.deviceToken = token
        PushHandler.shared.registerToken(token)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("[My Web2App] APNs registration failed: \(error.localizedDescription)")
    }

    // MARK: - UNUserNotificationCenterDelegate
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        // Show notification even when app is in foreground
        completionHandler([.banner, .badge, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        if let urlString = userInfo["url"] as? String, let url = URL(string: urlString) {
            NotificationCenter.default.post(name: NSNotification.Name("DeepLink"), object: url)
        }
        completionHandler()
    }

    // MARK: - Spotlight Indexing
    static func indexContent(title: String, description: String, url: String) {
        let attributeSet = CSSearchableItemAttributeSet(contentType: .url)
        attributeSet.title = title
        attributeSet.contentDescription = description
        attributeSet.url = URL(string: url)

        let item = CSSearchableItem(
            uniqueIdentifier: url,
            domainIdentifier: "app.appforge.movixplateformemultimdiaprivee",
            attributeSet: attributeSet
        )
        item.expirationDate = Date.distantFuture

        CSSearchableIndex.default().indexSearchableItems([item]) { error in
            if let error = error {
                print("[My Web2App] Spotlight indexing error: \(error.localizedDescription)")
            }
        }
    }

    static func removeAllSpotlightItems() {
        CSSearchableIndex.default().deleteAllSearchableItems { error in
            if let error = error {
                print("[My Web2App] Spotlight cleanup error: \(error.localizedDescription)")
            }
        }
    }
}
