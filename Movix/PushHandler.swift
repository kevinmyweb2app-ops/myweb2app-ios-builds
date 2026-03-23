import Foundation
import UserNotifications

/// Manages push notification registration and token forwarding to the backend.
class PushHandler {

    static let shared = PushHandler()

    var deviceToken: String?

    private init() {}

    /// Register the APNs device token with the My Web2App backend
    func registerToken(_ token: String) {
        guard let url = URL(string: "https://myweb2app.com/api/push/register") else {
            print("[My Web2App] Invalid push registration URL")
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("My Web2App-iOS/1.0", forHTTPHeaderField: "User-Agent")

        let body: [String: Any] = [
            "appId": "eea15915-680b-477c-b06b-f6a952378525",
            "token": token,
            "platform": "ios",
            "deviceInfo": [
                "bundle_id": Bundle.main.bundleIdentifier ?? "",
                "device_model": UIDevice.current.model,
                "os_version": UIDevice.current.systemVersion,
            ] as [String: Any],
        ]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        } catch {
            print("[My Web2App] Failed to serialize push registration body: \(error)")
            return
        }

        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                print("[My Web2App] Push registration failed: \(error.localizedDescription)")
                return
            }
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                print("[My Web2App] Push token registered successfully")
            } else {
                print("[My Web2App] Push registration returned status: \((response as? HTTPURLResponse)?.statusCode ?? 0)")
            }
        }.resume()
    }

    /// Schedule a local notification (useful for testing)
    func scheduleLocalNotification(title: String, body: String, delay: TimeInterval = 5) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("[My Web2App] Local notification error: \(error.localizedDescription)")
            }
        }
    }
}

// Import UIKit for UIDevice
import UIKit
