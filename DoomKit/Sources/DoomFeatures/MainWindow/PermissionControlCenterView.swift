import SwiftUI
import DoomCore

@MainActor
public struct PermissionControlCenterView: View {
    @Bindable public var model: MainWindowModel
    public let onResetAll: () -> Void
    public let onResetSingle: (ManagedPermissionItem) -> Void

    public init(
        model: MainWindowModel,
        onResetAll: @escaping () -> Void,
        onResetSingle: @escaping (ManagedPermissionItem) -> Void
    ) {
        self.model = model
        self.onResetAll = onResetAll
        self.onResetSingle = onResetSingle
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.l) {
            // Master Action Header
            masterHeaderCard

            // Post-Reset Feedback Banner
            if let feedback = model.permissionResetFeedbackMessage {
                feedbackBanner(feedback)
            }

            // Explanatory TCC Info Card
            tccGuidanceCard

            // Managed Permissions Grid
            VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
                HStack {
                    Text("MANAGED SYSTEM PERMISSIONS")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomTheme.textTertiary)

                    Spacer()

                    Button(action: {
                        Task {
                            await model.loadPermissions()
                        }
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10, weight: .semibold))
                            Text("Refresh")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .foregroundStyle(DoomTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(DoomTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
                    }
                    .buttonStyle(.plain)
                    .help("Inspect live permission states")
                }

                if model.managedPermissions.isEmpty {
                    emptyPermissionsCard
                } else {
                    ForEach(model.managedPermissions) { item in
                        permissionItemCard(item)
                    }
                }
            }
        }
        .task {
            await model.loadPermissions()
        }
    }

    private var masterHeaderCard: some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            HStack(alignment: .top, spacing: DoomTheme.Spacing.m) {
                ZStack {
                    Circle()
                        .fill(Color(red: 0.06, green: 0.72, blue: 0.51).opacity(0.15))
                        .frame(width: 44, height: 44)

                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(Color(red: 0.06, green: 0.72, blue: 0.51))
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("PERMISSION CONTROL CENTER")
                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                            .tracking(2.0)
                            .foregroundStyle(DoomTheme.metal)

                        Text("·")
                            .foregroundStyle(DoomTheme.steel)

                        Text("TCC RECOVERY")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color(red: 0.06, green: 0.72, blue: 0.51))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color(red: 0.06, green: 0.72, blue: 0.51).opacity(0.12))
                            .clipShape(Capsule())
                    }

                    Text("Inspect real-time macOS authorization states, resolve stuck approvals, and execute targeted permission resets without opening Terminal.")
                        .font(.system(size: 12))
                        .foregroundStyle(DoomTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                // Master Reset Button
                Button(action: onResetAll) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.counterclockwise.circle.fill")
                            .font(.system(size: 13, weight: .bold))

                        Text("RESET DOOM PERMISSIONS")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .tracking(1.0)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(
                        LinearGradient(
                            colors: [
                                Color(red: 0.85, green: 0.28, blue: 0.25).opacity(0.2),
                                Color(red: 0.06, green: 0.72, blue: 0.51).opacity(0.15)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .foregroundStyle(DoomTheme.textPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
                    .overlay(
                        RoundedRectangle(cornerRadius: DoomTheme.controlRadius)
                            .stroke(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.85, green: 0.28, blue: 0.25).opacity(0.6),
                                        Color(red: 0.06, green: 0.72, blue: 0.51).opacity(0.4)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
                }
                .buttonStyle(.plain)
                .help("Reset all macOS TCC permissions for DOOM")
                .accessibilityLabel("Reset all DOOM permissions")
            }
        }
        .padding(DoomTheme.Spacing.m)
        .background(DoomTheme.surfaceHigh)
        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                .stroke(DoomTheme.steel.opacity(0.3), lineWidth: 1)
        )
    }

    private func feedbackBanner(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.xs) {
            HStack(spacing: DoomTheme.Spacing.s) {
                Image(systemName: model.lastPermissionResetResult?.isSuccess == true ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(model.lastPermissionResetResult?.isSuccess == true ? Color(red: 0.06, green: 0.72, blue: 0.51) : DoomTheme.warning)

                VStack(alignment: .leading, spacing: 2) {
                    Text(model.lastPermissionResetResult?.isSuccess == true ? "PERMISSIONS RESET INITIATED" : "RESET COMMAND RESULT")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomTheme.textPrimary)

                    Text(message)
                        .font(.system(size: 12))
                        .foregroundStyle(DoomTheme.textSecondary)
                }

                Spacer()

                Button(action: {
                    model.permissionResetFeedbackMessage = nil
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(DoomTheme.textTertiary)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss reset message")
            }

            if model.lastPermissionResetResult?.isSuccess == true {
                Divider().background(DoomTheme.separator)

                VStack(alignment: .leading, spacing: 4) {
                    Text("NEXT STEPS FOR RE-AUTHORIZATION:")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomTheme.textTertiary)

                    Text("1. Restart DOOM if currently acquiring text or monitoring global shortcuts.")
                        .font(.system(size: 11))
                        .foregroundStyle(DoomTheme.textSecondary)
                    Text("2. Trigger the desired feature (e.g. select text or press shortcut).")
                        .font(.system(size: 11))
                        .foregroundStyle(DoomTheme.textSecondary)
                    Text("3. Click 'Allow' when macOS displays the system prompt, or open System Settings below.")
                        .font(.system(size: 11))
                        .foregroundStyle(DoomTheme.textSecondary)
                }
                .padding(.top, 2)
            }
        }
        .padding(DoomTheme.Spacing.m)
        .background(
            (model.lastPermissionResetResult?.isSuccess == true ? Color(red: 0.06, green: 0.72, blue: 0.51) : DoomTheme.warning)
                .opacity(0.12)
        )
        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                .stroke(
                    (model.lastPermissionResetResult?.isSuccess == true ? Color(red: 0.06, green: 0.72, blue: 0.51) : DoomTheme.warning)
                        .opacity(0.4),
                    lineWidth: 1
                )
        )
    }

    private var tccGuidanceCard: some View {
        HStack(alignment: .top, spacing: DoomTheme.Spacing.m) {
            Image(systemName: "shield.lefthalf.filled")
                .font(.system(size: 18))
                .foregroundStyle(DoomTheme.textTertiary)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text("MACOS SECURITY & CONSENT MODEL")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomTheme.textTertiary)

                Text("macOS permissions are guarded by Transparency, Consent, and Control (TCC). DOOM cannot silently grant itself permissions. Resetting permissions invokes native macOS system utilities to clear stale states so you can re-authorize cleanly without Terminal commands.")
                    .font(.system(size: 11))
                    .foregroundStyle(DoomTheme.textSecondary)

                Text("DATA PRESERVATION GUARANTEE: Resetting permissions strictly clears TCC records and will NEVER delete API keys, application preferences, Keychain entries, Gemini Web sessions, or local databases.")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Color(red: 0.06, green: 0.72, blue: 0.51))
                    .padding(.top, 2)
            }
        }
        .padding(DoomTheme.Spacing.m)
        .background(DoomTheme.surface.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: DoomTheme.cardRadius)
                .stroke(DoomTheme.steel.opacity(0.2), lineWidth: 1)
        )
    }

    private func permissionItemCard(_ item: ManagedPermissionItem) -> some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(item.displayName)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(DoomTheme.textPrimary)

                        Text("(\(item.service))")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(DoomTheme.steel)
                    }

                    Text(item.whyNeeded)
                        .font(.system(size: 11))
                        .foregroundStyle(DoomTheme.textSecondary)
                }

                Spacer()

                // Status Pill
                statusPill(for: item.status)
            }

            Divider().background(DoomTheme.separator)

            HStack {
                // Reauthorization Guide
                VStack(alignment: .leading, spacing: 2) {
                    Text("REAUTHORIZATION:")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomTheme.textTertiary)

                    Text(item.reauthorizationGuide)
                        .font(.system(size: 10))
                        .foregroundStyle(DoomTheme.textSecondary)
                }

                Spacer()

                // Actions: Reset & Open System Settings
                HStack(spacing: 8) {
                    if item.canReset {
                        Button(action: {
                            onResetSingle(item)
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 10, weight: .semibold))
                                Text("Reset")
                                    .font(.system(size: 11, weight: .semibold))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(DoomTheme.control)
                            .foregroundStyle(DoomTheme.textPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
                            .overlay(
                                RoundedRectangle(cornerRadius: DoomTheme.controlRadius)
                                    .stroke(DoomTheme.steel.opacity(0.4), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .help("Reset \(item.displayName) approval status")
                        .accessibilityLabel("Reset \(item.displayName)")
                    }

                    Button(action: {
                        model.openPermissionSettings(urlString: item.settingsURLString)
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.up.forward.app")
                                .font(.system(size: 10, weight: .semibold))
                            Text("System Settings…")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color(red: 0.06, green: 0.72, blue: 0.51).opacity(0.15))
                        .foregroundStyle(Color(red: 0.06, green: 0.72, blue: 0.51))
                        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.controlRadius))
                        .overlay(
                            RoundedRectangle(cornerRadius: DoomTheme.controlRadius)
                                .stroke(Color(red: 0.06, green: 0.72, blue: 0.51).opacity(0.4), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .help("Open macOS System Settings privacy pane")
                    .accessibilityLabel("Open \(item.displayName) in System Settings")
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

    private func statusPill(for status: DetailedPermissionStatus) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(statusIndicatorColor(for: status))
                .frame(width: 6, height: 6)

            Text(status.rawValue.uppercased())
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(statusIndicatorColor(for: status))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(statusIndicatorColor(for: status).opacity(0.12))
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(statusIndicatorColor(for: status).opacity(0.35), lineWidth: 1)
        )
    }

    private func statusIndicatorColor(for status: DetailedPermissionStatus) -> Color {
        switch status {
        case .granted:
            return Color(red: 0.06, green: 0.72, blue: 0.51)
        case .notGranted:
            return DoomTheme.warning
        case .requiresUserAction:
            return Color(red: 0.25, green: 0.60, blue: 0.95)
        case .notDetermined:
            return DoomTheme.textTertiary
        case .statusUnavailable:
            return DoomTheme.steel
        }
    }

    private var emptyPermissionsCard: some View {
        VStack(spacing: DoomTheme.Spacing.s) {
            ProgressView()
                .controlSize(.small)
            Text("Inspecting macOS permissions…")
                .font(.system(size: 11))
                .foregroundStyle(DoomTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(DoomTheme.Spacing.l)
        .background(DoomTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: DoomTheme.cardRadius))
    }
}
