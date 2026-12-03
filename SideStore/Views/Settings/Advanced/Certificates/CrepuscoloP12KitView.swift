//
//  CrepuscoloP12KitView.swift
//  Crepuscolo (fork of SideStore)
//
//  Copyright © 2026 Crepuscolo / SideStore contributors. Licensed under AGPLv3.
//

import SwiftUI
import SideSign
import UniformTypeIdentifiers

struct CrepuscoloP12KitView: View {
    var onCompleted: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss

    @State private var p12Data: Data? = nil
    @State private var p12Filename: String = ""
    @State private var p12Password: String = ""

    @State private var profileData: Data? = nil
    @State private var profileFilename: String = ""
    @State private var parsedProfile: ALTProvisioningProfile? = nil

    @State private var customAlias: String = ""
    @State private var customNotes: String = ""
    @State private var passwordHint: String = ""
    @State private var setAsActiveCertificate: Bool = true

    @State private var inspectionReport: P12InspectionReport? = nil
    @State private var inspectionError: String? = nil

    @State private var activePicker: ActiveFilePicker? = nil
    @State private var resultAlertTitle: String = ""
    @State private var resultAlertMessage: String = ""
    @State private var showResultAlert: Bool = false
    @State private var importSucceeded: Bool = false

    private enum ActiveFilePicker: Identifiable {
        case p12
        case mobileprovision
        var id: Int { hashValue }
    }

    private var p12Types: [UTType] {
        ["p12", "pfx", "pkcs12"].compactMap { UTType(filenameExtension: $0) }
    }

    private var profileTypes: [UTType] {
        ["mobileprovision"].compactMap { UTType(filenameExtension: $0) }
    }

    private var pairMatchState: PairMatchState {
        guard let report = inspectionReport, let profile = parsedProfile else {
            return .incomplete
        }
        let matches = CrepuscoloCertificateVault.shared.certificateMatchesProfile(
            certSerial: report.certificate.serialNumber,
            certData: report.certificate.data,
            profile: profile
        )
        return matches ? .matched : .mismatched
    }

    private enum PairMatchState {
        case incomplete
        case matched
        case mismatched
    }

