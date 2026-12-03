//
//  AppLockManager.swift
//  Crepuscolo (fork of SideStore)
//
//  Copyright © 2026 Crepuscolo / SideStore contributors. Licensed under AGPLv3.
//

import UIKit
import SwiftUI
#if !os(tvOS)
import LocalAuthentication
#endif

@MainActor
public final class AppLockManager: ObservableObject {
    public static let shared = AppLockManager()

    private static let enabledKey = "crepuscoloAppLockEnabled"

    @Published public var isEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: Self.enabledKey)
            if !isEnabled {
                dismissLockOverlay()
            }
        }
    }

    @Published public private(set) var isLocked: Bool = false
    @Published public private(set) var lastErrorMessage: String? = nil

    private var lockHostingController: UIHostingController<AppLockOverlayView>?
    private var isAuthenticating: Bool = false

    private init() {
        self.isEnabled = UserDefaults.standard.bool(forKey: Self.enabledKey)
    }

    public var isDeviceAuthAvailable: Bool {
        #if !os(tvOS)
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
        #else
        return false
        #endif
    }

    public var biometryDisplayName: String {
        #if !os(tvOS)
        let context = LAContext()
        var error: NSError?
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        switch context.biometryType {
        case .faceID:
            return "Face ID"
        case .touchID:
            return "Touch ID"
        default:
            return "Device Passcode"
        }
        #else
        return "Unavailable"
        #endif
    }

    public func lockIfEnabled() {
        #if !os(tvOS)
        guard isEnabled, isDeviceAuthAvailable else { return }
        guard !isLocked else { return }
        isLocked = true
        lastErrorMessage = nil
        presentLockOverlay()
        #endif
    }

    public func unlockIfNeeded() {
        #if !os(tvOS)
        guard isEnabled, isLocked, !isAuthenticating else { return }
        Task { @MainActor in
            _ = await authenticate()
        }
        #endif
    }

    // needs proper testing on Face ID and Touch ID devices when returning from background
    @discardableResult
    public func authenticate() async -> Bool {
        #if !os(tvOS)
        guard !isAuthenticating else { return false }
        isAuthenticating = true
        defer { isAuthenticating = false }

        let context = LAContext()
        context.localizedCancelTitle = NSLocalizedString("Cancel", comment: "")
        let reason = NSLocalizedString("Unlock Crepuscolo to access your certificates and apps.", comment: "")

        do {
            let success = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
            if success {
                self.lastErrorMessage = nil
                self.dismissLockOverlay()
                return true
            }
            return false
        } catch {
            self.lastErrorMessage = error.localizedDescription
            debugLog("[AppLockManager] Biometric authentication failed: \(error.localizedDescription)")
            return false
        }
        #else
        dismissLockOverlay()
        return true
        #endif
    }

    private func presentLockOverlay() {
        guard lockHostingController == nil else { return }
        guard let window = UIApplication.alt_shared?.alt_keyWindow else { return }

        let overlay = UIHostingController(rootView: AppLockOverlayView(lockManager: self))
        overlay.view.backgroundColor = .clear
        overlay.view.frame = window.bounds
        overlay.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        window.addSubview(overlay.view)
        self.lockHostingController = overlay
    }

    private func dismissLockOverlay() {
        isLocked = false
        lockHostingController?.view.removeFromSuperview()
        lockHostingController = nil
    }
}

struct AppLockOverlayView: View {
    @ObservedObject var lockManager: AppLockManager

    var body: some View {
        ZStack {
            Color.black.opacity(0.94)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 56))
                    .foregroundColor(Color(white: 0.82))

                Text("Crepuscolo Locked")
                    .font(.title2.bold())
                    .foregroundColor(.white)

                Text("Authenticate with \(lockManager.biometryDisplayName) to continue.")
                    .font(.subheadline)
                    .foregroundColor(Color.white.opacity(0.65))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)

                if let errorMessage = lockManager.lastErrorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundColor(.orange)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }

                SwiftUI.Button {
                    Task {
                        _ = await lockManager.authenticate()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "faceid")
                        Text("Unlock Crepuscolo")
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(.black)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Color(white: 0.88))
                    .cornerRadius(12)
                }
                .padding(.top, 8)
            }
        }
    }
}
