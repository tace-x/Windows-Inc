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
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.m) {
            CyberSectionHeader(
                tag: "// SEC.PERMISSIONS",
                title: "PERMISSION CONTROL CENTER",
                subtitle: "Inspect real-time macOS authorization states, resolve stuck approvals, and execute targeted permission resets without opening Terminal."
            )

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
                        .foregroundStyle(DoomCyberTheme.mutedSteel)

                    Spacer()

                    CyberButton(
                        title: "REFRESH",
                        icon: "arrow.clockwise",
                        style: .secondary
                    ) {
                        Task {
                            await model.loadPermissions()
                        }
                    }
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
        HStack(alignment: .top, spacing: DoomTheme.Spacing.m) {
            ZStack {
                Circle()
                    .fill(DoomCyberTheme.operationalEmerald.opacity(0.15))
                    .frame(width: 44, height: 44)

                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(DoomCyberTheme.operationalEmerald)
                    .shadow(color: DoomCyberTheme.operationalEmerald.opacity(0.6), radius: 6)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text("AUTHORIZATION & CONSENT ENGINE")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.white)

                    Text("·")
                        .foregroundStyle(DoomCyberTheme.mutedSteel)

                    CyberStatusBadge("TCC RECOVERY", status: .operational)
                }

                Text("Inspect real-time macOS authorization states, resolve stuck approvals, and execute targeted permission resets without opening Terminal.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(DoomCyberTheme.restrainedSilver)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()

            // Master Reset Button
            CyberButton(
                title: "RESET DOOM PERMISSIONS",
                icon: "arrow.counterclockwise.circle.fill",
                style: .destructive,
                action: onResetAll
            )
        }
        .padding(DoomTheme.Spacing.m)
        .holographicCard(cornerRadius: 10, isHovered: false, accentColor: DoomCyberTheme.electricCyan)
    }

    private func feedbackBanner(_ message: String) -> some View {
        let isSuccess = model.lastPermissionResetResult?.isSuccess == true
        return VStack(alignment: .leading, spacing: DoomTheme.Spacing.xs) {
            HStack(spacing: DoomTheme.Spacing.s) {
                Image(systemName: isSuccess ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(isSuccess ? DoomCyberTheme.operationalEmerald : DoomCyberTheme.standbyAmber)

                VStack(alignment: .leading, spacing: 2) {
                    Text(isSuccess ? "PERMISSIONS RESET INITIATED" : "RESET COMMAND RESULT")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.white)

                    Text(message)
                        .font(.system(size: 11.5))
                        .foregroundStyle(DoomCyberTheme.restrainedSilver)
                }

                Spacer()

                Button(action: {
                    model.permissionResetFeedbackMessage = nil
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(DoomCyberTheme.mutedSteel)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss reset message")
            }

            if isSuccess {
                Divider().background(DoomCyberTheme.electricCyan.opacity(0.2))

                VStack(alignment: .leading, spacing: 4) {
                    Text("NEXT STEPS FOR RE-AUTHORIZATION:")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomCyberTheme.electricCyan)

                    Text("1. Restart DOOM if currently acquiring text or monitoring global shortcuts.")
                        .font(.system(size: 11))
                        .foregroundStyle(DoomCyberTheme.restrainedSilver)
                    Text("2. Trigger the desired feature (e.g. select text or press shortcut).")
                        .font(.system(size: 11))
                        .foregroundStyle(DoomCyberTheme.restrainedSilver)
                    Text("3. Click 'Allow' when macOS displays the system prompt, or open System Settings below.")
                        .font(.system(size: 11))
                        .foregroundStyle(DoomCyberTheme.restrainedSilver)
                }
                .padding(.top, 2)
            }
        }
        .padding(DoomTheme.Spacing.m)
        .holographicCard(cornerRadius: 10, isHovered: false, accentColor: isSuccess ? DoomCyberTheme.operationalEmerald : DoomCyberTheme.standbyAmber)
    }

    private var tccGuidanceCard: some View {
        HStack(alignment: .top, spacing: DoomTheme.Spacing.m) {
            Image(systemName: "shield.lefthalf.filled")
                .font(.system(size: 18))
                .foregroundStyle(DoomCyberTheme.electricCyan)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text("MACOS SECURITY & CONSENT MODEL")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomCyberTheme.electricCyan)

                Text("macOS permissions are guarded by Transparency, Consent, and Control (TCC). DOOM cannot silently grant itself permissions. Resetting permissions invokes native macOS system utilities to clear stale states so you can re-authorize cleanly without Terminal commands.")
                    .font(.system(size: 11))
                    .foregroundStyle(DoomCyberTheme.restrainedSilver)

                Text("DATA PRESERVATION GUARANTEE: Resetting permissions strictly clears TCC records and will NEVER delete API keys, application preferences, Keychain entries, Gemini Web sessions, or local databases.")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(DoomCyberTheme.operationalEmerald)
                    .padding(.top, 2)
            }
        }
        .padding(DoomTheme.Spacing.m)
        .holographicCard(cornerRadius: 10, isHovered: false, accentColor: DoomCyberTheme.electricCyan.opacity(0.3))
    }

    private func permissionItemCard(_ item: ManagedPermissionItem) -> some View {
        VStack(alignment: .leading, spacing: DoomTheme.Spacing.s) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(item.displayName)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Color.white)

                        Text("(\(item.service))")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(DoomCyberTheme.mutedSteel)
                    }

                    Text(item.whyNeeded)
                        .font(.system(size: 11))
                        .foregroundStyle(DoomCyberTheme.restrainedSilver)
                }

                Spacer()

                // Status Pill
                statusPill(for: item.status)
            }

            Divider().background(DoomCyberTheme.electricCyan.opacity(0.15))

            HStack {
                // Reauthorization Guide
                VStack(alignment: .leading, spacing: 2) {
                    Text("REAUTHORIZATION:")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(DoomCyberTheme.mutedSteel)

                    Text(item.reauthorizationGuide)
                        .font(.system(size: 10))
                        .foregroundStyle(DoomCyberTheme.restrainedSilver)
                }

                Spacer()

                // Actions: Reset & Open System Settings
                HStack(spacing: 8) {
                    if item.canReset {
                        CyberButton(
                            title: "RESET",
                            icon: "arrow.clockwise",
                            style: .secondary
                        ) {
                            onResetSingle(item)
                        }
                    }

                    CyberButton(
                        title: "SYSTEM SETTINGS…",
                        icon: "arrow.up.forward.app",
                        style: .primary
                    ) {
                        model.openPermissionSettings(urlString: item.settingsURLString)
                    }
                }
            }
        }
        .padding(DoomTheme.Spacing.m)
        .holographicCard(
            cornerRadius: 10,
            isHovered: false,
            accentColor: item.status == .granted ? DoomCyberTheme.operationalEmerald.opacity(0.35) : DoomCyberTheme.electricCyan.opacity(0.35)
        )
    }

    private func statusPill(for status: DetailedPermissionStatus) -> some View {
        let badgeStatus: CyberBadgeStatus
        switch status {
        case .granted:
            badgeStatus = .operational
        case .notGranted, .notDetermined:
            badgeStatus = .standby
        case .requiresUserAction:
            badgeStatus = .info
        case .statusUnavailable:
            badgeStatus = .error
        }
        return CyberStatusBadge(status.rawValue.uppercased(), status: badgeStatus)
    }

    private var emptyPermissionsCard: some View {
        VStack(spacing: DoomTheme.Spacing.s) {
            ProgressView()
                .controlSize(.small)
            Text("Inspecting macOS permissions…")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(DoomCyberTheme.mutedSteel)
        }
        .frame(maxWidth: .infinity)
        .padding(DoomTheme.Spacing.l)
        .holographicCard(cornerRadius: 10, isHovered: false, accentColor: DoomCyberTheme.mutedSteel.opacity(0.3))
    }
}
