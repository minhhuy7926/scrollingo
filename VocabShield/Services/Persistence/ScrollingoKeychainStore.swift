import Foundation
import Security
import CommonCrypto
import CryptoKit

/// Kho lưu trữ Keychain an toàn cho token xác thực và thông tin đăng nhập nội bộ,
/// thay thế việc lưu plaintext nhạy cảm trong `UserDefaults`.
public final class ScrollingoKeychainStore: @unchecked Sendable {
    public static let shared = ScrollingoKeychainStore(serviceName: "com.vocabshield.app.credentials")

    private static let registryLock = NSLock()
    private static var testStoresByDefaultsID: [ObjectIdentifier: ScrollingoKeychainStore] = [:]

    /// Trả về `shared` cho `UserDefaults.standard` hoặc một store cô lập gắn theo instance `UserDefaults` khi chạy test.
    public static func resolved(for defaults: UserDefaults) -> ScrollingoKeychainStore {
        if defaults === UserDefaults.standard {
            return .shared
        }
        let key = ObjectIdentifier(defaults)
        registryLock.lock()
        defer { registryLock.unlock() }
        if let existing = testStoresByDefaultsID[key] {
            return existing
        }
        let isolated = ScrollingoKeychainStore(
            serviceName: "com.vocabshield.app.tests.\(UInt(bitPattern: key))"
        )
        testStoresByDefaultsID[key] = isolated
        return isolated
    }

    public let serviceName: String
    private let lock = NSLock()
    private var fallbackMemoryStore: [String: Data] = [:]

    public init(serviceName: String) {
        self.serviceName = serviceName
    }

    public func setData(_ data: Data, forKey key: String) {
        lock.lock()
        defer { lock.unlock() }

        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: key
        ]

        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        var updateStatus = SecItemUpdate(baseQuery as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecItemNotFound {
            var addQuery = baseQuery
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            updateStatus = SecItemAdd(addQuery as CFDictionary, nil)
        }

        if updateStatus == errSecSuccess {
            fallbackMemoryStore.removeValue(forKey: key)
        } else if updateStatus == errSecMissingEntitlement || updateStatus == errSecNotAvailable {
            fallbackMemoryStore[key] = data
        }
    }

    public func data(forKey key: String) -> Data? {
        lock.lock()
        defer { lock.unlock() }

        if let memData = fallbackMemoryStore[key] {
            return memData
        }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecSuccess, let data = result as? Data {
            return data
        }
        return nil
    }

    public func setString(_ value: String, forKey key: String) {
        if let data = value.data(using: .utf8) {
            setData(data, forKey: key)
        }
    }

    public func string(forKey key: String) -> String? {
        guard let data = data(forKey: key) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public func removeValue(forKey key: String) {
        lock.lock()
        defer { lock.unlock() }

        fallbackMemoryStore.removeValue(forKey: key)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
    }

    public func removeAllValues() {
        lock.lock()
        defer { lock.unlock() }

        fallbackMemoryStore.removeAll()
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName
        ]
        SecItemDelete(query as CFDictionary)
    }
}

/// Bộ băm và xác minh mật khẩu bằng PBKDF2-HMAC-SHA256 (210.000 vòng theo khuyến nghị OWASP)
/// kèm tương thích nâng cấp tự động từ hash SHA-256 1 vòng cũ.
public enum ScrollingoPasswordHasher {
    public static let defaultIterations: UInt32 = 210_000
    public static let saltByteCount: Int = 32
    public static let derivedKeyByteCount: Int = 32
    public static let pbkdf2Prefix: String = "pbkdf2_sha256$"

    public static func randomSaltHex(byteCount: Int = saltByteCount) -> String {
        var bytes = [UInt8](repeating: 0, count: max(16, byteCount))
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        if status == errSecSuccess {
            return bytes.map { String(format: "%02x", $0) }.joined()
        }
        let fallbackKey = SymmetricKey(size: .bits256)
        return fallbackKey.withUnsafeBytes { rawPtr in
            rawPtr.map { String(format: "%02x", $0) }.joined()
        }
    }

