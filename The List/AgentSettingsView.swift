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

    var body: some View {
        NavigationStack {
            Form {
                Section("Server") {
                    TextField("https://my-mac.tailnet.ts.net:8787", text: $settings.serverURL)
                        .keyboardType(.URL)
                        .autocorrectionDisabled(true)
                        .textInputAutocapitalization(.never)

                    SecureField("Bearer token", text: $settings.bearerToken)
                        .autocorrectionDisabled(true)
                        .textInputAutocapitalization(.never)

                    Toggle("Enable agent sync", isOn: $settings.enabled)
                }

                Section("Diagnostics") {
                    Button {
                        Task { await testConnection() }
                    } label: {
                        HStack {
                            Text("Test connection")
                            if isTesting { Spacer(); ProgressView() }
                        }
                    }
                    .disabled(isTesting || settings.serverURL.isEmpty)

                    Button {
                        Task { await testAuth() }
                    } label: {
                        Text("Test auth")
                    }
                    .disabled(isTesting || !settings.isConfigured)

                    if let testMessage {
                        Text(testMessage)
                            .font(.footnote)
                            .foregroundColor(testIsError ? .red : .green)
                    }
                }

                Section {
                    Text("Status: \(settings.isConfigured ? "Configured" : "Not configured")")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Agent")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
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
}