    var body: some View {
        NavigationView {
            Form {
                p12FileSection

                if let report = inspectionReport {
                    inspectionSummarySection(report: report)
                }

                provisioningProfileSection

                metadataAndOptionsSection

                importActionSection
            }
            .navigationTitle(".p12 Signing Kit")
            #if !os(tvOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    SwiftUI.Button("Close") {
                        dismiss()
                    }
                }
            }
            #if !os(tvOS)
            .fileImporter(
                isPresented: Binding(
                    get: { activePicker != nil },
                    set: { if !$0 { activePicker = nil } }
                ),
                allowedContentTypes: activePicker == .mobileprovision ? profileTypes : p12Types,
                allowsMultipleSelection: false
            ) { result in
                handleFileSelection(result)
            }
            #endif
            .alert(resultAlertTitle, isPresented: $showResultAlert) {
                SwiftUI.Button("OK", role: .cancel) {
                    if importSucceeded {
                        onCompleted?()
                        dismiss()
                    }
                }
            } message: {
                Text(resultAlertMessage)
            }
        }
    }

    private var p12FileSection: some View {
        Section(
            header: Text("1. PKCS#12 Certificate (.p12 / .pfx)"),
            footer: Text("Validate your .p12 file and password before importing into Keychain.")
        ) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(p12Filename.isEmpty ? "No .p12 Selected" : p12Filename)
                        .font(.subheadline.weight(.semibold))
                    if let data = p12Data {
                        Text("\(data.count) bytes loaded")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                Spacer()
                #if !os(tvOS)
                SwiftUI.Button(p12Data == nil ? "Choose .p12" : "Change") {
                    activePicker = .p12
                }
                #endif
            }

            SecureField("Certificate Password (leave blank if none)", text: $p12Password)
                .onChange(of: p12Password) { _ in
                    inspectionError = nil
                }

            SwiftUI.Button {
                verifyLoadedP12()
            } label: {
                HStack {
                    Image(systemName: "checkmark.shield")
                    Text("Verify .p12 & Inspect X.509")
                        .fontWeight(.medium)
                }
            }
            .disabled(p12Data == nil)

            if let error = inspectionError {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.orange)
                }
            }
        }
    }

    private func inspectionSummarySection(report: P12InspectionReport) -> some View {
        Section(header: Text("Verified Certificate Preview")) {
            HStack {
                Text("Status")
                Spacer()
                validityPill(for: report.validityStatus)
            }

            HStack {
                Text("Name")
                Spacer()
                Text(report.certificate.name)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.trailing)
            }

            HStack {
                Text("Serial Number")
                Spacer()
                Text(report.certificate.serialNumber)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(.secondary)
            }

            if let details = report.details {
                HStack {
                    Text("Issuer")
                    Spacer()
                    Text(details.issuer)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.trailing)
                }

                if let until = details.validUntil {
                    HStack {
                        Text("Expires")
                        Spacer()
                        Text(formatDate(until))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }

            HStack {
                Text("Private Key")
                Spacer()
                Label("Included & Ready", systemImage: "key.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.green)
            }

            if !report.matchedLocalProfiles.isEmpty {
                HStack {
                    Text("Matching Local Profiles")
                    Spacer()
                    Text("\(report.matchedLocalProfiles.count) ready")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.green)
                }
            }
        }
    }

    private var provisioningProfileSection: some View {
        Section(
            header: Text("2. Provisioning Profile (Optional)"),
            footer: Text("Pair a .mobileprovision file to immediately check compatibility with your .p12 certificate.")
        ) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(profileFilename.isEmpty ? "No .mobileprovision Selected" : profileFilename)
                        .font(.subheadline.weight(.semibold))
                    if let profile = parsedProfile {
                        Text("\(profile.name) • \(profile.teamIdentifier)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                Spacer()
                #if !os(tvOS)
                SwiftUI.Button(parsedProfile == nil ? "Choose Profile" : "Change") {
                    activePicker = .mobileprovision
                }
                #endif
            }

            if parsedProfile != nil {
                SwiftUI.Button(role: .destructive) {
                    profileData = nil
                    profileFilename = ""
                    parsedProfile = nil
                } label: {
                    Text("Remove Selected Profile")
                        .font(.caption)
                }
            }

            switch pairMatchState {
            case .matched:
                Label("Pair Verified: Certificate matches this provisioning profile!", systemImage: "checkmark.seal.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.green)
            case .mismatched:
                Label("Mismatch: This provisioning profile does not list the selected .p12 certificate.", systemImage: "xmark.octagon.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.red)
            case .incomplete:
                EmptyView()
            }
        }
    }

    private var metadataAndOptionsSection: some View {
        Section(header: Text("3. Vault Tag & Activation")) {
            TextField("Custom Nickname (e.g. Paid Dev 2026)", text: $customAlias)
            TextField("Notes (optional)", text: $customNotes)
            TextField("Password Hint (optional, never store raw password)", text: $passwordHint)
            Toggle("Set as Active Signing Certificate", isOn: $setAsActiveCertificate)
        }
    }

    private var importActionSection: some View {
        Section {
            SwiftUI.Button {
                performImport()
            } label: {
                HStack {
                    Spacer()
                    Image(systemName: "square.and.arrow.down.fill")
                    Text(parsedProfile != nil ? "Import .p12 + Profile" : "Import .p12 Certificate")
                        .fontWeight(.bold)
                    Spacer()
                }
            }
            .disabled(p12Data == nil)
        }
    }

    @ViewBuilder
    private func validityPill(for status: CertValidityStatus) -> some View {
        let color: Color = {
            switch status {
            case .valid: return .green
            case .expiringSoon: return .orange
            case .expired: return .red
            case .unknown: return .gray
            }
        }()

        Text(status.label)
            .font(.caption.weight(.semibold))
            .foregroundColor(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.15))
            .cornerRadius(6)
    }

    private func handleFileSelection(_ result: Result<[URL], Error>) {
        let mode = activePicker
        activePicker = nil

        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }

            do {
                let data = try Data(contentsOf: url)
                if mode == .mobileprovision {
                    let profile = try ALTProvisioningProfile(data: data)
                    self.profileData = data
                    self.profileFilename = url.lastPathComponent
                    self.parsedProfile = profile
                } else {
                    self.p12Data = data
                    self.p12Filename = url.lastPathComponent
                    self.inspectionReport = nil
                    self.inspectionError = nil
                    // Attempt immediate inspection if unencrypted or password already typed
                    if let report = try? CrepuscoloCertificateVault.shared.inspectP12(data: data, password: p12Password) {
                        self.inspectionReport = report
                    }
                }
            } catch {
                self.inspectionError = "Failed to load \(url.lastPathComponent): \(error.localizedDescription)"
            }

        case .failure(let error):
            self.inspectionError = "File selection failed: \(error.localizedDescription)"
        }
    }

    private func verifyLoadedP12() {
        guard let data = p12Data else { return }
        do {
            let report = try CrepuscoloCertificateVault.shared.inspectP12(data: data, password: p12Password)
            self.inspectionReport = report
            self.inspectionError = nil
        } catch ALTCertificateError.decryptionFailed {
            self.inspectionReport = nil
            self.inspectionError = "Incorrect password or encrypted .p12 file. Enter the password and try again."
        } catch {
            self.inspectionReport = nil
            self.inspectionError = error.localizedDescription
        }
    }

    private func performImport() {
        guard let data = p12Data else { return }
        do {
            let report: P12InspectionReport
            if let existing = inspectionReport {
                report = existing
            } else {
                report = try CrepuscoloCertificateVault.shared.inspectP12(data: data, password: p12Password)
                self.inspectionReport = report
            }

            let cert = report.certificate
            CertificateManager.shared.saveCertificate(cert)

            if setAsActiveCertificate {
                try CertificateManager.shared.setActiveCertificate(cert)
            }

            let metadata = CrepuscoloCertMetadata(
                alias: customAlias.trimmingCharacters(in: .whitespacesAndNewlines),
                notes: customNotes.trimmingCharacters(in: .whitespacesAndNewlines),
                passwordHint: passwordHint.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            if !metadata.isEmpty {
                CrepuscoloCertificateVault.shared.saveMetadata(metadata, for: cert.serialNumber)
            }

            var summaryLines: [String] = [
                "Imported .p12 certificate: \(cert.name)"
            ]
            if setAsActiveCertificate {
                summaryLines.append("Set as active signing certificate.")
            }

            if let profData = profileData {
                let importedProfile = try ProfileManager.shared.importProfile(data: profData)
                summaryLines.append("Imported profile: \(importedProfile.name)")
            }

            self.importSucceeded = true
            self.resultAlertTitle = "Signing Kit Imported"
            self.resultAlertMessage = summaryLines.joined(separator: "\n")
            self.showResultAlert = true
        } catch ALTCertificateError.decryptionFailed {
            self.inspectionError = "Incorrect password for \(p12Filename)."
        } catch {
            self.importSucceeded = false
            self.resultAlertTitle = "Import Failed"
            self.resultAlertMessage = error.localizedDescription
            self.showResultAlert = true
        }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
}
