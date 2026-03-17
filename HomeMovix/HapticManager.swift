import UIKit

/// Centralized haptic feedback manager with pre-warmed generators for instant response.
class HapticManager {

    static let shared = HapticManager()

    private let impactLight = UIImpactFeedbackGenerator(style: .light)
    private let impactMedium = UIImpactFeedbackGenerator(style: .medium)
    private let impactHeavy = UIImpactFeedbackGenerator(style: .heavy)
    private let impactRigid = UIImpactFeedbackGenerator(style: .rigid)
    private let impactSoft = UIImpactFeedbackGenerator(style: .soft)
    private let notification = UINotificationFeedbackGenerator()
    private let selection = UISelectionFeedbackGenerator()

    private init() {
        // Pre-warm generators for instant feedback
        impactLight.prepare()
        impactMedium.prepare()
        impactHeavy.prepare()
        notification.prepare()
        selection.prepare()
    }

    /// Play haptic feedback by type name.
    /// Supported types: light, medium, heavy, rigid, soft, success, error, warning, selection
    func play(_ type: String) {
        switch type {
        case "light":
            impactLight.impactOccurred()
            impactLight.prepare()
        case "medium":
            impactMedium.impactOccurred()
            impactMedium.prepare()
        case "heavy":
            impactHeavy.impactOccurred()
            impactHeavy.prepare()
        case "rigid":
            impactRigid.impactOccurred()
            impactRigid.prepare()
        case "soft":
            impactSoft.impactOccurred()
            impactSoft.prepare()
        case "success":
            notification.notificationOccurred(.success)
            notification.prepare()
        case "error":
            notification.notificationOccurred(.error)
            notification.prepare()
        case "warning":
            notification.notificationOccurred(.warning)
            notification.prepare()
        case "selection":
            selection.selectionChanged()
            selection.prepare()
        default:
            impactLight.impactOccurred()
            impactLight.prepare()
        }
    }

    /// Play impact with custom intensity (0.0 - 1.0)
    func playImpact(style: UIImpactFeedbackGenerator.FeedbackStyle, intensity: CGFloat = 1.0) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred(intensity: max(0, min(1, intensity)))
    }
}
