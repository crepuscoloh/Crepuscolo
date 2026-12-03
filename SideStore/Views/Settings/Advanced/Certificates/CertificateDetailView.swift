//
//  CertificateDetailView.swift
//  SideStore
//
//  Created by Magesh K on 2026-06-29.
//  Copyright © 2026 SideStore. All rights reserved.
//

import SwiftUI
import SideSign

struct DeveloperPortalMetadata {
    var identifier: String?
    var machineName: String?
    var machineIdentifier: String?
    var requesterEmail: String?
    var requesterFirstName: String?
    var requesterLastName: String?
    var displayName: String?
    var certificateType: String? = nil
    var certificateTypeName: String? = nil
    var certificateTypeId: String? = nil
    var platform: String? = nil
    var platformName: String? = nil
    var isManaged: Bool? = nil
    var status: String? = nil
    var ownerName: String? = nil
    var ownerId: String? = nil
    var autoRotationEnabled: Bool? = nil
    var requestedDate: String? = nil
    var serialNumDecimal: String? = nil
}

struct CertificateDetailView: View {
    let certificate: ALTX509Certificate
    let portalMetadata: DeveloperPortalMetadata?
    @ObservedObject var viewModel: CertificatesViewModel
    
    private var signableCert: ALTCertificate? {
        viewModel.getSignableCertificate(for: certificate.serialNumber)
    }
    
    init(certificate: ALTX509Certificate, portalMetadata: DeveloperPortalMetadata? = nil, viewModel: CertificatesViewModel) {
        self.certificate = certificate
        self.portalMetadata = portalMetadata
        self.viewModel = viewModel
    }
    
    @State private var isRedacted = true
    
    @State private var showPrivateKey = false
    @State private var copiedPrivateKey = false
    @State private var copiedPEM = false
    @State private var copiedSerialNumber = false
    @State private var copiedIdentifier = false
    @State private var copiedFingerprintSHA1 = false
    @State private var copiedFingerprintSHA256 = false

    @State private var vaultAlias: String = ""
    @State private var vaultNotes: String = ""
    @State private var vaultPasswordHint: String = ""
    @State private var savedVaultFeedback: Bool = false
    @State private var showExportP12Prompt: Bool = false
    @State private var exportP12Password: String = ""

    private var isActiveSigningCert: Bool {
        viewModel.activeSerialNumber == certificate.serialNumber
    }

    private var matchingLocalProfiles: [ALTProvisioningProfile] {
        CrepuscoloCertificateVault.shared.matchingProfiles(for: certificate)
    }
    
    var body: some View {
        Form {
            Section(header: Text("Crepuscolo Vault & Actions")) {
                TextField("Custom Nickname (e.g. Paid Dev 2026)", text: $vaultAlias)
                TextField("Notes", text: $vaultNotes)
                TextField("Password Hint (optional)", text: $vaultPasswordHint)

                SwiftUI.Button {
                    let meta = CrepuscoloCertMetadata(
                        alias: vaultAlias.trimmingCharacters(in: .whitespacesAndNewlines),
                        notes: vaultNotes.trimmingCharacters(in: .whitespacesAndNewlines),
                        passwordHint: vaultPasswordHint.trimmingCharacters(in: .whitespacesAndNewlines)
                    )
                    CrepuscoloCertificateVault.shared.saveMetadata(meta, for: certificate.serialNumber)
                    savedVaultFeedback = true
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 1_500_000_000)
                        savedVaultFeedback = false
                    }
                } label: {
                    HStack {
                        Image(systemName: savedVaultFeedback ? "checkmark.circle.fill" : "tag.fill")
                            .foregroundColor(savedVaultFeedback ? .green : .accentColor)
                        Text(savedVaultFeedback ? "Saved Tag & Notes" : "Save Tag & Notes")
                    }
                }

                if let signable = signableCert {
                    if !isActiveSigningCert {
                        SwiftUI.Button {
                            viewModel.makeCertificateActive(certificate)
                        } label: {
                            Label("Set as Active Signing Certificate", systemImage: "checkmark.seal.fill")
                                .foregroundColor(.green)
                        }
                    }

                    SwiftUI.Button {
                        exportP12Password = ""
                        showExportP12Prompt = true
                    } label: {
                        Label("Export as .p12", systemImage: "square.and.arrow.up")
                    }
                    .alert("Export .p12 Certificate", isPresented: $showExportP12Prompt) {
                        SecureField("Password (optional)", text: $exportP12Password)
                        SwiftUI.Button("Export") {
                            CertificateExporter.shareP12(signable, password: exportP12Password, onShare: { viewModel.shareURL = $0 }) {
                                viewModel.errorMessage = $0
                            }
                        }
                        SwiftUI.Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("Enter a password to encrypt the exported .p12 file, or leave blank for an unencrypted .p12.")
                    }
                }
            }

