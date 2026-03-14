import Foundation
import UIKit

class LicenseChecker {

    static let shared = LicenseChecker()

    private let apiURL = "https://myweb2app.com/api/license/check"
    private let appId = "63d5e02c-a121-4236-931f-b9d073ecb563"
    private let bundleId = "app.appforge.movixplateformemultimdiaprivee"

    private let cacheKey = "license_status"
    private let cacheTimeKey = "license_check_time"
    private let cacheMessageKey = "license_message"
    private let cacheInterval: TimeInterval = 6 * 60 * 60 // 6 hours

    enum LicenseStatus {
        case active
        case suspended(String)
        case maintenance(String, String?)
        case expired(String)
    }

    // MARK: - Check License

    func check(from viewController: UIViewController, completion: @escaping (Bool) -> Void) {
        let defaults = UserDefaults.standard
        let lastCheck = defaults.double(forKey: cacheTimeKey)
        let cachedStatus = defaults.string(forKey: cacheKey) ?? "active"
        let cachedMessage = defaults.string(forKey: cacheMessageKey) ?? ""
        let now = Date().timeIntervalSince1970

        // Use cache if checked recently and was active
        if now - lastCheck < cacheInterval && cachedStatus == "active" {
            completion(true)
            return
        }

        // If cache says blocked, use it but still re-check
        if cachedStatus != "active" && now - lastCheck < cacheInterval {
            showBlockingScreen(on: viewController, status: cachedStatus, message: cachedMessage)
            completion(false)
            return
        }

        // Network check
        var urlStr = apiURL + "?app_id=\(appId)&package=\(bundleId)"
        guard let url = URL(string: urlStr) else {
            completion(true) // fail-open
            return
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 5

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self = self else {
                    completion(true)
                    return
                }

                if let error = error {
                    // Network error — fail-open if cache was active
                    if cachedStatus == "active" || cachedStatus.isEmpty {
                        completion(true)
                    } else {
                        self.showBlockingScreen(on: viewController, status: cachedStatus, message: cachedMessage)
                        completion(false)
                    }
                    return
                }

                guard let data = data,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let status = json["status"] as? String else {
                    completion(true) // fail-open
                    return
                }

                let message = json["message"] as? String ?? ""
                let eta = json["maintenance_eta"] as? String

                // Cache result
                defaults.set(status, forKey: self.cacheKey)
                defaults.set(message, forKey: self.cacheMessageKey)
                defaults.set(now, forKey: self.cacheTimeKey)

                if status == "active" {
                    completion(true)
                } else {
                    self.showBlockingScreen(on: viewController, status: status, message: message, eta: eta)
                    completion(false)
                }
            }
        }.resume()
    }

    // MARK: - Blocking Screen

    private func showBlockingScreen(on vc: UIViewController, status: String, message: String, eta: String? = nil) {
        // Remove any existing blocking view
        vc.view.viewWithTag(8888)?.removeFromSuperview()

        let overlay = UIView(frame: vc.view.bounds)
        overlay.tag = 8888
        overlay.backgroundColor = UIColor.systemBackground
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]

        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false

        // Icon
        let iconLabel = UILabel()
        iconLabel.text = status == "maintenance" ? "\u{1F527}" : "\u{1F512}"
        iconLabel.font = .systemFont(ofSize: 64)

        // Title
        let titleLabel = UILabel()
        switch status {
        case "suspended":
            titleLabel.text = "Application suspendue"
        case "maintenance":
            titleLabel.text = "Maintenance en cours"
        case "expired":
            titleLabel.text = "Application indisponible"
        default:
            titleLabel.text = "Application indisponible"
        }
        titleLabel.font = .boldSystemFont(ofSize: 22)
        titleLabel.textColor = .label

        // Message
        let msgLabel = UILabel()
        msgLabel.text = message.isEmpty ? "Cette application est temporairement indisponible." : message
        msgLabel.font = .systemFont(ofSize: 15)
        msgLabel.textColor = .secondaryLabel
        msgLabel.numberOfLines = 0
        msgLabel.textAlignment = .center

        stack.addArrangedSubview(iconLabel)
        stack.addArrangedSubview(titleLabel)
        stack.addArrangedSubview(msgLabel)

        // ETA for maintenance
        if let eta = eta, !eta.isEmpty {
            let etaLabel = UILabel()
            etaLabel.text = "Retour prevu : \(eta)"
            etaLabel.font = .systemFont(ofSize: 13)
            etaLabel.textColor = .tertiaryLabel
            stack.addArrangedSubview(etaLabel)
        }

        // Retry button for maintenance/suspended
        if status == "maintenance" || status == "suspended" {
            let retryButton = UIButton(type: .system)
            retryButton.setTitle("Reessayer", for: .normal)
            retryButton.titleLabel?.font = .boldSystemFont(ofSize: 17)
            retryButton.addTarget(vc, action: #selector(UIViewController.retryLicenseCheck), for: .touchUpInside)
            stack.addArrangedSubview(retryButton)
        }

        overlay.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: overlay.leadingAnchor, constant: 40),
        ])

        vc.view.addSubview(overlay)
        vc.view.bringSubviewToFront(overlay)
    }
}

// Extension for retry action
extension UIViewController {
    @objc func retryLicenseCheck() {
        // Remove blocking overlay and re-check
        view.viewWithTag(8888)?.removeFromSuperview()
        LicenseChecker.shared.check(from: self) { _ in }
    }
}
