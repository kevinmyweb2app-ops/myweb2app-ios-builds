import UIKit
import CoreSpotlight
import MobileCoreServices

@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {

        // OneSignal initialization (if configured)
        

        // Setup Quick Actions (App Shortcuts)
        setupQuickActions(application)

        // Request ATT authorization for analytics (iOS 14+)
        // Analytics tracking not enabled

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


    // MARK: - Spotlight Indexing
    static func indexContent(title: String, description: String, url: String) {
        let attributeSet = CSSearchableItemAttributeSet(contentType: .url)
        attributeSet.title = title
        attributeSet.contentDescription = description
        attributeSet.url = URL(string: url)

        let item = CSSearchableItem(
            uniqueIdentifier: url,
            domainIdentifier: "app.myweb2app.testiosapp",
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