            if !matchingLocalProfiles.isEmpty {
                Section(header: Text("Matching Provisioning Profiles (\(matchingLocalProfiles.count))")) {
                    ForEach(matchingLocalProfiles, id: \.uuid) { profile in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(profile.name)
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text(profile.expirationDate > Date() ? "Active" : "Expired")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundColor(profile.expirationDate > Date() ? .green : .red)
                            }
                            Text(profile.bundleIdentifier)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }

            Section {
                Section {
                    if let identifier = portalMetadata?.identifier ?? certificate.identifier {
                        detailRowWithCopy(title: "Certificate ID", value: identifier, isCopied: $copiedIdentifier)
                    }
                    if let certType = portalMetadata?.certificateType ?? certificate.certificateType {
                        detailRow(title: "Certificate Type", value: certType)
                    }
                    if let typeName = portalMetadata?.certificateTypeName ?? certificate.certificateTypeName {
                        detailRow(title: "Type Name", value: typeName)
                    }
                    if let managed = portalMetadata?.isManaged ?? certificate.isManaged {
                        detailRow(title: "Managed", value: managed ? "Yes (Xcode Cloud)" : "No")
                    }
                    if let status = portalMetadata?.status ?? certificate.status {
                        detailRow(title: "Status", value: status)
                    }
                    if let platform = portalMetadata?.platform ?? certificate.platform {
                        detailRow(title: "Platform", value: platform)
                    }
                    if let platformName = portalMetadata?.platformName ?? certificate.platformName {
                        detailRow(title: "Platform Name", value: platformName)
                    }
                    if let machineID = portalMetadata?.machineIdentifier ?? certificate.machineIdentifier {
                        detailRow(title: "Machine ID", value: machineID)
                    }
                    if let createdBy = portalMetadata?.requesterFirstName ?? certificate.requesterFirstName {
                        detailRow(title: "Created By", value: redactableValue(createdBy))
                    }
                    if let email = portalMetadata?.requesterEmail ?? certificate.requesterEmail {
                        detailRow(title: "Requester Email", value: redactableValue(email))
                    }
                    if let ownerName = portalMetadata?.ownerName ?? certificate.ownerName {
                        detailRow(title: "Owner Name", value: redactableValue(ownerName))
                    }
                    if let ownerId = portalMetadata?.ownerId ?? certificate.ownerId {
                        detailRow(title: "Owner ID", value: redactableValue(ownerId))
                    }
                    if let autoRotation = portalMetadata?.autoRotationEnabled ?? certificate.autoRotationEnabled {
                        detailRow(title: "Auto-Rotation", value: autoRotation ? "Enabled" : "Disabled")
                    }
                } header: {
                    Text("Developer Portal Info")
                }
            }
            
            if let certData = certificate.data {
                let details = parseCertificate(derData: certData)
                Section {
                    detailRow(title: "Version", value: details.version)
                    detailRow(title: "Subject", value: redactableValue(details.subject))
                    detailRow(title: "Issuer", value: details.issuer)
                    detailRow(title: "Serial Number (hex)", value: details.serialHex)
                    detailRow(title: "Serial Number (dec)", value: details.serialDec)
                } header: {
                    Text("X.509 Fields")
                }
                
                if let from = details.validFrom, let until = details.validUntil {
                    let stats = computeValidityStats(from: from, until: until)
                    Section {
                        detailRow(title: "Valid From", value: formatDate(from))
                        detailRow(title: "Valid Until", value: formatDate(until))
                        
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Validity Progress")
                                Spacer()
                                Text(String(format: "%.0f%%", stats.progress * 100))
                                    .foregroundColor(.secondary)
                            }
                            ProgressView(value: stats.progress)
                                .tint(.accentColor)
                        }
                        
                        detailRow(title: "Validity Days", value: "Total: \(stats.totalDays), Elapsed: \(stats.elapsedDays), Remaining: \(stats.remainingDays)")
                    } header: {
                        Text("Validity Period")
                    }
                }
                
