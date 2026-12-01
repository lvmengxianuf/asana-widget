import Foundation
import Security

/// Stores the Asana personal access token where both the app and the widget can read it.
/// Prefers the keychain (shared through the app group); falls back to a 0600 file in the
/// app group container if this build is not entitled to a shared keychain group.
enum TokenStore {
    enum Backend {
        case keychain, file

        var label: String {
            switch self {
            case .keychain: String(localized: "Keychain")
            case .file: String(localized: "a private file in the app group container")
            }
        }
    }

    private static let service = "asanawidget.token"
    private static let account = "asana-pat"

    private static func query(account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecUseDataProtectionKeychain as String: true,
            kSecAttrAccessGroup as String: AppConfig.appGroupID,
        ]
    }

    private static var fileURL: URL? {
        SharedStore.containerURL?.appendingPathComponent("token")
    }

    @discardableResult
    static func save(_ token: String) throws -> Backend {
        delete()
        var add = query(account: account)
        add[kSecValueData as String] = Data(token.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        let status = SecItemAdd(add as CFDictionary, nil)
        if status == errSecSuccess {
            log.info("token saved to keychain")
            return .keychain
        }
        log.error("keychain add failed (\(status, privacy: .public)); using group container file")
        guard let url = fileURL else { throw CocoaError(.fileWriteUnknown) }
        try Data(token.utf8).write(to: url, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        return .file
    }

    static func load() -> String? {
        var q = query(account: account)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        if SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data {
            return String(data: d, encoding: .utf8)
        }
        if let url = fileURL, let d = try? Data(contentsOf: url) {
            return String(data: d, encoding: .utf8)
        }
        return nil
    }

    static func delete() {
        SecItemDelete(query(account: account) as CFDictionary)
        if let url = fileURL { try? FileManager.default.removeItem(at: url) }
    }

    /// Moves a token saved by an earlier build (file fallback) into the keychain.
    static func migrateFileToKeychainIfNeeded() {
        guard let url = fileURL,
              let data = try? Data(contentsOf: url),
              let token = String(data: data, encoding: .utf8), !token.isEmpty else { return }
        if (try? save(token)) == .keychain {
            log.info("migrated token from file to keychain")
        }
    }

    /// Writes and removes a throwaway item to see whether the shared keychain works in this build.
    static func probeKeychain() -> OSStatus {
        let probeAccount = "probe"
        SecItemDelete(query(account: probeAccount) as CFDictionary)
        var add = query(account: probeAccount)
        add[kSecValueData as String] = Data("probe".utf8)
        let status = SecItemAdd(add as CFDictionary, nil)
        SecItemDelete(query(account: probeAccount) as CFDictionary)
        return status
    }
}
