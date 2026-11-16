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
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.l) {
            // Header
            headerCard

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

    private var headerCard: some View {
        HStack(spacing: DoomTheme.Spacing.s) {
            Image(systemName: "gearshape.fill")
                .font(.system(size: 16))
                .foregroundStyle(Color(red: 0.06, green: 0.72, blue: 0.51))

            Text("APPLICATION SETTINGS & PREFERENCES")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .tracking(2.0)
                .foregroundStyle(DoomTheme.metal)

            Spacer()
        }
        .padding(.vertical, 4)
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            Text("APPEARANCE & THEME")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomTheme.textTertiary)

            HStack(spacing: DoomTheme.Spacing.m) {
                // Dark Theme Card
                themeSelectionCard(
                    theme: .dark,
                    title: "Dark Cyber (#131314)",
                    subtitle: "Metallic graphite surfaces, cool white typography & restrained emerald accents.",
                    isSelected: model.appTheme == .dark
                )

                // Light Theme Card
                themeSelectionCard(
                    theme: .light,
                    title: "Light High-Contrast",
                    subtitle: "Clean white canvas, deep typography & refined emerald accents.",
                    isSelected: model.appTheme == .light
                )
            }
        }
        .padding(DoomTheme.Spacing.m)
        .background(DoomTheme.surfaceHigh)
        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                .stroke(DoomTheme.steel.opacity(0.25), lineWidth: 1)
        )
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
                        .foregroundStyle(isSelected ? Color(red: 0.06, green: 0.72, blue: 0.51) : DoomTheme.textSecondary)

                    Text(title)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(DoomTheme.textPrimary)

                    Spacer()

                    if isSelected {
                        Circle()
                            .fill(Color(red: 0.06, green: 0.72, blue: 0.51))
                            .frame(width: 8, height: 8)
                    }
                }

                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(DoomTheme.textSecondary)
                    .lineLimit(2)
            }
            .padding(DoomTheme.Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                theme == .dark
                    ? Color(red: 0.07, green: 0.07, blue: 0.08)
                    : Color(red: 0.95, green: 0.96, blue: 0.98)
            )
            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
            .overlay(
                RoundedRectangle(cornerRadius: DoomTheme.controlRadius)
                    .stroke(
                        isSelected
                            ? Color(red: 0.06, green: 0.72, blue: 0.51)
                            : DoomTheme.steel.opacity(0.3),
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Select \(title)")
    }

    private var generalWorkspaceCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            Text("WORKSPACE & WINDOW BEHAVIOR")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomTheme.textTertiary)

            VStack(spacing: DoomTheme.Spacing.s) {
                Toggle(isOn: Binding(
                    get: { model.restorePanelLayout },
                    set: { model.setRestorePanelLayout($0) }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Restore Window Geometry")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(DoomTheme.textPrimary)
                        Text("Remember floating panel position, size, and opacity across launches.")
                            .font(.system(size: 11))
                            .foregroundStyle(DoomTheme.textSecondary)
                    }
                }
                .toggleStyle(.switch)
                .tint(DoomTheme.accent)

                Divider().background(DoomTheme.separator)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Reset Floating Panel Geometry")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(DoomTheme.textPrimary)
                        Text("Revert floating panel to default top-right screen coordinates and size.")
                            .font(.system(size: 11))
                            .foregroundStyle(DoomTheme.textSecondary)
                    }

                    Spacer()

                    Button("Reset Window Frame") {
                        model.resetLayout()
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(DoomTheme.control)
                    .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
                    .overlay(
                        RoundedRectangle(cornerRadius: DoomTheme.controlRadius)
                            .stroke(DoomTheme.steel.opacity(0.3), lineWidth: 1)
                    )
                }

                Divider().background(DoomTheme.separator)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Startup Sequence Animation")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(DoomTheme.textPrimary)
                        Text("Replay the cybernetic neural core startup sequence.")
                            .font(.system(size: 11))
                            .foregroundStyle(DoomTheme.textSecondary)
                    }

                    Spacer()

                    Button("Replay Startup") {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            model.isStartupSequenceActive = true
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color(red: 0.06, green: 0.72, blue: 0.51).opacity(0.12))
                    .foregroundStyle(Color(red: 0.06, green: 0.72, blue: 0.51))
                    .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
                    .overlay(
                        RoundedRectangle(cornerRadius: DoomTheme.controlRadius)
                            .stroke(Color(red: 0.06, green: 0.72, blue: 0.51).opacity(0.3), lineWidth: 1)
                    )
                }
            }
        }
        .padding(DoomTheme.Spacing.m)
        .background(DoomTheme.surfaceHigh)
        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                .stroke(DoomTheme.steel.opacity(0.25), lineWidth: 1)
        )
    }

    private var shortcutsCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            Text("GLOBAL KEYBOARD SHORTCUTS")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomTheme.textTertiary)

            VStack(spacing: DoomTheme.Spacing.s) {
                shortcutRow(
                    title: "Toggle Floating Assistant Panel",
                    shortcut: "⌃ ⇧ H",
                    description: "Instantly display or dismiss the native floating DOOM workspace."
                )

                Divider().background(DoomTheme.separator)

                shortcutRow(
                    title: "Master Copy to Clipboard",
                    shortcut: "⌃ ⇧ Space",
                    description: "Acquire foreground application selected text directly to macOS clipboard."
                )

                Divider().background(DoomTheme.separator)

                shortcutRow(
                    title: "Gemini Selection Handoff",
                    shortcut: "⌃ ⇧ G",
                    description: "Transfer active text selection into embedded Gemini Web."
                )
            }
        }
        .padding(DoomTheme.Spacing.m)
        .background(DoomTheme.surfaceHigh)
        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                .stroke(DoomTheme.steel.opacity(0.25), lineWidth: 1)
        )
    }

    private func shortcutRow(title: String, shortcut: String, description: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(DoomTheme.textPrimary)
                Text(description)
                    .font(.system(size: 11))
                    .foregroundStyle(DoomTheme.textSecondary)
            }

            Spacer()

            Text(shortcut)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(Color(red: 0.06, green: 0.72, blue: 0.51))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(DoomTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(DoomTheme.steel.opacity(0.4), lineWidth: 1)
                )
        }
    }

    private var privacyCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            Text("DISPLAY PRIVACY & SHARING EXCLUSION")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomTheme.textTertiary)

            VStack(spacing: DoomTheme.Spacing.s) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Window Sharing Protection")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(DoomTheme.textPrimary)
                        Text("Hides floating assistant windows during ScreenCapture and screen shares.")
                            .font(.system(size: 11))
                            .foregroundStyle(DoomTheme.textSecondary)
                    }

                    Spacer()

                    Button("Review Privacy Notice…") {
                        onOpenPrivacyNotice()
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(DoomTheme.control)
                    .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
                    .overlay(
                        RoundedRectangle(cornerRadius: DoomTheme.controlRadius)
                            .stroke(DoomTheme.steel.opacity(0.3), lineWidth: 1)
                    )
                }
            }
        }
        .padding(DoomTheme.Spacing.m)
        .background(DoomTheme.surfaceHigh)
        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                .stroke(DoomTheme.steel.opacity(0.25), lineWidth: 1)
        )
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            Text("ABOUT DOOM")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(DoomTheme.textTertiary)

            HStack(spacing: DoomTheme.Spacing.l) {
                DoomLogoView(size: 64, showGlow: true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(DoomBrand.name)
                        .font(.system(size: 18, weight: .black, design: .monospaced))
                        .tracking(3.0)
                        .foregroundStyle(DoomTheme.metal)

                    Text(DoomBrand.tagline)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(red: 0.06, green: 0.72, blue: 0.51))

                    Text(model.versionText)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(DoomTheme.textTertiary)

                    Text(DoomBrand.shortDescription)
                        .font(.system(size: 11))
                        .foregroundStyle(DoomTheme.textSecondary)
                        .padding(.top, 2)

                    Text(DoomBrand.copyright)
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(DoomTheme.steel)
                }

                Spacer()
            }
        }
        .padding(DoomTheme.Spacing.m)
        .background(DoomTheme.surfaceHigh)
        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                .stroke(DoomTheme.steel.opacity(0.25), lineWidth: 1)
        )
    }
}
