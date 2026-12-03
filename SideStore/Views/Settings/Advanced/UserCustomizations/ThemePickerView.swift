//
//  ThemePickerView.swift
//  SideStore
//
//  Created by Magesh K on 9/8/26.
//  Copyright © 2026 SideStore. All rights reserved.
//

import SwiftUI

private extension Color {
    static let settingsRowBackground = Color.white.opacity(0.15)
    static let settingsDivider = Color.white.opacity(0.15)
}

struct ThemePickerView: View {
    @ObservedObject private var themeManager = ThemeManager.shared
    @State private var selectedColor: Color = Color(uiColor: ThemeManager.shared.primaryColor)
    @State private var customHexInput: String = ThemeManager.shared.primaryColor.hexString
    @State private var hexErrorText: String? = nil

    private var appVersionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.7.0"
        return "v\(version) • Installed"
    }

    private var pillForegroundColor: Color {
        let uiColor = UIColor(selectedColor)
        let rgb = uiColor.rgbComponents
        let luminance = (0.299 * Double(rgb.r) + 0.587 * Double(rgb.g) + 0.114 * Double(rgb.b)) / 255.0
        return luminance > 0.65 ? .black : .white
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Section 1: LIVE INTERFACE PREVIEW
                previewSection

                // Section 2: APPEARANCE & OLED BLACK
                appearanceSection

                // Section 3: FULL SPECTRUM COLOR WHEEL & HEX INPUT
                #if !os(tvOS)
                colorWheelSection
                #endif

                // Section 4: PRESET THEME PALETTES
                presetsSection

                // Section 5: PRECISE COLOR METRICS
                metricsSection

                // Section 6: RESET BUTTON
                resetButtonSection
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 32)
        }
        .background(Color(uiColor: .settingsBackground).ignoresSafeArea())
        .navigationTitle("Theme Manager")
        #if !os(tvOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onAppear {
            selectedColor = Color(uiColor: themeManager.primaryColor)
            customHexInput = themeManager.primaryColor.hexString
        }
    }

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("LIVE INTERFACE PREVIEW")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.6))
                .padding(.horizontal, 16)
            
            VStack(spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Crepuscolo")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.white)
                        Text(appVersionText)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(Color.white.opacity(0.6))
                    }
                    Spacer()
                    
                    // Mock Pill Button
                    Text("7 DAYS")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(pillForegroundColor)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(selectedColor)
                        .cornerRadius(16)
                }
                
                // Mock Progress Bar
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.white.opacity(0.2))
                        RoundedRectangle(cornerRadius: 4)
                            .fill(selectedColor)
                            .frame(width: geo.size.width * 0.7)
                    }
                }
                .frame(height: 6)
                
                HStack {
                    Text("Active Theme Accent")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Color.white.opacity(0.7))
                    Spacer()
                    Circle()
                        .fill(selectedColor)
                        .frame(width: 14, height: 14)
                }
            }
            .padding(16)
            .background(Color.settingsRowBackground)
            .cornerRadius(14)
        }
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("CREPUSCOLO DISPLAY")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.6))
                .padding(.horizontal, 16)

            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Appearance Mode")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)

                    Picker("Appearance Mode", selection: $themeManager.appearanceMode) {
                        ForEach(AppAppearanceMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                Rectangle()
                    .fill(Color.settingsDivider)
                    .frame(height: 0.5)
                    .padding(.horizontal, 16)

                Toggle(isOn: $themeManager.isOLEDBlackEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("OLED Pure Black")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                        Text("Use true #000000 black backgrounds in Settings & Crepuscolo panels")
                            .font(.system(size: 12))
                            .foregroundColor(Color.white.opacity(0.6))
                    }
                }
                .tint(selectedColor)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color.settingsRowBackground)
            .cornerRadius(14)
        }
    }

    #if !os(tvOS)
    private var colorWheelSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("COLOR SELECTION & HEX")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.6))
                .padding(.horizontal, 16)

            VStack(spacing: 0) {
                HStack {
                    Text("Full Spectrum Color Wheel")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    ColorPicker("", selection: $selectedColor, supportsOpacity: false)
                        .labelsHidden()
                        .onChange(of: selectedColor) { newColor in
                            let uiColor = UIColor(newColor)
                            themeManager.primaryColor = uiColor
                            customHexInput = uiColor.hexString
                            hexErrorText = nil
                        }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                Rectangle()
                    .fill(Color.settingsDivider)
                    .frame(height: 0.5)
                    .padding(.horizontal, 16)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        TextField("#6E6E73", text: $customHexInput)
                            .font(.system(size: 15, weight: .semibold, design: .monospaced))
                            .foregroundColor(.white)
                            .autocapitalization(.allCharacters)
                            .disableAutocorrection(true)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(Color.black.opacity(0.25))
                            .cornerRadius(8)

                        SwiftUI.Button("Apply") {
                            applyCustomHex()
                        }
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(pillForegroundColor)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(selectedColor)
                        .cornerRadius(8)
                    }

                    if let hexErrorText = hexErrorText {
                        Text(hexErrorText)
                            .font(.system(size: 12))
                            .foregroundColor(.red)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color.settingsRowBackground)
            .cornerRadius(14)
        }
    }
    #endif

    private var presetsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("PRESET THEMES")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.6))
                .padding(.horizontal, 16)

            VStack(spacing: 0) {
                let presets = ThemePreset.presets
                ForEach(0..<presets.count, id: \.self) { index in
                    let preset = presets[index]
                    presetRow(preset: preset, isLast: index == presets.count - 1)
                }
            }
            .background(Color.settingsRowBackground)
            .cornerRadius(14)
        }
    }

    private func presetRow(preset: ThemePreset, isLast: Bool) -> some View {
        VStack(spacing: 0) {
            SwiftUI.Button(action: {
                let uiColor = preset.color
                selectedColor = Color(uiColor: uiColor)
                themeManager.primaryColor = uiColor
                customHexInput = preset.hex
                hexErrorText = nil
            }) {
                HStack {
                    Circle()
                        .fill(Color(uiColor: preset.color))
                        .frame(width: 24, height: 24)
                        .overlay(
                            Circle()
                                .stroke(Color.white.opacity(0.3), lineWidth: 1)
                        )

                    Text(preset.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.leading, 8)

                    Spacer()

                    Text(preset.hex)
                        .font(.system(size: 14, design: .monospaced))
                        .foregroundColor(Color.white.opacity(0.6))

                    if isPresetSelected(preset) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.leading, 8)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }

            if !isLast {
                Rectangle()
                    .fill(Color.settingsDivider)
                    .frame(height: 0.5)
                    .padding(.horizontal, 16)
            }
        }
    }

    private var metricsSection: some View {
        let uiColor = UIColor(selectedColor)
        let rgb = uiColor.rgbComponents
        let hsl = uiColor.hslComponents

        return VStack(alignment: .leading, spacing: 8) {
            Text("PRECISE COLOR METRICS")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.6))
                .padding(.horizontal, 16)

            VStack(spacing: 0) {
                metricRow(label: "HEX Code", value: uiColor.hexString)
                Rectangle().fill(Color.settingsDivider).frame(height: 0.5).padding(.horizontal, 16)
                metricRow(label: "RGB Format", value: "R: \(rgb.r)  G: \(rgb.g)  B: \(rgb.b)")
                Rectangle().fill(Color.settingsDivider).frame(height: 0.5).padding(.horizontal, 16)
                metricRow(label: "HSL Format", value: "H: \(hsl.h)°  S: \(hsl.s)%  L: \(hsl.l)%")
            }
            .background(Color.settingsRowBackground)
            .cornerRadius(14)
        }
    }

    private var resetButtonSection: some View {
        SwiftUI.Button(action: {
            themeManager.resetToDefault()
            selectedColor = Color(uiColor: themeManager.primaryColor)
            customHexInput = themeManager.primaryColor.hexString
            hexErrorText = nil
        }) {
            HStack {
                Spacer()
                Text("Reset to Crepuscolo Noir")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.red)
                Spacer()
            }
            .padding(.vertical, 14)
            .background(Color.settingsRowBackground)
            .cornerRadius(14)
        }
    }

    private func applyCustomHex() {
        let trimmed = customHexInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let color = UIColor(hex: trimmed) else {
            hexErrorText = "Enter a valid 6-digit HEX color (e.g. #6E6E73)."
            return
        }
        hexErrorText = nil
        selectedColor = Color(uiColor: color)
        themeManager.primaryColor = color
        customHexInput = color.hexString
    }

    private func isPresetSelected(_ preset: ThemePreset) -> Bool {
        return themeManager.primaryColor.hexString.uppercased() == preset.hex.uppercased()
    }

    private func metricRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(Color.white.opacity(0.8))
            Spacer()
            Text(value)
                .font(.system(size: 15, weight: .semibold, design: .monospaced))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
