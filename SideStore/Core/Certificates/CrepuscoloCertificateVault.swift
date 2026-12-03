//
//  CrepuscoloCertificateVault.swift
//  Crepuscolo (fork of SideStore)
//
//  Copyright © 2026 Crepuscolo / SideStore contributors. Licensed under AGPLv3.
//

import Foundation
import SideSign

public struct CrepuscoloCertMetadata: Codable, Equatable, Sendable {
    public var alias: String
    public var notes: String
    public var passwordHint: String
    public var updatedAt: Date

    public init(alias: String = "", notes: String = "", passwordHint: String = "", updatedAt: Date = Date()) {
        self.alias = alias
        self.notes = notes
        self.passwordHint = passwordHint
        self.updatedAt = updatedAt
    }

    public var isEmpty: Bool {
        alias.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        passwordHint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

public enum CertValidityStatus: Equatable, Sendable {
    case valid(daysRemaining: Int)
    case expiringSoon(daysRemaining: Int)
    case expired(daysAgo: Int)
    case unknown

    public var label: String {
        switch self {
        case .valid(let days):
            return "\(days)d left"
        case .expiringSoon(let days):
            return days == 0 ? "Expires today" : "\(days)d left"
        case .expired(let days):
            return days <= 0 ? "Expired" : "Expired \(days)d ago"
        case .unknown:
            return "Unknown"
        }
    }

    public var isExpired: Bool {
        if case .expired = self { return true }
        return false
    }

    public var isExpiringOrExpired: Bool {
        switch self {
        case .expired, .expiringSoon:
            return true
        default:
            return false
        }
    }
}

public struct P12InspectionReport {
    public let certificate: ALTCertificate
    public let details: ParsedCertificateDetails?
    public let validityStatus: CertValidityStatus
    public let matchedLocalProfiles: [ALTProvisioningProfile]
}

public final class CrepuscoloCertificateVault: @unchecked Sendable {
    public static let shared = CrepuscoloCertificateVault()

    private let metadataPrefix = "crepuscoloCertVaultMeta_"
    private let expiringSoonThresholdDays = 14

    private init() {}

    private func normalizedSerial(_ serial: String) -> String {
        var cleaned = serial.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if cleaned.hasPrefix("0X") {
            cleaned.removeFirst(2)
        }
        while cleaned.hasPrefix("0") && cleaned.count > 1 {
            cleaned.removeFirst()
        }
        return cleaned
    }

    public func metadata(for serialNumber: String) -> CrepuscoloCertMetadata {
        let key = metadataPrefix + normalizedSerial(serialNumber)
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode(CrepuscoloCertMetadata.self, from: data) else {
            return CrepuscoloCertMetadata()
        }
        return decoded
    }

    public func saveMetadata(_ metadata: CrepuscoloCertMetadata, for serialNumber: String) {
        let key = metadataPrefix + normalizedSerial(serialNumber)
        if metadata.isEmpty {
            UserDefaults.standard.removeObject(forKey: key)
            return
        }
        var updated = metadata
        updated.updatedAt = Date()
        if let encoded = try? JSONEncoder().encode(updated) {
            UserDefaults.standard.set(encoded, forKey: key)
        }
    }

    public func deleteMetadata(for serialNumber: String) {
        let key = metadataPrefix + normalizedSerial(serialNumber)
        UserDefaults.standard.removeObject(forKey: key)
    }

    public func displayTitle(for cert: ALTX509Certificate) -> String {
        let alias = metadata(for: cert.serialNumber).alias.trimmingCharacters(in: .whitespacesAndNewlines)
        if !alias.isEmpty {
            return alias
        }
        return cert.machineName ?? cert.name
    }

    public func validityStatus(for certData: Data?, fallbackExpiry: Date? = nil) -> CertValidityStatus {
        var validUntil: Date? = nil
        if let certData = certData {
            let details = parseCertificate(derData: certData)
            validUntil = details.validUntil
        }
        if validUntil == nil, let fallback = fallbackExpiry, fallback.timeIntervalSince1970 > 0 {
            validUntil = fallback
        }
        guard let expiry = validUntil else { return .unknown }

        let now = Date()
        let dayInterval = expiry.timeIntervalSince(now) / 86400.0
        if expiry <= now {
            let daysAgo = max(0, Int(ceil(-dayInterval)))
            return .expired(daysAgo: daysAgo)
        }
        let daysRemaining = max(0, Int(floor(dayInterval)))
        if daysRemaining <= expiringSoonThresholdDays {
            return .expiringSoon(daysRemaining: daysRemaining)
        }
        return .valid(daysRemaining: daysRemaining)
    }

    public func validityStatus(for cert: ALTX509Certificate) -> CertValidityStatus {
        return validityStatus(for: cert.data, fallbackExpiry: cert.expiryDate)
    }

    public func certificateMatchesProfile(certSerial: String, certData: Data?, profile: ALTProvisioningProfile) -> Bool {
        let targetSerial = normalizedSerial(certSerial)
        for profileCert in profile.certificates {
            if normalizedSerial(profileCert.serialNumber) == targetSerial {
                return true
            }
            if let cData = certData, let pData = profileCert.data, cData == pData {
                return true
            }
        }
        return false
    }

    public func matchingProfiles(for cert: ALTX509Certificate) -> [ALTProvisioningProfile] {
        let allProfiles = ProfileManager.shared.getAllLocalProfiles()
        return allProfiles.filter { profile in
            certificateMatchesProfile(certSerial: cert.serialNumber, certData: cert.data, profile: profile)
        }
    }

    // needs proper testing with encrypted enterprise and ad-hoc .p12 bundles
    public func inspectP12(data: Data, password: String?) throws -> P12InspectionReport {
        let trimmedPassword: String?
        if let password = password, !password.isEmpty {
            trimmedPassword = password
        } else {
            trimmedPassword = nil
        }

        let cert = try CertificateManager.parse(data, password: trimmedPassword)
        let details = cert.data.map { parseCertificate(derData: $0) }
        let status = validityStatus(for: cert.data, fallbackExpiry: cert.x509.expiryDate)
        let matchedProfiles = ProfileManager.shared.getAllLocalProfiles().filter { profile in
            certificateMatchesProfile(certSerial: cert.serialNumber, certData: cert.data, profile: profile)
        }

        return P12InspectionReport(
            certificate: cert,
            details: details,
            validityStatus: status,
            matchedLocalProfiles: matchedProfiles
        )
    }

    @discardableResult
    public func cleanupExpiredLocalItems() -> (removedCerts: Int, removedProfiles: Int) {
        let activeSerial = CertificateManager.shared.activeCertificate?.serialNumber
        let localCerts = CertificateManager.shared.getAllLocalX509Certificates()
        var removedCerts = 0

        for cert in localCerts {
            if let activeSerial = activeSerial, normalizedSerial(cert.serialNumber) == normalizedSerial(activeSerial) {
                continue
            }
            if validityStatus(for: cert).isExpired {
                CertificateManager.shared.deleteCertificate(serialNumber: cert.serialNumber)
                deleteMetadata(for: cert.serialNumber)
                removedCerts += 1
            }
        }

        let now = Date()
        let localProfiles = ProfileManager.shared.getAllLocalProfiles()
        var removedProfiles = 0
        for profile in localProfiles where profile.expirationDate <= now {
            ProfileManager.shared.deleteProfile(uuid: profile.uuid)
            removedProfiles += 1
        }

        debugLog("[CrepuscoloCertificateVault] Cleanup removed \(removedCerts) expired cert(s) and \(removedProfiles) expired profile(s).")
        return (removedCerts, removedProfiles)
    }
}
