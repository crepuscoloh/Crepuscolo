//
//  CrepuscoloToolsView.swift
//  Crepuscolo (fork of SideStore)
//
//  Copyright © 2026 Crepuscolo / SideStore contributors. Licensed under AGPLv3.
//

import SwiftUI
import SideSign

private extension Color {
    static let crepuscoloCardBackground = Color.white.opacity(0.12)
    static let crepuscoloDivider = Color.white.opacity(0.14)
}

struct CrepuscoloToolsView: View {
    weak var presentingViewController: UIViewController? = nil

    @ObservedObject private var themeManager = ThemeManager.shared
    @ObservedObject private var appLockManager = AppLockManager.shared

    @State private var activeCertName: String = "None"
    @State private var activeCertSerial: String = ""
    @State private var activeCertStatus: CertValidityStatus = .unknown
    @State private var localSignableCount: Int = 0
    @State private var totalLocalCertCount: Int = 0
    @State private var readyProfileCount: Int = 0
    @State private var totalProfileCount: Int = 0

    @State private var quickSourceURLText: String = ""
    @State private var showP12KitSheet: Bool = false
    @State private var showCleanupConfirm: Bool = false
    @State private var alertTitle: String = ""
    @State private var alertMessage: String = ""
    @State private var showAlert: Bool = false

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.7.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        return build.isEmpty ? "v\(version)" : "v\(version) (\(build))"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                headerBanner
                signingVaultSummarySection
                quickActionsSection
                quickSourceSection
                securityAndDisplaySection
                maintenanceSection
                creditsSection
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 32)
        }
        .background(Color(uiColor: .settingsBackground).ignoresSafeArea())
        .navigationTitle("Crepuscolo Hub")
        #if !os(tvOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onAppear {
            refreshStats()
        }
        .sheet(isPresented: $showP12KitSheet) {
            CrepuscoloP12KitView {
                refreshStats()
            }
        }
        .alert("Clean Up Expired Items", isPresented: $showCleanupConfirm) {
            SwiftUI.Button("Clean Up", role: .destructive) {
                let result = CrepuscoloCertificateVault.shared.cleanupExpiredLocalItems()
                refreshStats()
                alertTitle = "Cleanup Complete"
                alertMessage = "Removed \(result.removedCerts) expired local certificate(s) and \(result.removedProfiles) expired provisioning profile(s)."
                showAlert = true
            }
            SwiftUI.Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes expired local certificates (never your currently active certificate) and expired .mobileprovision profiles.")
        }
        .alert(alertTitle, isPresented: $showAlert) {
            SwiftUI.Button("OK", role: .cancel) {}
        } message: {
            Text(alertMessage)
        }
    }

    private var headerBanner: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color.white.opacity(0.14))
                    .frame(width: 54, height: 54)
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 26))
                    .foregroundColor(Color(white: 0.88))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Crepuscolo")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.white)
                Text("\(appVersion) • Monochrome Edition")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.65))
            }
            Spacer()
        }
        .padding(16)
        .background(Color.crepuscoloCardBackground)
        .cornerRadius(14)
    }

    private var signingVaultSummarySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("SIGNING VAULT OVERVIEW")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.6))
                .padding(.horizontal, 16)

            VStack(spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Active .p12 Certificate")
                            .font(.caption)
                            .foregroundColor(Color.white.opacity(0.6))
                        Text(activeCertName)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                        if !activeCertSerial.isEmpty {
                            Text("SN: \(activeCertSerial)")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(Color.white.opacity(0.55))
                        }
                    }
                    Spacer()
                    statusBadge(activeCertStatus)
                }

                Rectangle()
                    .fill(Color.crepuscoloDivider)
                    .frame(height: 0.5)

                HStack {
                    statColumn(title: "Signable .p12", value: "\(localSignableCount)")
                    Spacer()
                    statColumn(title: "Cached Certs", value: "\(totalLocalCertCount)")
                    Spacer()
                    statColumn(title: "Ready Profiles", value: "\(readyProfileCount)/\(totalProfileCount)")
                }
            }
            .padding(16)
            .background(Color.crepuscoloCardBackground)
            .cornerRadius(14)
        }
    }

    private var quickActionsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(".P12 & SIGNING TOOLS")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.6))
                .padding(.horizontal, 16)

            VStack(spacing: 0) {
                SwiftUI.Button {
                    showP12KitSheet = true
                } label: {
                    actionRowContent(
                        icon: "doc.badge.gearshape.fill",
                        title: "Import & Verify .p12 Signing Kit",
                        subtitle: "Test password, pair .mobileprovision & activate"
                    )
                }

                rowDivider

                NavigationLink(destination: CertificatesView(presentingViewController: presentingViewController)) {
                    actionRowContent(
                        icon: "key.fill",
                        title: "Certificate Manager",
                        subtitle: "Import, export .p12, add aliases & manage keys"
                    )
                }

                rowDivider

                NavigationLink(destination: ProfileManagementView(presentingViewController: presentingViewController)) {
                    actionRowContent(
                        icon: "doc.text.magnifyingglass",
                        title: "Provisioning Profiles",
                        subtitle: "Inspect & assign .mobileprovision files"
                    )
                }
            }
            .background(Color.crepuscoloCardBackground)
            .cornerRadius(14)
        }
    }

    private var quickSourceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("QUICK SOURCE IMPORTER")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.6))
                .padding(.horizontal, 16)

            VStack(alignment: .leading, spacing: 10) {
                TextField("https://example.com/apps.json", text: $quickSourceURLText)
                    .font(.system(size: 14, design: .monospaced))
                    .foregroundColor(.white)
                    #if !os(tvOS)
                    .autocapitalization(.none)
                    .keyboardType(.URL)
                    #endif
                    .disableAutocorrection(true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color.black.opacity(0.28))
                    .cornerRadius(10)

                SwiftUI.Button {
                    importQuickSource()
                } label: {
                    HStack {
                        Spacer()
                        Image(systemName: "plus.circle.fill")
                        Text("Add Source to Crepuscolo")
                            .fontWeight(.semibold)
                        Spacer()
                    }
                    .foregroundColor(.white)
                    .padding(.vertical, 10)
                    .background(Color.white.opacity(0.18))
                    .cornerRadius(10)
                }
                .disabled(quickSourceURLText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(16)
            .background(Color.crepuscoloCardBackground)
            .cornerRadius(14)
        }
    }

    private var securityAndDisplaySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("SECURITY & APPEARANCE")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.6))
                .padding(.horizontal, 16)

            VStack(spacing: 0) {
                #if !os(tvOS)
                Toggle(isOn: $appLockManager.isEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("App Lock (\(appLockManager.biometryDisplayName))")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                        Text("Require authentication when reopening Crepuscolo")
                            .font(.system(size: 12))
                            .foregroundColor(Color.white.opacity(0.6))
                    }
                }
                .disabled(!appLockManager.isDeviceAuthAvailable)
                .tint(Color(uiColor: themeManager.primaryColor))
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                rowDivider
                #endif

                NavigationLink(destination: ThemePickerView()) {
                    actionRowContent(
                        icon: "paintpalette.fill",
                        title: "Noir Theme & OLED Display",
                        subtitle: "Appearance: \(themeManager.appearanceMode.rawValue) • OLED: \(themeManager.isOLEDBlackEnabled ? "On" : "Off")"
                    )
                }
            }
            .background(Color.crepuscoloCardBackground)
            .cornerRadius(14)
        }
    }

    private var maintenanceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("VAULT MAINTENANCE")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.6))
                .padding(.horizontal, 16)

            SwiftUI.Button {
                showCleanupConfirm = true
            } label: {
                HStack {
                    Image(systemName: "trash.slash.fill")
                        .foregroundColor(.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Clean Up Expired Certs & Profiles")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                        Text("Safely remove expired local signing artifacts")
                            .font(.system(size: 12))
                            .foregroundColor(Color.white.opacity(0.6))
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
            }
            .background(Color.crepuscoloCardBackground)
            .cornerRadius(14)
        }
    }

    private var creditsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("CREDITS & LICENSE")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.6))
                .padding(.horizontal, 16)

            VStack(alignment: .leading, spacing: 6) {
                Text("Crepuscolo is an independent fork based on SideStore and AltStore (by Riley Testut and contributors), licensed under AGPLv3.")
                    .font(.system(size: 13))
                    .foregroundColor(Color.white.opacity(0.72))
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.crepuscoloCardBackground)
            .cornerRadius(14)
        }
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(Color.crepuscoloDivider)
            .frame(height: 0.5)
            .padding(.horizontal, 16)
    }

    private func actionRowContent(icon: String, title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundColor(Color(white: 0.85))
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(Color.white.opacity(0.6))
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.4))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }

    private func statColumn(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption)
                .foregroundColor(Color.white.opacity(0.6))
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)
        }
    }

    @ViewBuilder
    private func statusBadge(_ status: CertValidityStatus) -> some View {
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
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(color.opacity(0.18))
            .cornerRadius(8)
    }

    private func refreshStats() {
        let certManager = CertificateManager.shared
        let profileManager = ProfileManager.shared

        if let active = certManager.activeCertificate?.certificate {
            activeCertName = CrepuscoloCertificateVault.shared.displayTitle(for: active.x509)
            activeCertSerial = active.serialNumber
            activeCertStatus = CrepuscoloCertificateVault.shared.validityStatus(for: active.data, fallbackExpiry: active.x509.expiryDate)
        } else {
            activeCertName = "No Active Certificate"
            activeCertSerial = ""
            activeCertStatus = .unknown
        }

        localSignableCount = certManager.getAllLocalCertificates().count
        totalLocalCertCount = certManager.getAllLocalX509Certificates().count

        let profiles = profileManager.getAllLocalProfiles()
        totalProfileCount = profiles.count
        readyProfileCount = profiles.filter { profileManager.isProfileReadyToSign($0) }.count
    }

    private func importQuickSource() {
        let trimmed = quickSourceURLText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased() else {
            alertTitle = "Invalid URL"
            alertMessage = "Please enter a valid http(s), crepuscolo://, or sidestore:// source URL."
            showAlert = true
            return
        }

        if scheme == "crepuscolo" || scheme == "sidestore" {
            URLHandler.shared.handle(url)
            quickSourceURLText = ""
            return
        }

        guard scheme == "http" || scheme == "https" else {
            alertTitle = "Unsupported URL Scheme"
            alertMessage = "Source URLs must begin with https://, http://, crepuscolo://, or sidestore://."
            showAlert = true
            return
        }

        NotificationCenter.default.post(
            name: AppDelegate.addSourceDeepLinkNotification,
            object: nil,
            userInfo: [AppDelegate.addSourceDeepLinkURLKey: url]
        )
        quickSourceURLText = ""
    }
}