                Section {
                    detailRow(title: "Public Key", value: details.publicKeyType)
                    detailRow(title: "Signature Algorithm", value: details.signatureAlgorithm)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("SHA-1 Fingerprint")
                                .font(.subheadline)
                                .foregroundColor(.primary)
                            Spacer()
                            
                            #if !os(tvOS)
                            SwiftUI.Button {
                                UIPasteboard.general.string = details.fingerprintSHA1
                                copiedFingerprintSHA1 = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                                    copiedFingerprintSHA1 = false
                                }
                            } label: {
                                Image(systemName: copiedFingerprintSHA1 ? "checkmark" : "doc.on.doc")
                                    .font(.footnote)
                                    .foregroundColor(copiedFingerprintSHA1 ? .green : .accentColor)
                            }
                            .buttonStyle(.plain)
                            #endif
                        }
                        Text(details.fingerprintSHA1)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(.secondary)
                            #if !os(tvOS)
                            .textSelection(.enabled)
                            #endif
                            .lineLimit(nil)
                            .multilineTextAlignment(.leading)
                    }
                    .padding(.vertical, 4)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("SHA-256 Fingerprint")
                                .font(.subheadline)
                                .foregroundColor(.primary)
                            Spacer()
                            
                            #if !os(tvOS)
                            SwiftUI.Button {
                                UIPasteboard.general.string = details.fingerprintSHA256
                                copiedFingerprintSHA256 = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                                    copiedFingerprintSHA256 = false
                                }
                            } label: {
                                Image(systemName: copiedFingerprintSHA256 ? "checkmark" : "doc.on.doc")
                                    .font(.footnote)
                                    .foregroundColor(copiedFingerprintSHA256 ? .green : .accentColor)
                            }
                            .buttonStyle(.plain)
                            #endif
                        }
                        Text(details.fingerprintSHA256)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(.secondary)
                            #if !os(tvOS)
                            .textSelection(.enabled)
                            #endif
                            .lineLimit(nil)
                            .multilineTextAlignment(.leading)
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Signature & Public Key Details")
                }
            }
            
            Section {
                detailRow(title: "Has Private Key", value: signableCert != nil ? "Yes" : "No")
                
                if let privateKey = signableCert?.privateKey {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Private Key Data")
                                .font(.subheadline)
                                .foregroundColor(.primary)
                            Spacer()
                            
                            SwiftUI.Button {
                                showPrivateKey.toggle()
                            } label: {
                                Image(systemName: showPrivateKey ? "eye.slash" : "eye")
                                    .foregroundColor(.accentColor)
                            }
                            .buttonStyle(.plain)
                            
                            #if !os(tvOS)
                            SwiftUI.Button {
                                UIPasteboard.general.string = privateKey.base64EncodedString()
                                copiedPrivateKey = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                                    copiedPrivateKey = false
                                }
                            } label: {
                                Image(systemName: copiedPrivateKey ? "checkmark" : "doc.on.doc")
                                    .foregroundColor(copiedPrivateKey ? .green : .accentColor)
                            }
                            .buttonStyle(.plain)
                            .padding(.leading, 12)
                            #endif
                        }
                        
                        if showPrivateKey {
                            Text(privateKey.base64EncodedString())
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.secondary)
                                #if !os(tvOS)
                                .textSelection(.enabled)
                                #endif
                                .lineLimit(nil)
                                .multilineTextAlignment(.leading)
                        } else {
                            Text("••••••••••••••••••••••••••••")
                                .font(.system(.body, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
                
                if let certData = certificate.data {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Certificate PEM Data")
                                .font(.subheadline)
                                .foregroundColor(.primary)
                            Spacer()
                            
                            #if !os(tvOS)
                            SwiftUI.Button {
                                let pem = String(data: certData, encoding: .utf8) ?? certData.base64EncodedString()
                                UIPasteboard.general.string = pem
                                copiedPEM = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                                    copiedPEM = false
                                }
                            } label: {
                                Image(systemName: copiedPEM ? "checkmark" : "doc.on.doc")
                                    .foregroundColor(copiedPEM ? .green : .accentColor)
                            }
                            .buttonStyle(.plain)
                            #endif
                        }
                        
                        ScrollView(.horizontal, showsIndicators: true) {
                            Text(String(data: certData, encoding: .utf8) ?? certData.base64EncodedString())
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.secondary)
                                #if !os(tvOS)
                                .textSelection(.enabled)
                                #endif
                                .fixedSize(horizontal: true, vertical: false)
                        }
                    }
                    .padding(.vertical, 4)
                }
            } header: {
                Text("Cryptographic Keys")
            }
        }
        .navigationTitle("Certificate Details")
        #if !os(tvOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                SwiftUI.Button {
                    isRedacted.toggle()
                } label: {
                    Image(systemName: isRedacted ? "eye.slash" : "eye")
                }
            }
        }
        .onAppear {
            let meta = CrepuscoloCertificateVault.shared.metadata(for: certificate.serialNumber)
            vaultAlias = meta.alias
            vaultNotes = meta.notes
            vaultPasswordHint = meta.passwordHint
        }
        .sheet(isPresented: Binding<Bool>(
            get: { viewModel.shareURL != nil },
            set: { if !$0 { viewModel.shareURL = nil } }
        )) {
            if let url = viewModel.shareURL {
                ActivityViewController(activityItems: [url])
            }
        }
    }
    
    private func redactableValue(_ value: String, sensitive: Bool = true) -> String {
        if sensitive && isRedacted {
            return "••••••••"
        }
        return value
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .medium
        return formatter.string(from: date)
    }
    
    private func detailRow(title: String, value: String) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)
                .foregroundColor(.primary)
            Spacer()
            Text(value)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.trailing)
                #if !os(tvOS)
                .textSelection(.enabled)
                #endif
        }
    }
    
    private func detailRowWithCopy(title: String, value: String, isCopied: Binding<Bool>) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)
                .foregroundColor(.primary)
            Spacer()
            Text(value)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.trailing)
                #if !os(tvOS)
                .textSelection(.enabled)
                #endif
            
            #if !os(tvOS)
            if value != "N/A" && !value.isEmpty && value != "••••••••" {
                SwiftUI.Button {
                    UIPasteboard.general.string = value
                    isCopied.wrappedValue = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        isCopied.wrappedValue = false
                    }
                } label: {
                    Image(systemName: isCopied.wrappedValue ? "checkmark" : "doc.on.doc")
                        .font(.footnote)
                        .foregroundColor(isCopied.wrappedValue ? .green : .accentColor)
                }
                .buttonStyle(.plain)
                .padding(.leading, 8)
            }
            #endif
        }
    }
}
