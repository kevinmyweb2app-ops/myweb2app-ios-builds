import LocalAuthentication

/// Handles biometric authentication (Face ID / Touch ID).
class BiometricAuth {

    enum BiometricType {
        case none
        case touchID
        case faceID
        case opticID
    }

    /// Returns the available biometric type
    static var biometricType: BiometricType {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return .none
        }
        switch context.biometryType {
        case .touchID:
            return .touchID
        case .faceID:
            return .faceID
        case .opticID:
            return .opticID
        default:
            return .none
        }
    }

    /// Check if biometric authentication is available
    static var isAvailable: Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
    }

    /// Authenticate using biometrics with fallback to device passcode
    static func authenticate(reason: String, completion: @escaping (Bool, String?) -> Void) {
        let context = LAContext()
        context.localizedCancelTitle = "Cancel"
        context.localizedFallbackTitle = "Use Passcode"

        var error: NSError?

        // Try biometric first, fall back to device owner (passcode)
        let policy: LAPolicy = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
            ? .deviceOwnerAuthenticationWithBiometrics
            : .deviceOwnerAuthentication

        if let error = error {
            DispatchQueue.main.async {
                completion(false, error.localizedDescription)
            }
            return
        }

        context.evaluatePolicy(policy, localizedReason: reason) { success, evaluationError in
            DispatchQueue.main.async {
                if success {
                    completion(true, nil)
                } else {
                    let errorMsg: String
                    if let laError = evaluationError as? LAError {
                        switch laError.code {
                        case .userCancel:
                            errorMsg = "Authentication cancelled by user"
                        case .userFallback:
                            errorMsg = "User chose passcode fallback"
                        case .biometryNotAvailable:
                            errorMsg = "Biometric authentication not available"
                        case .biometryNotEnrolled:
                            errorMsg = "No biometric data enrolled"
                        case .biometryLockout:
                            errorMsg = "Biometric authentication locked out"
                        default:
                            errorMsg = laError.localizedDescription
                        }
                    } else {
                        errorMsg = evaluationError?.localizedDescription ?? "Authentication failed"
                    }
                    completion(false, errorMsg)
                }
            }
        }
    }
}
