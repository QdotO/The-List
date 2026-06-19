//
//  AgentSettings.swift
//  The List
//

import Combine
import Foundation
import Security
import SwiftUI

// MARK: - Keychain Store
enum KeychainStore {
    static let service = "com.quincy.thelist.agent"

    static func set(_ value: String, account: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)

        if value.isEmpty { return }

        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }

    static func get(account: String) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess,
              let data = item as? Data,
              let str = String(data: data, encoding: .utf8) else {
            return ""
        }
        return str
    }
}

// MARK: - Defaults helper
private enum AgentDefaults {
    static let urlKey = "agent.serverURL"
    static let enabledKey = "agent.enabled"
    static let cursorKey = "agent.lastSyncCursor"
    static let cursorIdKey = "agent.lastSyncCursorId"
    static let bearerAccount = "bearerToken"
    static let wolRelayURLKey = "wolRelayURL"
    static let wolTargetMACKey = "wolTargetMAC"
    static let wolRelayTokenAccount = "wolRelayToken"

    static var store: UserDefaults {
        UserDefaults(suiteName: "group.com.quincy.shared") ?? .standard
    }
}

// MARK: - AgentSettings
@MainActor
final class AgentSettings: ObservableObject {
    @Published var serverURL: String {
        didSet { AgentDefaults.store.set(serverURL, forKey: AgentDefaults.urlKey) }
    }

    @Published var bearerToken: String {
        didSet { KeychainStore.set(bearerToken, account: AgentDefaults.bearerAccount) }
    }

    @Published var enabled: Bool {
        didSet { AgentDefaults.store.set(enabled, forKey: AgentDefaults.enabledKey) }
    }

    @Published var wolRelayURL: String {
        didSet { AgentDefaults.store.set(wolRelayURL, forKey: AgentDefaults.wolRelayURLKey) }
    }

    @Published var wolRelayToken: String {
        didSet { KeychainStore.set(wolRelayToken, account: AgentDefaults.wolRelayTokenAccount) }
    }

    @Published var wolTargetMAC: String {
        didSet { AgentDefaults.store.set(wolTargetMAC, forKey: AgentDefaults.wolTargetMACKey) }
    }

    init() {
        let d = AgentDefaults.store
        self.serverURL = d.string(forKey: AgentDefaults.urlKey) ?? ""
        self.enabled = d.bool(forKey: AgentDefaults.enabledKey)
        self.bearerToken = KeychainStore.get(account: AgentDefaults.bearerAccount)
        self.wolRelayURL = d.string(forKey: AgentDefaults.wolRelayURLKey) ?? ""
        self.wolTargetMAC = d.string(forKey: AgentDefaults.wolTargetMACKey) ?? ""
        self.wolRelayToken = KeychainStore.get(account: AgentDefaults.wolRelayTokenAccount)
    }

    var isWolConfigured: Bool {
        !wolRelayURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !wolRelayToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !wolTargetMAC.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var isConfigured: Bool {
        let trimmedURL = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedToken = bearerToken.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmedURL.isEmpty && !trimmedToken.isEmpty
    }

    func baseURL() -> URL? {
        let trimmed = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return URL(string: trimmed)
    }

    var lastSyncCursor: Date? {
        get {
            let t = AgentDefaults.store.double(forKey: AgentDefaults.cursorKey)
            return t > 0 ? Date(timeIntervalSince1970: t) : nil
        }
        set {
            if let t = newValue?.timeIntervalSince1970 {
                AgentDefaults.store.set(t, forKey: AgentDefaults.cursorKey)
            } else {
                AgentDefaults.store.removeObject(forKey: AgentDefaults.cursorKey)
            }
        }
    }

    var lastSyncCursorId: String? {
        get {
            let value = AgentDefaults.store.string(forKey: AgentDefaults.cursorIdKey)
            return value?.isEmpty == false ? value : nil
        }
        set {
            if let newValue, !newValue.isEmpty {
                AgentDefaults.store.set(newValue, forKey: AgentDefaults.cursorIdKey)
            } else {
                AgentDefaults.store.removeObject(forKey: AgentDefaults.cursorIdKey)
            }
        }
    }
}