    public static func hashPassword(
        _ password: String,
        saltHex: String? = nil,
        iterations: UInt32 = defaultIterations
    ) -> (saltHex: String, encodedHash: String) {
        let resolvedSalt = (saltHex?.isEmpty == false) ? saltHex! : randomSaltHex()
        let derivedHex = pbkdf2Hex(
            password: password,
            saltData: Data(resolvedSalt.utf8),
            iterations: max(10_000, iterations),
            keyLength: derivedKeyByteCount
        )
        let encoded = "\(pbkdf2Prefix)\(max(10_000, iterations))$\(resolvedSalt)$\(derivedHex)"
        return (resolvedSalt, encoded)
    }

    public static func verifyPassword(
        _ password: String,
        saltHex: String,
        storedHash: String
    ) -> (isValid: Bool, needsUpgrade: Bool) {
        if storedHash.hasPrefix(pbkdf2Prefix) {
            let parts = storedHash.split(separator: "$", omittingEmptySubsequences: false)
            guard parts.count == 4,
                  let iterations = UInt32(parts[1]),
                  iterations >= 10_000 else {
                return (false, false)
            }
            let storedSalt = String(parts[2])
            let expectedHex = String(parts[3])
            let candidateHex = pbkdf2Hex(
                password: password,
                saltData: Data(storedSalt.utf8),
                iterations: iterations,
                keyLength: max(16, expectedHex.count / 2)
            )
            let matched = constantTimeEqual(candidateHex, expectedHex)
            return (matched, false)
        }

        // Tương thích ngược các tài khoản SHA-256 1 vòng cũ để tự động nâng cấp lên PBKDF2 khi đăng nhập thành công
        let legacyDigest = SHA256.hash(data: Data("\(saltHex):\(password)".utf8))
        let legacyHex = legacyDigest.map { String(format: "%02x", $0) }.joined()
        let matched = constantTimeEqual(legacyHex, storedHash)
        return (matched, matched)
    }

    public static func constantTimeEqual(_ lhs: String, _ rhs: String) -> Bool {
        let lhsBytes = Array(lhs.utf8)
        let rhsBytes = Array(rhs.utf8)
        guard lhsBytes.count == rhsBytes.count else {
            return false
        }
        var diff: UInt8 = 0
        for idx in lhsBytes.indices {
            diff |= lhsBytes[idx] ^ rhsBytes[idx]
        }
        return diff == 0
    }

    private static func pbkdf2Hex(
        password: String,
        saltData: Data,
        iterations: UInt32,
        keyLength: Int
    ) -> String {
        let passwordData = Data(password.utf8)
        var derivedBytes = [UInt8](repeating: 0, count: keyLength)

        let status: Int32 = passwordData.withUnsafeBytes { passRaw in
            saltData.withUnsafeBytes { saltRaw in
                let passPtr = passRaw.bindMemory(to: Int8.self).baseAddress
                let saltPtr = saltRaw.bindMemory(to: UInt8.self).baseAddress
                return CCKeyDerivationPBKDF(
                    CCPBKDFAlgorithm(kCCPBKDF2),
                    passPtr,
                    passwordData.count,
                    saltPtr,
                    saltData.count,
                    CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                    iterations,
                    &derivedBytes,
                    keyLength
                )
            }
        }

        if status == kCCSuccess {
            return derivedBytes.map { String(format: "%02x", $0) }.joined()
        }

        // Dự phòng an toàn nhiều vòng HMAC-SHA256 nếu CCKeyDerivationPBKDF lỗi bất thường
        var block = Data()
        let key = SymmetricKey(data: passwordData)
        var u = Data(HMAC<SHA256>.authenticationCode(for: saltData + Data([0, 0, 0, 1]), using: key))
        var acc = [UInt8](u)
        for _ in 1..<iterations {
            u = Data(HMAC<SHA256>.authenticationCode(for: u, using: key))
            for i in acc.indices {
                acc[i] ^= u[i]
            }
        }
        block.append(contentsOf: acc.prefix(keyLength))
        return block.map { String(format: "%02x", $0) }.joined()
    }
}

/// Mã hóa chuẩn `application/x-www-form-urlencoded` (escape chặt `+`, `&`, `=`, `/`, `%`, khoảng trắng).
public enum ScrollingoFormURLEncoder {
    private static let unreservedCharacters = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
    )

    public static func encodeComponent(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: unreservedCharacters) ?? value
    }

    public static func encodeParameters(_ pairs: [(String, String)]) -> String {
        pairs
            .map { "\(encodeComponent($0.0))=\(encodeComponent($0.1))" }
            .joined(separator: "&")
    }
}
