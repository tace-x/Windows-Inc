import SwiftUI
import DoomCore

@MainActor
public struct DoomSettingsView: View {
    @Bindable public var model: MainWindowModel
    public let onOpenPrivacyNotice: () -> Void

    public init(
        model: MainWindowModel,
        onOpenPrivacyNotice: @escaping () -> Void
    ) {
        self.model = model
        self.onOpenPrivacyNotice = onOpenPrivacyNotice
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            CyberSectionHeader(
                tag: "// SYS.SETTINGS",
                title: "SYSTEM SETTINGS & PREFERENCES",
                subtitle: "Configure global hotkeys, window geometry persistence, visual themes, and privacy safeguards."
            )

            // 1. Appearance Section
            appearanceCard

            // 2. General & Workspace Section
            generalWorkspaceCard

            // 3. Smart Paste Mode
            smartPasteCard

            // 4. OCR Display Selection (shown when multiple displays are connected)
            if model.availableOCRDisplays.count > 1 {
                ocrDisplaySelectionCard
            }

            // 5. Global Keyboard Shortcuts
            shortcutsCard

            // 4. Privacy & Display Exclusion
            privacyCard

            // 5. About DOOM
            aboutCard
        }
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            VStack(alignment: .leading, spacing: 4) {
                Text("FLOATING ASSISTANT PANEL THEME")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                Text("Select the visual appearance of the floating \(BrandIdentity.appName) assistant panel. The main application permanently retains its carbon-black control center design.")
                    .font(.system(size: 11))
                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
            }

