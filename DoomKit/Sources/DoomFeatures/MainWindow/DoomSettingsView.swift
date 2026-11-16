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

            // 3. Global Keyboard Shortcuts
            shortcutsCard

            // 4. Privacy & Display Exclusion
            privacyCard

            // 5. About DOOM
            aboutCard
        }
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            Text("APPEARANCE & THEME")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomCyberTheme.electricCyan)

            HStack(spacing: DoomTheme.Spacing.m) {
                // Dark Theme Card
                themeSelectionCard(
                    theme: .dark,
                    title: "Dark Cyber Mode",
                    subtitle: "Midnight black canvas, holographic cyan accents & silver typography.",
                    isSelected: model.appTheme == .dark
                )

                // Light Theme Card
                themeSelectionCard(
                    theme: .light,
                    title: "Light High-Contrast",
                    subtitle: "Crisp white canvas, high-contrast typography & refined cyan accents.",
                    isSelected: model.appTheme == .light
                )
            }
        }
        .padding(DoomTheme.Spacing.m)
        .holographicCard(cornerRadius: 10, isHovered: false, accentColor: DoomCyberTheme.electricCyan)
    }

    private func themeSelectionCard(
        theme: AppTheme,
        title: String,
        subtitle: String,
        isSelected: Bool
    ) -> some View {
        Button(action: {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                model.setTheme(theme)
            }
        }) {
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
                HStack {
                    Image(systemName: theme == .dark ? "moon.stars.fill" : "sun.max.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(isSelected ? DoomCyberTheme.electricCyan : DoomCyberTheme.mutedSteel)

                    Text(title)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color.white)

                    Spacer()

                    if isSelected {
                        Circle()
                            .fill(DoomCyberTheme.electricCyan)
                            .frame(width: 8, height: 8)
                            .shadow(color: DoomCyberTheme.electricCyan.opacity(0.8), radius: 4)
                    }
                }

                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(DoomCyberTheme.restrainedSilver)
                    .lineLimit(2)
            }
            .padding(DoomTheme.Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                theme == .dark
                    ? DoomCyberTheme.midnightBlack.opacity(0.8)
                    : Color(red: 0.15, green: 0.20, blue: 0.30).opacity(0.6)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(
                        isSelected
                            ? DoomCyberTheme.electricCyan
                            : DoomCyberTheme.electricCyan.opacity(0.2),
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
            .shadow(
                color: isSelected ? DoomCyberTheme.electricCyan.opacity(0.25) : Color.clear,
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
                .foregroundStyle(DoomCyberTheme.electricCyan)

            VStack(spacing: DoomTheme.Spacing.s) {
                Toggle(isOn: Binding(
                    get: { model.restorePanelLayout },
                    set: { model.setRestorePanelLayout($0) }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Restore Window Geometry")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color.white)
                        Text("Remember floating panel position, size, and opacity across launches.")
                            .font(.system(size: 11))
                            .foregroundStyle(DoomCyberTheme.mutedSteel)
                    }
                }
                .toggleStyle(.switch)
                .tint(DoomCyberTheme.electricCyan)

                Divider().background(DoomCyberTheme.electricCyan.opacity(0.15))

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Reset Floating Panel Geometry")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color.white)
                        Text("Revert floating panel to default top-right screen coordinates and dimensions.")
                            .font(.system(size: 11))
                            .foregroundStyle(DoomCyberTheme.mutedSteel)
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

                Divider().background(DoomCyberTheme.electricCyan.opacity(0.15))

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Startup Sequence Animation")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color.white)
                        Text("Replay the cybernetic neural core initialization sequence.")
                            .font(.system(size: 11))
                            .foregroundStyle(DoomCyberTheme.mutedSteel)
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
        .holographicCard(cornerRadius: 10, isHovered: false, accentColor: DoomCyberTheme.electricCyan)
    }

    private var shortcutsCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            Text("GLOBAL KEYBOARD SHORTCUTS")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomCyberTheme.electricCyan)

            VStack(spacing: DoomTheme.Spacing.s) {
                shortcutRow(
                    title: "Toggle Floating Assistant Panel",
                    shortcut: "⌃ ⇧ H",
                    description: "Instantly display or dismiss the native floating DOOM workspace."
                )

                Divider().background(DoomCyberTheme.electricCyan.opacity(0.15))

                shortcutRow(
                    title: "Master Copy to Clipboard",
                    shortcut: "⌃ ⇧ Space",
                    description: "Acquire foreground application selected text directly to macOS clipboard."
                )

                Divider().background(DoomCyberTheme.electricCyan.opacity(0.15))

                shortcutRow(
                    title: "Gemini Selection Handoff",
                    shortcut: "⌃ ⇧ G",
                    description: "Transfer active text selection into embedded Gemini Web."
                )
            }
        }
        .padding(DoomTheme.Spacing.m)
        .holographicCard(cornerRadius: 10, isHovered: false, accentColor: DoomCyberTheme.electricCyan)
    }

    private func shortcutRow(title: String, shortcut: String, description: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color.white)
                Text(description)
                    .font(.system(size: 11))
                    .foregroundStyle(DoomCyberTheme.mutedSteel)
            }

            Spacer()

            Text(shortcut)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomCyberTheme.electricCyan)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(DoomCyberTheme.midnightBlack)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(DoomCyberTheme.electricCyan.opacity(0.4), lineWidth: 1)
                )
                .shadow(color: DoomCyberTheme.electricCyan.opacity(0.2), radius: 4)
        }
    }

    private var privacyCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            Text("DISPLAY PRIVACY & SHARING EXCLUSION")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomCyberTheme.electricCyan)

            VStack(spacing: DoomTheme.Spacing.s) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Window Sharing Protection")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color.white)
                        Text("Hides floating assistant windows during ScreenCapture and screen shares.")
                            .font(.system(size: 11))
                            .foregroundStyle(DoomCyberTheme.mutedSteel)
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
        .holographicCard(cornerRadius: 10, isHovered: false, accentColor: DoomCyberTheme.electricCyan)
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            Text("ABOUT DOOM")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomCyberTheme.electricCyan)

            HStack(spacing: DoomTheme.Spacing.l) {
                DoomLogoView(size: 64, showGlow: true, glowColor: DoomCyberTheme.electricCyan)

                VStack(alignment: .leading, spacing: 4) {
                    Text(DoomBrand.name)
                        .font(.system(size: 18, weight: .heavy, design: .monospaced))
                        .tracking(3.0)
                        .foregroundStyle(Color.white)

                    Text(DoomBrand.tagline)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomCyberTheme.electricCyan)

                    Text(model.versionText)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(DoomCyberTheme.mutedSteel)

                    Text(DoomBrand.shortDescription)
                        .font(.system(size: 11))
                        .foregroundStyle(DoomCyberTheme.restrainedSilver)
                        .padding(.top, 2)

                    Text(DoomBrand.copyright)
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(DoomCyberTheme.mutedSteel)
                }

                Spacer()
            }
        }
        .padding(DoomTheme.Spacing.m)
        .holographicCard(cornerRadius: 10, isHovered: false, accentColor: DoomCyberTheme.electricCyan)
    }
}
