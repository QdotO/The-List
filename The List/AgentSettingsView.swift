//
//  AgentSettingsView.swift
//  The List
//

import SwiftUI

struct AgentSettingsView: View {
    @EnvironmentObject var settings: AgentSettings
    @Environment(\.dismiss) private var dismiss

    @State private var testMessage: String?
    @State private var testIsError: Bool = false
    @State private var isTesting: Bool = false
    @State private var wolTestMessage: String?
    @State private var wolTestIsError: Bool = false
    @State private var isWolTesting: Bool = false

    var body: some View {
        ZStack {
            BrutalistTheme.background
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: BrutalistTheme.Spacing.lg) {
                    header

                    statusCard

                    settingsSection(
                        title: "SERVER",
                        subtitle: "Agent endpoint",
                        icon: "server.rack",
                        tint: Color(red: 0.071, green: 0.075, blue: 0.094)
                    ) {
                        settingsTextInput(
                            title: "URL",
                            placeholder: "https://my-mac.tailnet.ts.net:8787",
                            text: $settings.serverURL,
                            keyboard: .URL
                        )

                        settingsTextInput(
                            title: "TOKEN",
                            placeholder: "Bearer token",
                            text: $settings.bearerToken,
                            isSecure: true
                        )

                        Toggle(isOn: $settings.enabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("ENABLE SYNC")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .tracking(1.2)
                                Text(settings.enabled ? "Agent can process items" : "Local list only")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(BrutalistTheme.inkSecondary)
                            }
                        }
                        .toggleStyle(.switch)
                        .tint(BrutalistTheme.success)
                        .padding(.top, BrutalistTheme.Spacing.xs)
                    }

                    settingsSection(
                        title: "DIAGNOSTICS",
                        subtitle: "Connection checks",
                        icon: "waveform.path.ecg",
                        tint: Color(red: 0.192, green: 0.341, blue: 0.847)
                    ) {
                        agentActionButton(
                            title: "TEST CONNECTION",
                            icon: "network",
                            isLoading: isTesting,
                            disabled: isTesting || settings.serverURL.isEmpty
                        ) {
                            Task { await testConnection() }
                        }

                        agentActionButton(
                            title: "TEST AUTH",
                            icon: "lock.shield",
                            isLoading: isTesting,
                            disabled: isTesting || !settings.isConfigured
                        ) {
                            Task { await testAuth() }
                        }

                        if let testMessage {
                            statusMessage(testMessage, isError: testIsError)
                        }
                    }

                    settingsSection(
                        title: "WAKE",
                        subtitle: "Optional relay",
                        icon: "power.circle.fill",
                        tint: Color(red: 0.788, green: 0.580, blue: 0.180)
                    ) {
                        settingsTextInput(
                            title: "RELAY URL",
                            placeholder: "https://relay.example.com:9107",
                            text: $settings.wolRelayURL,
                            keyboard: .URL
                        )

                        settingsTextInput(
                            title: "RELAY TOKEN",
                            placeholder: "Relay Token",
                            text: $settings.wolRelayToken,
                            isSecure: true
                        )

                        settingsTextInput(
                            title: "TARGET MAC",
                            placeholder: "AA:BB:CC:DD:EE:FF",
                            text: $settings.wolTargetMAC,
                            capitalization: .characters
                        )

                        agentActionButton(
                            title: "TEST WAKE",
                            icon: "bolt.fill",
                            isLoading: isWolTesting,
                            disabled: isWolTesting || !settings.isWolConfigured
                        ) {
                            Task { await testWake() }
                        }

                        if let wolTestMessage {
                            statusMessage(wolTestMessage, isError: wolTestIsError)
                        }
                    }
                }
                .padding(.horizontal, BrutalistTheme.Spacing.md)
                .padding(.top, BrutalistTheme.Spacing.xl)
                .padding(.bottom, BrutalistTheme.Spacing.xxl)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: BrutalistTheme.Spacing.md) {
            VStack(alignment: .leading, spacing: 4) {
                Text("SETTINGS")
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .tracking(1.6)
                    .foregroundColor(BrutalistTheme.inkTertiary)

                Text("Agent")
                    .font(.system(size: 42, weight: .black, design: .default))
                    .foregroundColor(BrutalistTheme.ink)
            }

            Spacer()

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(BrutalistTheme.ink.opacity(0.55))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Done")
        }
    }

    private var statusCard: some View {
        HStack(spacing: BrutalistTheme.Spacing.md) {
            Image(systemName: settings.isConfigured ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 22, weight: .black))
                .foregroundColor(.white)
                .frame(width: 42, height: 42)
                .background(.white.opacity(0.14))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(settings.isConfigured ? "CONFIGURED" : "NOT CONFIGURED")
                    .font(.system(size: 20, weight: .black, design: .default))
                    .foregroundColor(.white)

                Text(settings.enabled ? "SYNC ENABLED" : "SYNC DISABLED")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundColor(.white.opacity(0.64))
            }

            Spacer()
        }
        .padding(BrutalistTheme.Spacing.lg)
        .background(settings.isConfigured ? Color(red: 0.271, green: 0.722, blue: 0.420) : Color(red: 0.788, green: 0.271, blue: 0.404))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color.black.opacity(0.14), radius: 18, x: 0, y: 10)
    }

    private func settingsSection<Content: View>(
        title: String,
        subtitle: String,
        icon: String,
        tint: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: BrutalistTheme.Spacing.md) {
            HStack(spacing: BrutalistTheme.Spacing.md) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .black))
                    .foregroundColor(tint)
                    .frame(width: 36, height: 36)
                    .background(tint.opacity(0.12))
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                        .tracking(1.5)
                        .foregroundColor(BrutalistTheme.ink)

                    Text(subtitle)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(BrutalistTheme.inkTertiary)
                }

                Spacer()
            }

            content()
        }
        .padding(BrutalistTheme.Spacing.lg)
        .background(BrutalistTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(BrutalistTheme.ink.opacity(0.10), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 14, x: 0, y: 7)
    }

    @ViewBuilder
    private func settingsTextInput(
        title: String,
        placeholder: String,
        text: Binding<String>,
        isSecure: Bool = false,
        keyboard: UIKeyboardType = .default,
        capitalization: TextInputAutocapitalization = .never
    ) -> some View {
        VStack(alignment: .leading, spacing: BrutalistTheme.Spacing.xs) {
            Text(title)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(1.2)
                .foregroundColor(BrutalistTheme.inkTertiary)

            Group {
                if isSecure {
                    SecureField(placeholder, text: text)
                } else {
                    TextField(placeholder, text: text)
                }
            }
            .font(.system(size: 15, weight: .semibold, design: .default))
            .foregroundColor(BrutalistTheme.ink)
            .keyboardType(keyboard)
            .autocorrectionDisabled(true)
            .textInputAutocapitalization(capitalization)
            .textFieldStyle(.plain)
            .padding(.horizontal, BrutalistTheme.Spacing.md)
            .frame(height: 48)
            .background(BrutalistTheme.background)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(BrutalistTheme.ink.opacity(0.08), lineWidth: 1)
            )
        }
    }

    private func agentActionButton(
        title: String,
        icon: String,
        isLoading: Bool,
        disabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: BrutalistTheme.Spacing.sm) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .black))

                Text(title)
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .tracking(1.1)

                Spacer()

                if isLoading {
                    ProgressView()
                        .tint(BrutalistTheme.ink)
                }
            }
            .foregroundColor(disabled ? BrutalistTheme.inkTertiary : BrutalistTheme.ink)
            .padding(.horizontal, BrutalistTheme.Spacing.md)
            .frame(height: 46)
            .background(disabled ? BrutalistTheme.background.opacity(0.6) : Color(red: 0.788, green: 0.580, blue: 0.180).opacity(0.24))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }

    private func statusMessage(_ text: String, isError: Bool) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .bold, design: .monospaced))
            .foregroundColor(isError ? BrutalistTheme.danger : BrutalistTheme.success)
            .padding(.horizontal, BrutalistTheme.Spacing.md)
            .padding(.vertical, BrutalistTheme.Spacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background((isError ? BrutalistTheme.danger : BrutalistTheme.success).opacity(0.10))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func makeClient(authorize: Bool) -> AgentClient? {
        guard let url = settings.baseURL() else { return nil }
        return AgentClient(baseURL: url, bearerToken: settings.bearerToken)
    }

    private func testConnection() async {
        guard let client = makeClient(authorize: false) else {
            testMessage = "Invalid URL"; testIsError = true; return
        }
        isTesting = true
        defer { isTesting = false }
        do {
            try await client.ping()
            testMessage = "Connection OK"
            testIsError = false
        } catch {
            testMessage = error.localizedDescription
            testIsError = true
        }
    }

    private func testAuth() async {
        guard let client = makeClient(authorize: true) else {
            testMessage = "Invalid URL"; testIsError = true; return
        }
        isTesting = true
        defer { isTesting = false }
        do {
            try await client.pingAuthorized()
            testMessage = "Auth OK"
            testIsError = false
        } catch {
            testMessage = error.localizedDescription
            testIsError = true
        }
    }

    private func testWake() async {
        isWolTesting = true
        defer { isWolTesting = false }
        let client = AgentClient(settings: settings)
        do {
            try await client.wakeHost()
            wolTestMessage = "Wake sent"
            wolTestIsError = false
        } catch {
            wolTestMessage = error.localizedDescription
            wolTestIsError = true
        }
    }
}