            HStack(spacing: DoomTheme.Spacing.m) {
                // Dark Theme Card
                themeSelectionCard(
                    theme: .dark,
                    title: "Dark Carbon & Emerald",
                    subtitle: "Deep carbon-black canvas, graphite surfaces & vibrant emerald accents.",
                    isSelected: model.panelTheme == .dark
                )

                // Light Theme Card
                themeSelectionCard(
                    theme: .light,
                    title: "Light High-Contrast",
                    subtitle: "Crisp white canvas, high-contrast typography & refined emerald accents.",
                    isSelected: model.panelTheme == .light
                )
            }
        }
        .padding(DoomTheme.Spacing.m)
        .carbonCard(cornerRadius: 10)
    }

    private func themeSelectionCard(
        theme: AppTheme,
        title: String,
        subtitle: String,
        isSelected: Bool
    ) -> some View {
        Button(action: {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                model.setPanelTheme(theme)
            }
        }) {
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                HStack {
                    Image(systemName: theme == .dark ? "moon.stars.fill" : "sun.max.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(isSelected ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.mutedText)

                    Text(title)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                    Spacer()

                    if isSelected {
                        Circle()
                            .fill(DoomCarbonEmeraldTheme.primaryEmerald)
                            .frame(width: 8, height: 8)
                            .shadow(color: DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.8), radius: 4)
                    }
                }

                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    .lineLimit(2)
            }
            .padding(DoomTheme.Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                theme == .dark
                    ? DoomCarbonEmeraldTheme.cardSurface
                    : Color(red: 0.95, green: 0.96, blue: 0.98)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(
                        isSelected
                            ? DoomCarbonEmeraldTheme.primaryEmerald
                            : DoomCarbonEmeraldTheme.border,
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
            .shadow(
                color: isSelected ? DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.15) : Color.clear,
                radius: 6
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Select \(title)")
    }

    private var generalWorkspaceCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            Text("WORKSPACE & WINDOW BEHAVIOR")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

            VStack(spacing: DoomTheme.Spacing.s) {
                Toggle(isOn: Binding(
                    get: { model.restorePanelLayout },
                    set: { model.setRestorePanelLayout($0) }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Restore Window Geometry")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        Text("Remember floating panel position, size, and opacity across launches.")
                            .font(.system(size: 11))
                            .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    }
                }
                .toggleStyle(.switch)
                .tint(DoomCarbonEmeraldTheme.primaryEmerald)

                Divider().background(DoomCarbonEmeraldTheme.border)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Reset Floating Panel Geometry")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        Text("Revert floating panel to default top-right screen coordinates and dimensions.")
                            .font(.system(size: 11))
                            .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    }

                    Spacer()

                    CyberButton(
                        title: "RESET WINDOW FRAME",
                        icon: "arrow.counterclockwise",
                        style: .secondary
                    ) {
                        model.resetLayout()
                    }
                }

                Divider().background(DoomCarbonEmeraldTheme.border)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Startup Sequence Animation")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        Text("Replay the cybernetic neural core initialization sequence.")
                            .font(.system(size: 11))
                            .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    }

                    Spacer()

                    CyberButton(
                        title: "REPLAY STARTUP",
                        icon: "play.circle.fill",
                        style: .primary
                    ) {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            model.isStartupSequenceActive = true
                        }
                    }
                }
            }
        }
        .padding(DoomTheme.Spacing.m)
        .carbonCard(cornerRadius: 10)
    }

    private var smartPasteCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            VStack(alignment: .leading, spacing: 4) {
                Text("SMART PASTE MODE")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                Text("Choose how Command + V prepares clipboard content inside \(BrandIdentity.appName) without changing your global shortcuts.")
                    .font(.system(size: 11))
                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
            }

            VStack(spacing: DoomTheme.Spacing.xs) {
                ForEach(SmartPasteMode.allCases) { mode in
                    let isSelected = model.smartPasteMode == mode
                    Button(action: {
                        model.setSmartPasteMode(mode)
                    }) {
                        HStack(spacing: DoomTheme.Spacing.s) {
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 13))
                                .foregroundStyle(isSelected ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.mutedText)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(mode.displayName)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                                Text(mode.summary)
                                    .font(.system(size: 11))
                                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                            }

                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(
                            isSelected
                                ? DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.10)
                                : DoomCarbonEmeraldTheme.elevatedSurface
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(
                                    isSelected ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.border,
                                    lineWidth: isSelected ? 1.25 : 1
                                )
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Select Smart Paste mode \(mode.displayName)")
                }
            }
        }
        .padding(DoomTheme.Spacing.m)
        .carbonCard(cornerRadius: 10)
    }

    private var ocrDisplaySelectionCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            VStack(alignment: .leading, spacing: 4) {
                Text("OCR CAPTURE DISPLAY")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                Text("Choose which display Control + M captures when multiple monitors are connected.")
                    .font(.system(size: 11))
                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
            }

            VStack(spacing: DoomTheme.Spacing.xs) {
                ocrDisplayOptionRow(
                    title: "Active Display (Follow Cursor)",
                    subtitle: "Automatically captures the display currently containing your mouse pointer.",
                    isSelected: model.preferredOCRDisplayID == nil
                ) {
                    model.setPreferredOCRDisplay(nil)
                }

                ForEach(model.availableOCRDisplays) { display in
                    ocrDisplayOptionRow(
                        title: display.name,
                        subtitle: display.displaySummary,
                        isSelected: model.preferredOCRDisplayID == display.displayID
                    ) {
                        model.setPreferredOCRDisplay(display.displayID)
                    }
                }
            }
        }
        .padding(DoomTheme.Spacing.m)
        .carbonCard(cornerRadius: 10)
    }

    private func ocrDisplayOptionRow(
        title: String,
        subtitle: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: DoomTheme.Spacing.s) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 13))
                    .foregroundStyle(isSelected ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.mutedText)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                }

                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                isSelected
                    ? DoomCarbonEmeraldTheme.primaryEmerald.opacity(0.10)
                    : DoomCarbonEmeraldTheme.elevatedSurface
            )
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(
                        isSelected ? DoomCarbonEmeraldTheme.primaryEmerald : DoomCarbonEmeraldTheme.border,
                        lineWidth: isSelected ? 1.25 : 1
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private var shortcutsCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            Text("GLOBAL KEYBOARD SHORTCUTS")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

            VStack(spacing: DoomTheme.Spacing.s) {
                shortcutRow(
                    title: "Smart Copy to Clipboard",
                    shortcut: "⌘ C",
                    description: "Copies accessible selected text (up to 20,000 chars, multiline & Unicode) with formatting when exposed."
                )

                Divider().background(DoomCarbonEmeraldTheme.border)

                shortcutRow(
                    title: "Smart Paste",
                    shortcut: "⌘ V",
                    description: "Pastes using the active Smart Paste mode (\(model.smartPasteMode.displayName)) without altering focus or external apps."
                )

                Divider().background(DoomCarbonEmeraldTheme.border)

                shortcutRow(
                    title: "Toggle Floating Assistant Panel",
                    shortcut: "⌃ ⇧ B",
                    description: "Instantly display or dismiss the native floating \(BrandIdentity.appName) workspace."
                )

                Divider().background(DoomCarbonEmeraldTheme.border)

                shortcutRow(
                    title: "Full-Screen OCR to Clipboard",
                    shortcut: "⌃ M",
                    description: "Capture the selected display via Vision OCR and copy extracted text directly to the system clipboard."
                )

                Divider().background(DoomCarbonEmeraldTheme.border)

                shortcutRow(
                    title: "Toggle AUTO Typing",
                    shortcut: "⌃ X",
                    description: "Starts, pauses, resumes from the exact position, or restarts AUTO typing globally (even when the panel is hidden)."
                )

                Divider().background(DoomCarbonEmeraldTheme.border)

                shortcutRow(
                    title: "\(BrandIdentity.appName) AI Selection Chord",
                    shortcut: "fn + ⌃ + ⌥",
                    description: "Acquires selected text in the active app and queries your selected AI provider."
                )
            }
        }
        .padding(DoomTheme.Spacing.m)
        .carbonCard(cornerRadius: 10)
    }

    private func shortcutRow(title: String, shortcut: String, description: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                Text(description)
                    .font(.system(size: 11))
                    .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
            }

            Spacer()

            Text(shortcut)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(DoomCarbonEmeraldTheme.elevatedSurface)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(DoomCarbonEmeraldTheme.border, lineWidth: 1)
                )
        }
    }

    private var privacyCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            Text("DISPLAY PRIVACY & SHARING EXCLUSION")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

            VStack(spacing: DoomTheme.Spacing.s) {
                // 1. Window Sharing Protection (Privacy Mode) Toggle
                Toggle(isOn: Binding(
                    get: { model.isPrivacyModeEnabled },
                    set: { model.setPrivacyMode($0) }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Window Sharing Protection (Privacy Mode)")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        Text("Excludes floating assistant overlay from screen shares, QuickTime, and display capture streams (via window exclusion mode .none).")
                            .font(.system(size: 11))
                            .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    }
                }
                .toggleStyle(.switch)
                .tint(DoomCarbonEmeraldTheme.primaryEmerald)

                Divider().background(DoomCarbonEmeraldTheme.border)

                // 2. Hide Overlay Locally While Sharing Fallback Toggle
                Toggle(isOn: Binding(
                    get: { model.privacyState.hideLocallyFallbackEnabled },
                    set: { model.setHideLocallyFallback($0) }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Hide Overlay Locally While Sharing")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        Text("Automatically hides the overlay from your local display when active screen recording is detected as an extra precaution.")
                            .font(.system(size: 11))
                            .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    }
                }
                .toggleStyle(.switch)
                .tint(DoomCarbonEmeraldTheme.primaryEmerald)

                Divider().background(DoomCarbonEmeraldTheme.border)

                // 3. Self-Test & Verification Row
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Display Exclusion Verification")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        if let testResult = model.privacyState.selfTestResult {
                            switch testResult {
                            case .passed(let api, _):
                                HStack(spacing: 4) {
                                    Circle().fill(DoomCarbonEmeraldTheme.primaryEmerald).frame(width: 6, height: 6)
                                    Text("Self-test passed via \(api). Exclusion active.")
                                        .font(.system(size: 11))
                                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)
                                }
                            case .failed(let api, _):
                                HStack(spacing: 4) {
                                    Circle().fill(DoomCarbonEmeraldTheme.error).frame(width: 6, height: 6)
                                    Text("Self-test failed via \(api). Check macOS permissions.")
                                        .font(.system(size: 11))
                                        .foregroundStyle(DoomCarbonEmeraldTheme.error)
                                }
                            }
                        } else {
                            Text("Run a local capture test to verify whether the overlay is excluded.")
                                .font(.system(size: 11))
                                .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                        }
                    }

                    Spacer()

                    CyberButton(
                        title: model.isSelfTesting ? "RUNNING TEST…" : "TEST EXCLUSION",
                        icon: model.isSelfTesting ? "hourglass" : "shield.lefthalf.filled",
                        style: .secondary
                    ) {
                        Task {
                            await model.runSelfTest()
                        }
                    }
                    .disabled(model.isSelfTesting)
                }

                Divider().background(DoomCarbonEmeraldTheme.border)

                // 4. Privacy Notice & Architecture
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Privacy Notice & Architecture")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)
                        Text("Review how \(BrandIdentity.appName) handles your text selections, API calls, and local memory security.")
                            .font(.system(size: 11))
                            .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                    }

                    Spacer()

                    CyberButton(
                        title: "REVIEW PRIVACY NOTICE…",
                        icon: "shield.fill",
                        style: .secondary
                    ) {
                        onOpenPrivacyNotice()
                    }
                }
            }
        }
        .padding(DoomTheme.Spacing.m)
        .carbonCard(cornerRadius: 10)
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            Text("ABOUT \(BrandIdentity.appName.uppercased())")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

            HStack(spacing: DoomTheme.Spacing.l) {
                DoomLogoView(size: 64, showGlow: true, glowColor: DoomCarbonEmeraldTheme.primaryEmerald)

                VStack(alignment: .leading, spacing: 4) {
                    Text(DoomBrand.name)
                        .font(.system(size: 18, weight: .heavy, design: .monospaced))
                        .tracking(3.0)
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryText)

                    Text(DoomBrand.tagline)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.primaryEmerald)

                    Text(model.versionText)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)

                    Text("Bundle ID: \(model.bundleIdentifierText)")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)

                    Text(DoomBrand.shortDescription)
                        .font(.system(size: 11))
                        .foregroundStyle(DoomCarbonEmeraldTheme.secondaryText)
                        .padding(.top, 2)

                    Text(DoomBrand.copyright)
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(DoomCarbonEmeraldTheme.mutedText)
                }

                Spacer()
            }
        }
        .padding(DoomTheme.Spacing.m)
        .carbonCard(cornerRadius: 10)
    }
}
