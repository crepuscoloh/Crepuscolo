//
//  FileImportHandler.swift
//  SideStore
//
//  Created by Magesh K on 20/09/26.
//  Copyright © 2026 SideStore. All rights reserved.
//

import UIKit
import SideSign
import MinimuxerCommon

@MainActor
public final class FileImportHandler {
    public static let shared = FileImportHandler()

    private static let p12Extensions: Set<String> = ["p12", "pfx", "pkcs12"]

    private var pendingImportIPAURL: URL?

    private init() {
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.flushPendingImport()
        }
    }

    private func flushPendingImport() {
        guard let url = pendingImportIPAURL else { return }
        pendingImportIPAURL = nil
        NotificationCenter.default.post(
            name: AppDelegate.importAppDeepLinkNotification,
            object: nil,
            userInfo: [AppDelegate.importAppDeepLinkURLKey: url]
        )
    }

    @discardableResult
    public func handle(fileURL: URL) -> Bool {
        debugLog("[FileImportHandler] handle(fileURL:) called with URL: \(fileURL)")

        let isSecured = fileURL.startAccessingSecurityScopedResource()
        defer {
            if isSecured {
                fileURL.stopAccessingSecurityScopedResource()
            }
        }

        let ext = fileURL.pathExtension.lowercased()
        if ext == "ipa" {
            return handleIPAImport(fileURL: fileURL)
        } else if AppConstants.Pairing.supportedExtensions.contains(ext) {
            return handlePairingFileImport(fileURL: fileURL)
        } else if Self.p12Extensions.contains(ext) {
            return handleP12Import(fileURL: fileURL)
        } else if ext == "mobileprovision" {
            return handleProvisioningProfileImport(fileURL: fileURL)
        }

        debugLog("[FileImportHandler] Unsupported file extension: \(ext)")
        return false
    }

    private func handleIPAImport(fileURL: URL) -> Bool {
        let temporaryDirectory = FileManager.default.uniqueTemporaryURL()
        do {
            try FileManager.default.createDirectory(at: temporaryDirectory, withIntermediateDirectories: true, attributes: nil)
        } catch {
            debugLog("[FileImportHandler] Failed to create temp directory for imported IPA: \(error)")
            return false
        }

        let ipa = temporaryDirectory.appendingPathComponent(fileURL.lastPathComponent)
        do {
            try FileManager.default.copyItem(at: fileURL, to: ipa)
        } catch {
            debugLog("[FileImportHandler] Failed to copy imported IPA: \(error)")
            return false
        }

        if UIApplication.shared.applicationState == .active {
            NotificationCenter.default.post(
                name: AppDelegate.importAppDeepLinkNotification,
                object: nil,
                userInfo: [AppDelegate.importAppDeepLinkURLKey: ipa]
            )
        } else {
            self.pendingImportIPAURL = ipa
        }
        return true
    }

    private func handlePairingFileImport(fileURL: URL) -> Bool {
        do {
            try PairingFileManager.shared.importPairingFile(from: fileURL)
            debugLog("[FileImportHandler] Successfully saved imported pairing file")
            if let topVC = UIApplication.shared.topViewController() {
                let toast = ToastView(text: NSLocalizedString("Pairing File Imported Successfully!", comment: ""), detailText: nil)
                toast.show(in: topVC)
            }
            return true
        } catch {
            debugLog("[FileImportHandler] Failed to save imported pairing file: \(error)")
            if let topVC = UIApplication.shared.topViewController() {
                let toast = ToastView(text: NSLocalizedString("Failed to save Pairing File", comment: ""), detailText: nil)
                toast.show(in: topVC)
            }
            return false
        }
    }

    // needs proper testing with cold-launch Share Sheet imports from Files app
    private func handleP12Import(fileURL: URL) -> Bool {
        guard let p12Data = try? Data(contentsOf: fileURL) else {
            showToast(
                title: NSLocalizedString("Failed to Read .p12 File", comment: ""),
                detail: fileURL.lastPathComponent
            )
            return false
        }

        let filename = fileURL.lastPathComponent

        do {
            let cert = try CertificateManager.parse(p12Data, password: nil)
            presentUnencryptedP12Confirm(cert: cert, filename: filename)
            return true
        } catch ALTCertificateError.decryptionFailed {
            presentP12PasswordPrompt(p12Data: p12Data, filename: filename, errorNote: nil)
            return true
        } catch {
            debugLog("[FileImportHandler] Failed to parse .p12 file '\(filename)': \(error)")
            showToast(
                title: NSLocalizedString("Invalid .p12 Certificate", comment: ""),
                detail: error.localizedDescription
            )
            return false
        }
    }

    private func presentUnencryptedP12Confirm(cert: ALTCertificate, filename: String) {
        guard let topVC = UIApplication.shared.topViewController() else {
            CertificateManager.shared.saveCertificate(cert)
            return
        }

        let validity = CrepuscoloCertificateVault.shared.validityStatus(for: cert.data, fallbackExpiry: cert.x509.expiryDate)
        let alert = UIAlertController(
            title: NSLocalizedString("Import .p12 Certificate", comment: ""),
            message: "\(filename)\n\(cert.name)\nSN: \(cert.serialNumber)\nStatus: \(validity.label)",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: NSLocalizedString("Import & Set Active", comment: ""), style: .default) { [weak self] _ in
            self?.finalizeP12Import(cert: cert, activate: true)
        })
        alert.addAction(UIAlertAction(title: NSLocalizedString("Import Only", comment: ""), style: .default) { [weak self] _ in
            self?.finalizeP12Import(cert: cert, activate: false)
        })
        alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: ""), style: .cancel))
        topVC.present(alert, animated: true)
    }

    private func presentP12PasswordPrompt(p12Data: Data, filename: String, errorNote: String?) {
        guard let topVC = UIApplication.shared.topViewController() else { return }

        var message = String(format: NSLocalizedString("Enter the password for %@.", comment: ""), filename)
        if let errorNote = errorNote {
            message = "\(errorNote)\n\n\(message)"
        }

        let alert = UIAlertController(
            title: NSLocalizedString("Unlock .p12 Certificate", comment: ""),
            message: message,
            preferredStyle: .alert
        )
        alert.addTextField { field in
            field.placeholder = NSLocalizedString("Password", comment: "")
            field.isSecureTextEntry = true
        }

        alert.addAction(UIAlertAction(title: NSLocalizedString("Import & Set Active", comment: ""), style: .default) { [weak self] _ in
            let password = alert.textFields?.first?.text ?? ""
            self?.attemptEncryptedP12Import(p12Data: p12Data, password: password, filename: filename, activate: true)
        })
        alert.addAction(UIAlertAction(title: NSLocalizedString("Import Only", comment: ""), style: .default) { [weak self] _ in
            let password = alert.textFields?.first?.text ?? ""
            self?.attemptEncryptedP12Import(p12Data: p12Data, password: password, filename: filename, activate: false)
        })
        alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: ""), style: .cancel))
        topVC.present(alert, animated: true)
    }

    private func attemptEncryptedP12Import(p12Data: Data, password: String, filename: String, activate: Bool) {
        do {
            let cert = try CertificateManager.parse(p12Data, password: password)
            finalizeP12Import(cert: cert, activate: activate)
        } catch ALTCertificateError.decryptionFailed {
            presentP12PasswordPrompt(
                p12Data: p12Data,
                filename: filename,
                errorNote: NSLocalizedString("Incorrect password. Please try again.", comment: "")
            )
        } catch {
            showToast(
                title: NSLocalizedString("Failed to Import .p12", comment: ""),
                detail: error.localizedDescription
            )
        }
    }

    private func finalizeP12Import(cert: ALTCertificate, activate: Bool) {
        CertificateManager.shared.saveCertificate(cert)
        if activate {
            do {
                try CertificateManager.shared.setActiveCertificate(cert)
                showToast(
                    title: NSLocalizedString(".p12 Imported & Activated!", comment: ""),
                    detail: cert.name
                )
            } catch {
                showToast(
                    title: NSLocalizedString(".p12 Saved (Activation Failed)", comment: ""),
                    detail: error.localizedDescription
                )
            }
        } else {
            showToast(
                title: NSLocalizedString(".p12 Certificate Imported!", comment: ""),
                detail: cert.name
            )
        }
    }

    private func handleProvisioningProfileImport(fileURL: URL) -> Bool {
        do {
            let profile = try ProfileManager.shared.importProfile(from: fileURL)
            let analysis = ProfileManager.shared.analyzeCertificates(for: profile)
            let detail: String
            switch analysis {
            case .signable(let certName, _):
                detail = "\(profile.name) • Ready to sign (\(certName))"
            case .publicOnly(let certName, _):
                detail = "\(profile.name) • Missing private key for \(certName)"
            case .noMatch:
                detail = "\(profile.name) • Import matching .p12 to sign"
            }
            showToast(
                title: NSLocalizedString("Provisioning Profile Imported!", comment: ""),
                detail: detail
            )
            return true
        } catch {
            debugLog("[FileImportHandler] Failed to import provisioning profile: \(error)")
            showToast(
                title: NSLocalizedString("Failed to Import Profile", comment: ""),
                detail: error.localizedDescription
            )
            return false
        }
    }

    private func showToast(title: String, detail: String?) {
        if let topVC = UIApplication.shared.topViewController() {
            let toast = ToastView(text: title, detailText: detail)
            toast.show(in: topVC)
        }
    }
}
