//
//  ActiveCertSectionView.swift
//  SideStore
//
//  Created by Magesh K on 2026-07-03.
//  Copyright © 2026 SideStore. All rights reserved.
//

import SwiftUI
import SideSign

struct ActiveCertSectionView: View {
    @ObservedObject var viewModel: CertificatesViewModel
    @Binding var hasCopiedActiveSerial: Bool
    var onDeactivate: () -> Void
    var onExportP12: (() -> Void)? = nil
    
    var body: some View {
        Section("Active Local Certificate") {
            if let activeSerial = viewModel.activeSerialNumber {
                let activeX509 = CertificateManager.shared.activeCertificate?.certificate.x509
                let alias = CrepuscoloCertificateVault.shared.metadata(for: activeSerial).alias.trimmingCharacters(in: .whitespacesAndNewlines)
                let validity = activeX509.map { CrepuscoloCertificateVault.shared.validityStatus(for: $0) } ?? .unknown
                let matchedProfilesCount = activeX509.map { CrepuscoloCertificateVault.shared.matchingProfiles(for: $0).count } ?? 0

                HStack {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundColor(validity.isExpired ? .red : .green)
                        .font(.title2)
                    
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(alias.isEmpty ? "Active Signing Certificate" : alias).font(.headline)
                            
                            #if !os(tvOS)
                            SwiftUI.Button {
                                UIPasteboard.general.string = activeSerial
                                UINotificationFeedbackGenerator().notificationOccurred(.success)
                                hasCopiedActiveSerial = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { hasCopiedActiveSerial = false }
                            } label: {
                                Image(systemName: hasCopiedActiveSerial ? "checkmark" : "doc.on.doc")
                                    .font(.system(size: 13))
                                    .foregroundColor(hasCopiedActiveSerial ? .green : .secondary)
                            }
                            .buttonStyle(.plain)
                            #endif
                        }
                        
                        let displaySerial = viewModel.displayActiveSerial(activeSerial)
                        (
                            Text("SN: ").font(.footnote)
                            + Text(displaySerial).font(.system(size: 13, design: .monospaced))
                        )
                        .foregroundColor(.secondary)
                        #if !os(tvOS)
                        .onTapGesture {
                            let key = "active_" + activeSerial
                            if viewModel.revealedSerials.contains(key) { viewModel.revealedSerials.remove(key) }
                            else { viewModel.revealedSerials.insert(key) }
                        }
                        #endif

                        HStack(spacing: 6) {
                            if validity != .unknown {
                                let badgeColor: Color = {
                                    switch validity {
                                    case .valid: return .green
                                    case .expiringSoon: return .orange
                                    case .expired: return .red
                                    case .unknown: return .gray
                                    }
                                }()
                                Text(validity.label)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundColor(badgeColor)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(badgeColor.opacity(0.15))
                                    .cornerRadius(5)
                            }

                            if matchedProfilesCount > 0 {
                                Text("\(matchedProfilesCount) profile\(matchedProfilesCount == 1 ? "" : "s")")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundColor(.secondary)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.secondary.opacity(0.15))
                                    .cornerRadius(5)
                            }
                        }
                        .padding(.top, 2)
                        
                        if viewModel.isActiveCertThirdParty {
                            HStack(spacing: 4) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.orange)
                                    .font(.footnote)
                                Text("Custom third-party certificate (different team)")
                                    .font(.caption)
                                    .foregroundColor(.orange)
                            }
                            .padding(.top, 2)
                        }
                    }
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
                .contextMenu {
                    let key      = "active_" + activeSerial
                    let isMasked = viewModel.isActiveSerialMasked(activeSerial)
                    SwiftUI.Button {
                        if viewModel.revealedSerials.contains(key) { viewModel.revealedSerials.remove(key) }
                        else { viewModel.revealedSerials.insert(key) }
                    } label: {
                        Label(isMasked ? "Reveal Details" : "Hide Details",
                              systemImage: isMasked ? "eye" : "eye.slash")
                    }
                    #if !os(tvOS)
                    SwiftUI.Button { UIPasteboard.general.string = activeSerial } label: {
                        Label("Copy S/N", systemImage: "doc.on.doc")
                    }
                    #endif
                    if let onExportP12 = onExportP12 {
                        SwiftUI.Button { onExportP12() } label: {
                            Label("Export Active .p12", systemImage: "square.and.arrow.up")
                        }
                    }
                }
                
                HStack(spacing: 16) {
                    Image(systemName: "checkmark.seal.fill").font(.title2).opacity(0)
                    if let onExportP12 = onExportP12 {
                        SwiftUI.Button { onExportP12() } label: {
                            Label("Export .p12", systemImage: "square.and.arrow.up")
                                .font(.subheadline.weight(.medium))
                        }
                        .buttonStyle(.plain)
                        .foregroundColor(.accentColor)
                    }
                    Spacer()
                    SwiftUI.Button(role: .destructive) { onDeactivate() } label: {
                        Text("Deactivate Locally").fontWeight(.medium)
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.red)
                }
            } else {
                Text(viewModel.team == nil
                     ? "No active local certificate found. Import a .p12 file to sign your apps."
                     : "No active local certificate found. Create a new certificate or import a .p12 file to sign your apps.")
                    .foregroundColor(.secondary)
                    .font(.subheadline)
            }
        }
    }
}
