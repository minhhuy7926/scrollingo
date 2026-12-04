import Foundation
import Combine
import SwiftData
import AuthenticationServices
import CryptoKit

private struct StoredEmailCredential: Codable, Sendable {
    var profile: AccountProfile
    var saltHex: String
    var passwordHashHex: String
}

private struct CachedAppleProfile: Codable, Sendable {
    let email: String?
    let displayName: String
}

/// Quản lý phiên tài khoản (Khách / Apple / Email / Username) và cô lập tiến độ an toàn khi chuyển tài khoản.
/// Luôn kiểm tra cấu hình thực tế của từng nhà cung cấp và tuyệt đối không giả lập thành công khi thiếu entitlement hoặc SDK.
@MainActor
public final class AccountSessionManager: NSObject, ObservableObject {
    public static let shared = AccountSessionManager()

    private let defaults: UserDefaults
    private let keychainStore: ScrollingoKeychainStore
    private let activeAccountStorageKey = "scrollingo_active_account_profile_v1"
    private let emailAccountsStorageKey = "scrollingo_email_accounts_registry_v1"
    private let appleCachedProfilesKey = "scrollingo_apple_cached_profiles_v1"
    private let rememberedAccountsKey = "scrollingo_remembered_accounts_v1"
    private let progressPrefix = "scrollingo_account_progress_v1_"
    private let workspacePrefix = "scrollingo_account_workspace_v2_"
    private let localMutationPrefix = "scrollingo_workspace_mutated_at_v1_"
    private let firebaseIdTokenPrefix = "scrollingo_firebase_idtoken_v1_"

    @Published public private(set) var currentAccount: AccountProfile
    @Published public private(set) var rememberedAccounts: [AccountProfile] = []
    @Published public private(set) var isAuthenticating: Bool = false
    @Published public private(set) var lastAuthError: AccountAuthError?
    @Published public private(set) var lastInfoMessage: String?

    private var appleContinuation: CheckedContinuation<Result<ASAuthorization, Error>, Never>?
    private var currentAppleRawNonce: String?

    public init(
        defaults: UserDefaults = .standard,
        keychainStore: ScrollingoKeychainStore? = nil
    ) {
        self.defaults = defaults
        self.keychainStore = keychainStore ?? ScrollingoKeychainStore.resolved(for: defaults)
        if let data = defaults.data(forKey: "scrollingo_active_account_profile_v1"),
           let saved = try? JSONDecoder().decode(AccountProfile.self, from: data) {
            self.currentAccount = saved
        } else {
            self.currentAccount = AccountProfile(
                id: "guest_local",
                provider: .guest,
                displayName: defaults.string(forKey: "userDisplayName") ?? "Người học Scrollingo",
                email: nil,
                username: nil
            )
        }
        if let rememberedData = defaults.data(forKey: rememberedAccountsKey),
           let decoded = try? JSONDecoder().decode([AccountProfile].self, from: rememberedData) {
            self.rememberedAccounts = decoded.filter { $0.provider != .guest }
        }
        super.init()
    }

    public static var isAppleSignInConfigured: Bool {
        // Kiểm tra cấu hình trong Info.plist (tương thích kiểm thử unit và hiển thị trạng thái Signing thực tế)
        if let entitlements = Bundle.main.object(forInfoDictionaryKey: "com.apple.developer.applesignin") as? [String],
           !entitlements.isEmpty {
            return true
        }
        return false
    }

    public static var appleMissingConfigurationDetails: String {
        "Thiếu capability 'Sign in with Apple' (com.apple.developer.applesignin) trong VocabShield.entitlements và Provisioning Profile."
    }

    public static var isGoogleSignInConfigured: Bool {
        ScrollingoFirebaseConfigService.shared.inspectConfiguration().isGoogleOAuthReady
    }

    public static func isFirebaseGoogleSignInConfigured(customPlistURL: URL? = nil) -> Bool {
        ScrollingoFirebaseConfigService.shared.inspectConfiguration(customPlistURL: customPlistURL).isGoogleOAuthReady
    }

    public static var googleMissingConfigurationDetails: String {
        "Thiếu tệp cấu hình Firebase (GoogleService-Info.plist / Asset FirebaseGoogleServiceInfo) hoặc URL Scheme OAuth trong Info.plist."
    }

    // MARK: - Email & Username Local Authentication (EduPetal Architecture)

    public static func isValidEmail(_ raw: String) -> Bool {
        ScrollingoAuthValidator.isValidEmailFormat(raw)
    }

    @discardableResult
    public func registerAccount(
        displayName rawName: String,
        username rawUsername: String,
        email rawEmail: String,
        password: String,
        confirmPassword: String,
        context: ModelContext
    ) -> Result<AccountProfile, AccountAuthError> {
        let cleanName = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanUsername = ScrollingoAuthValidator.normalizeUsername(rawUsername)
        let cleanEmail = ScrollingoAuthValidator.normalizeEmail(rawEmail)

        if let err = ScrollingoAuthValidator.validateDisplayName(cleanName) {
            let authErr = AccountAuthError.validation(field: .displayName, message: err)
            lastAuthError = authErr
            return .failure(authErr)
        }
        if let err = ScrollingoAuthValidator.validateUsername(cleanUsername) {
            let authErr = AccountAuthError.validation(field: .username, message: err)
            lastAuthError = authErr
            return .failure(authErr)
        }
        if let err = ScrollingoAuthValidator.validateEmail(cleanEmail) {
            let authErr = AccountAuthError.validation(field: .email, message: err)
            lastAuthError = authErr
            return .failure(authErr)
        }
        if let err = ScrollingoAuthValidator.validatePassword(password) {
            let authErr = AccountAuthError.validation(field: .password, message: err)
            lastAuthError = authErr
            return .failure(authErr)
        }
        if let err = ScrollingoAuthValidator.validateConfirmPassword(password, confirm: confirmPassword) {
            let authErr = AccountAuthError.validation(field: .confirmPassword, message: err)
            lastAuthError = authErr
            return .failure(authErr)
        }

        var registry = loadEmailRegistry()
        if registry.values.contains(where: { $0.profile.username?.lowercased() == cleanUsername }) {
            lastAuthError = .usernameAlreadyTaken
            return .failure(.usernameAlreadyTaken)
        }
        guard registry[cleanEmail] == nil else {
            lastAuthError = .accountAlreadyExists
            return .failure(.accountAlreadyExists)
        }

        let hashed = ScrollingoPasswordHasher.hashPassword(password)
        let profile = AccountProfile(
            id: "email_\(cleanEmail)",
            provider: .email,
            displayName: cleanName,
            email: cleanEmail,
            username: cleanUsername
        )
        registry[cleanEmail] = StoredEmailCredential(
            profile: profile,
            saltHex: hashed.saltHex,
            passwordHashHex: hashed.encodedHash
        )
        saveEmailRegistry(registry)

        switchActiveAccount(to: profile, context: context, carryGuestProgressIfNew: false)
        rememberAccount(profile)
        lastAuthError = nil
        lastInfoMessage = "Đã tạo tài khoản @\(cleanUsername)."
        return .success(profile)
    }

    @discardableResult
    public func registerEmailAccount(
        email rawEmail: String,
        password: String,
        displayName rawName: String,
        context: ModelContext
    ) -> Result<AccountProfile, AccountAuthError> {
        let cleanEmail = ScrollingoAuthValidator.normalizeEmail(rawEmail)
        guard Self.isValidEmail(cleanEmail) else {
            lastAuthError = .invalidEmail
            return .failure(.invalidEmail)
        }
        guard password.count >= 8 else {
            lastAuthError = .weakPassword
            return .failure(.weakPassword)
        }
        if let err = ScrollingoAuthValidator.validatePassword(password) {
            let authErr = AccountAuthError.validation(field: .password, message: err)
            lastAuthError = authErr
            return .failure(authErr)
        }

        var registry = loadEmailRegistry()
        guard registry[cleanEmail] == nil else {
            lastAuthError = .accountAlreadyExists
            return .failure(.accountAlreadyExists)
        }

        let hashed = ScrollingoPasswordHasher.hashPassword(password)
        let fallbackName = String(cleanEmail.split(separator: "@").first ?? "Người học")
        let cleanName = rawName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? fallbackName : rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let profile = AccountProfile(
            id: "email_\(cleanEmail)",
            provider: .email,
            displayName: cleanName,
            email: cleanEmail,
            username: nil
        )
        registry[cleanEmail] = StoredEmailCredential(
            profile: profile,
            saltHex: hashed.saltHex,
            passwordHashHex: hashed.encodedHash
        )
        saveEmailRegistry(registry)

        // Tài khoản mới tạo luôn khởi đầu workspace sạch độc lập (không trộn bộ từ/tiến độ của Khách hay tài khoản khác)
        switchActiveAccount(to: profile, context: context, carryGuestProgressIfNew: false)
        rememberAccount(profile)
        lastAuthError = nil
        lastInfoMessage = "Đã tạo và đăng nhập tài khoản \(cleanEmail)."
        return .success(profile)
    }

    @discardableResult
    public func signInWithIdentifier(
        _ rawIdentifier: String,
        password: String,
        context: ModelContext
    ) -> Result<AccountProfile, AccountAuthError> {
        if let err = ScrollingoAuthValidator.validateLoginIdentifier(rawIdentifier) {
            let authErr = AccountAuthError.validation(field: .identifier, message: err)
            lastAuthError = authErr
            return .failure(authErr)
        }
        guard !password.isEmpty else {
            let authErr = AccountAuthError.validation(field: .password, message: "Vui lòng nhập mật khẩu.")
            lastAuthError = authErr
            return .failure(authErr)
        }

        var registry = loadEmailRegistry()
        let matchedKey: String?
        if ScrollingoAuthValidator.isEmailIdentifier(rawIdentifier) {
            let cleanEmail = ScrollingoAuthValidator.normalizeEmail(rawIdentifier)
            matchedKey = registry[cleanEmail] != nil ? cleanEmail : nil
        } else {
            let cleanUsername = ScrollingoAuthValidator.normalizeUsername(rawIdentifier)
            matchedKey = registry.first(where: { $0.value.profile.username?.lowercased() == cleanUsername })?.key
        }

        guard let key = matchedKey, var stored = registry[key] else {
            lastAuthError = .invalidCredentials
            return .failure(.invalidCredentials)
        }

        let verification = ScrollingoPasswordHasher.verifyPassword(
            password,
            saltHex: stored.saltHex,
            storedHash: stored.passwordHashHex
        )
        guard verification.isValid else {
            lastAuthError = .invalidCredentials
            return .failure(.invalidCredentials)
        }
        if verification.needsUpgrade {
            let upgraded = ScrollingoPasswordHasher.hashPassword(password)
            stored.saltHex = upgraded.saltHex
            stored.passwordHashHex = upgraded.encodedHash
            registry[key] = stored
            saveEmailRegistry(registry)
        }

        switchActiveAccount(to: stored.profile, context: context, carryGuestProgressIfNew: false)
        rememberAccount(stored.profile)
        lastAuthError = nil
        lastInfoMessage = "Đã đăng nhập với \(stored.profile.primaryAccountLabel)."
        return .success(stored.profile)
    }

    @discardableResult
    public func signInWithEmail(
        email rawEmail: String,
        password: String,
        context: ModelContext
    ) -> Result<AccountProfile, AccountAuthError> {
        let cleanEmail = ScrollingoAuthValidator.normalizeEmail(rawEmail)
        guard Self.isValidEmail(cleanEmail) else {
            lastAuthError = .invalidEmail
            return .failure(.invalidEmail)
        }
        var registry = loadEmailRegistry()
        guard var stored = registry[cleanEmail] else {
            lastAuthError = .invalidCredentials
            return .failure(.invalidCredentials)
        }
        let verification = ScrollingoPasswordHasher.verifyPassword(
            password,
            saltHex: stored.saltHex,
            storedHash: stored.passwordHashHex
        )
        guard verification.isValid else {
            lastAuthError = .invalidCredentials
            return .failure(.invalidCredentials)
        }
        if verification.needsUpgrade {
            let upgraded = ScrollingoPasswordHasher.hashPassword(password)
            stored.saltHex = upgraded.saltHex
            stored.passwordHashHex = upgraded.encodedHash
            registry[cleanEmail] = stored
            saveEmailRegistry(registry)
        }
        switchActiveAccount(to: stored.profile, context: context, carryGuestProgressIfNew: false)
        rememberAccount(stored.profile)
        lastAuthError = nil
        lastInfoMessage = "Đã đăng nhập với tài khoản \(cleanEmail)."
        return .success(stored.profile)
    }

    @discardableResult
    public func claimUsernameForEmailAccount(
        email rawEmail: String,
        password: String,
        username rawUsername: String,
        context: ModelContext
    ) -> Result<AccountProfile, AccountAuthError> {
        let cleanEmail = ScrollingoAuthValidator.normalizeEmail(rawEmail)
        let cleanUsername = ScrollingoAuthValidator.normalizeUsername(rawUsername)

        if let err = ScrollingoAuthValidator.validateEmail(cleanEmail) {
            let authErr = AccountAuthError.validation(field: .email, message: err)
            lastAuthError = authErr
            return .failure(authErr)
        }
        guard !password.isEmpty else {
            let authErr = AccountAuthError.validation(field: .password, message: "Vui lòng nhập mật khẩu hiện tại.")
            lastAuthError = authErr
            return .failure(authErr)
        }
        if let err = ScrollingoAuthValidator.validateUsername(cleanUsername) {
            let authErr = AccountAuthError.validation(field: .username, message: err)
            lastAuthError = authErr
            return .failure(authErr)
        }

        var registry = loadEmailRegistry()
        guard var stored = registry[cleanEmail] else {
            lastAuthError = .invalidCredentials
            return .failure(.invalidCredentials)
        }
        let verification = ScrollingoPasswordHasher.verifyPassword(
            password,
            saltHex: stored.saltHex,
            storedHash: stored.passwordHashHex
        )
        guard verification.isValid else {
            lastAuthError = .invalidCredentials
            return .failure(.invalidCredentials)
        }
        if verification.needsUpgrade {
            let upgraded = ScrollingoPasswordHasher.hashPassword(password)
            stored.saltHex = upgraded.saltHex
            stored.passwordHashHex = upgraded.encodedHash
        }

        if let takenOwner = registry.values.first(where: { $0.profile.username?.lowercased() == cleanUsername }),
           takenOwner.profile.id != stored.profile.id {
            lastAuthError = .usernameAlreadyTaken
            return .failure(.usernameAlreadyTaken)
        }

        stored.profile.username = cleanUsername
        registry[cleanEmail] = stored
        saveEmailRegistry(registry)

        // Bảo toàn nguyên `id` ("email_\(cleanEmail)") nên mọi tiến độ từ vựng được giữ nguyên vẹn
        switchActiveAccount(to: stored.profile, context: context, carryGuestProgressIfNew: false)
        rememberAccount(stored.profile)
        lastAuthError = nil
        lastInfoMessage = "Đã thiết lập tên người dùng @\(cleanUsername)."
        return .success(stored.profile)
    }

    @discardableResult
    public func changePassword(
        currentPassword: String,
        newPassword: String,
        confirmPassword: String
    ) -> Result<String, AccountAuthError> {
        guard currentAccount.provider == .email,
              let cleanEmail = currentAccount.email.map({ ScrollingoAuthValidator.normalizeEmail($0) }) else {
            let authErr = AccountAuthError.validation(field: .general, message: "Tính năng đổi mật khẩu áp dụng cho tài khoản Email / Tên người dùng.")
            lastAuthError = authErr
            return .failure(authErr)
        }

        guard !currentPassword.isEmpty else {
            let authErr = AccountAuthError.validation(field: .currentPassword, message: "Vui lòng nhập mật khẩu hiện tại.")
            lastAuthError = authErr
            return .failure(authErr)
        }
        if let err = ScrollingoAuthValidator.validatePassword(newPassword) {
            let authErr = AccountAuthError.validation(field: .newPassword, message: err)
            lastAuthError = authErr
            return .failure(authErr)
        }
        if let err = ScrollingoAuthValidator.validateConfirmPassword(newPassword, confirm: confirmPassword) {
            let authErr = AccountAuthError.validation(field: .confirmNewPassword, message: err)
            lastAuthError = authErr
            return .failure(authErr)
        }

        var registry = loadEmailRegistry()
        guard var stored = registry[cleanEmail] else {
            let authErr = AccountAuthError.validation(field: .currentPassword, message: "Mật khẩu hiện tại chưa chính xác.")
            lastAuthError = authErr
            return .failure(authErr)
        }
        let verification = ScrollingoPasswordHasher.verifyPassword(
            currentPassword,
            saltHex: stored.saltHex,
            storedHash: stored.passwordHashHex
        )
        guard verification.isValid else {
            let authErr = AccountAuthError.validation(field: .currentPassword, message: "Mật khẩu hiện tại chưa chính xác.")
            lastAuthError = authErr
            return .failure(authErr)
        }

        let upgraded = ScrollingoPasswordHasher.hashPassword(newPassword)
        stored.saltHex = upgraded.saltHex
        stored.passwordHashHex = upgraded.encodedHash
        registry[cleanEmail] = stored
        saveEmailRegistry(registry)

        lastAuthError = nil
        lastInfoMessage = "Đã cập nhật mật khẩu mới."
        return .success("Đã cập nhật mật khẩu mới thành công.")
    }

    public func recordLocalWorkspaceMutation(for ownerId: String? = nil, at date: Date = Date()) {
        let resolvedID = ownerId ?? currentAccount.id
        guard !resolvedID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        defaults.set(date, forKey: localMutationPrefix + resolvedID)
    }

    public func lastLocalWorkspaceMutationDate(for ownerId: String) -> Date? {
        defaults.object(forKey: localMutationPrefix + ownerId) as? Date
    }

    public func updateActiveDisplayName(_ rawName: String) {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 80 else { return }
        var updated = currentAccount
        updated.displayName = trimmed
        currentAccount = updated
        if let encoded = try? JSONEncoder().encode(updated) {
            defaults.set(encoded, forKey: activeAccountStorageKey)
        }
        defaults.set(trimmed, forKey: "userDisplayName")
        recordLocalWorkspaceMutation(for: updated.id)

        if updated.provider == .email, let email = updated.email {
            let cleanEmail = ScrollingoAuthValidator.normalizeEmail(email)
            var registry = loadEmailRegistry()
            if var stored = registry[cleanEmail] {
                stored.profile.displayName = trimmed
                registry[cleanEmail] = stored
                saveEmailRegistry(registry)
            }
        }
        if updated.provider != .guest {
            rememberAccount(updated)
        }
    }

    public func requestEmailPasswordReset(email rawEmail: String) -> Result<String, AccountAuthError> {
        let cleanEmail = ScrollingoAuthValidator.normalizeEmail(rawEmail)
        guard Self.isValidEmail(cleanEmail) else {
            lastAuthError = .invalidEmail
            return .failure(.invalidEmail)
        }
        let registry = loadEmailRegistry()
        guard registry[cleanEmail] != nil else {
            lastAuthError = .invalidCredentials
            return .failure(.invalidCredentials)
        }
        let msg = "Khôi phục mật khẩu qua email cần backend xác thực từ xa (chưa cấu hình trong bản offline này)."
        lastAuthError = .providerNotConfigured(provider: "Khôi phục mật khẩu Email", missingDetails: "Chưa cấu hình máy chủ gửi email khôi phục.")
        lastInfoMessage = msg
        return .failure(.providerNotConfigured(provider: "Khôi phục mật khẩu Email", missingDetails: "Chưa cấu hình máy chủ gửi email khôi phục."))
    }

    // MARK: - Native Sign in with Apple (Nonce SHA-256 + Profile Caching)

    /// Tạo nonce mật mã SHA-256 cho `SignInWithAppleButton(.signIn)` giống `UserSessionManager` của EduPetal.
    public func prepareAppleSignInNonce() -> String {
        let rawNonce = Self.randomNonceString()
        currentAppleRawNonce = rawNonce
        return sha256Hex(rawNonce)
    }

    @discardableResult
    public func handleAppleSignInCompletion(
        userIdentifier: String,
        email: String?,
        fullName: PersonNameComponents?,
        identityToken: Data? = nil,
        context: ModelContext
    ) -> Result<AccountProfile, AccountAuthError> {
        let trimmedId = userIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedId.isEmpty else {
            let err = AccountAuthError.invalidCredentials
            lastAuthError = err
            return .failure(err)
        }

        let rawNonceSnapshot = currentAppleRawNonce
        let subComponent = Self.sanitizeIdentifier(trimmedId)
        let appleUserId = "apple_\(subComponent)"
        let cached = loadCachedAppleProfile(for: subComponent)

        var formattedName = ""
        if let fullName {
            let formatter = PersonNameComponentsFormatter()
            let str = formatter.string(from: fullName).trimmingCharacters(in: .whitespacesAndNewlines)
            if !str.isEmpty {
                formattedName = str
            } else {
                let parts = [fullName.familyName, fullName.givenName].compactMap { $0 }.filter { !$0.isEmpty }
                formattedName = parts.joined(separator: " ")
            }
        }

        let cleanEmail = email?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let resolvedEmail: String?
        if let cleanEmail, !cleanEmail.isEmpty {
            resolvedEmail = cleanEmail
        } else {
            resolvedEmail = cached?.email
        }

        let resolvedName: String
        if !formattedName.isEmpty {
            resolvedName = formattedName
        } else if let cached, !cached.displayName.isEmpty {
            resolvedName = cached.displayName
        } else if let resolvedEmail, let prefix = resolvedEmail.split(separator: "@").first, !prefix.isEmpty {
            resolvedName = String(prefix)
        } else {
            resolvedName = "Người dùng Apple"
        }

        saveCachedAppleProfile(CachedAppleProfile(email: resolvedEmail, displayName: resolvedName), for: subComponent)

        let profile = AccountProfile(
            id: appleUserId,
            provider: .apple,
            displayName: resolvedName,
            email: resolvedEmail,
            username: nil
        )
        currentAppleRawNonce = nil
        switchActiveAccount(to: profile, context: context, carryGuestProgressIfNew: false)
        rememberAccount(profile)
        lastAuthError = nil
        lastInfoMessage = "Đã đăng nhập với Apple ID."

        // Đồng bộ Apple ID Token lên Firebase Auth (scrollingo-d0814) không chặn trải nghiệm offline
        if let tokenData = identityToken,
           let idToken = String(data: tokenData, encoding: .utf8),
           !idToken.isEmpty,
           let runtimeConfig = ScrollingoFirebaseConfigService.shared.loadRuntimeOAuthConfig() {
            Task.detached(priority: .utility) {
                await ScrollingoGoogleOAuthService.syncAppleCredentialWithFirebase(
                    ownerId: appleUserId,
                    idToken: idToken,
                    rawNonce: rawNonceSnapshot,
                    config: runtimeConfig
                )
            }
        }

        return .success(profile)
    }

    public func signInWithApple(context: ModelContext) async -> Result<AccountProfile, AccountAuthError> {
        guard Self.isAppleSignInConfigured else {
            let err = AccountAuthError.providerNotConfigured(
                provider: "Đăng nhập Apple",
                missingDetails: Self.appleMissingConfigurationDetails
            )
            lastAuthError = err
            return .failure(err)
        }

        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = [.fullName, .email]
        request.nonce = prepareAppleSignInNonce()
        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = self

        let authResult: Result<ASAuthorization, Error> = await withCheckedContinuation { continuation in
            self.appleContinuation = continuation
            controller.performRequests()
        }

        switch authResult {
        case .success(let auth):
            guard let credential = auth.credential as? ASAuthorizationAppleIDCredential else {
                let err = AccountAuthError.invalidCredentials
                lastAuthError = err
                return .failure(err)
            }
            return handleAppleSignInCompletion(
                userIdentifier: credential.user,
                email: credential.email,
                fullName: credential.fullName,
                identityToken: credential.identityToken,
                context: context
            )

        case .failure(let error):
            let mapped = Self.mapAuthorizationError(error)
            lastAuthError = mapped
            return .failure(mapped)
        }
    }

    @discardableResult
    public func completeGoogleSignIn(
        googleSubjectId: String,
        email rawEmail: String,
        displayName rawDisplayName: String,
        firebaseIdToken: String? = nil,
        firebaseLocalId: String? = nil,
        firebaseRefreshToken: String? = nil,
        context: ModelContext
    ) -> Result<AccountProfile, AccountAuthError> {
        let cleanEmail = ScrollingoAuthValidator.normalizeEmail(rawEmail)
        guard ScrollingoAuthValidator.isValidEmailFormat(cleanEmail) else {
            lastAuthError = .invalidEmail
            return .failure(.invalidEmail)
        }

        let trimmedSub = googleSubjectId.trimmingCharacters(in: .whitespacesAndNewlines)
        let subComponent = trimmedSub.isEmpty
            ? sha256Hex("google:\(cleanEmail)")
            : Self.sanitizeIdentifier(trimmedSub)
        let googleId = "google_\(subComponent)"

        let cleanName = rawDisplayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackName = String(cleanEmail.split(separator: "@").first ?? "Người dùng Google")
        let resolvedName = cleanName.isEmpty ? fallbackName : cleanName

        let profile = AccountProfile(
            id: googleId,
            provider: .google,
            displayName: resolvedName,
            email: cleanEmail,
            username: nil
        )
        if let token = firebaseIdToken, !token.isEmpty {
            defaults.removeObject(forKey: firebaseIdTokenPrefix + googleId)
            let uid = (firebaseLocalId?.isEmpty == false ? firebaseLocalId! : subComponent)
            if !uid.isEmpty {
                ScrollingoCloudSyncService.shared.saveFirebaseSession(
                    ownerId: googleId,
                    uid: uid,
                    idToken: token,
                    refreshToken: firebaseRefreshToken
                )
            }
        }
        switchActiveAccount(to: profile, context: context, carryGuestProgressIfNew: false)
        rememberAccount(profile)
        lastAuthError = nil
        lastInfoMessage = "Đã đăng nhập với Google (\(cleanEmail))."
        return .success(profile)
    }

    public func signInWithGoogle(
        context: ModelContext,
        customPlistURL: URL? = nil
    ) async -> Result<AccountProfile, AccountAuthError> {
        guard let runtimeConfig = ScrollingoFirebaseConfigService.shared.loadRuntimeOAuthConfig(customPlistURL: customPlistURL) else {
            let err = AccountAuthError.providerNotConfigured(
                provider: "Đăng nhập Google",
                missingDetails: Self.googleMissingConfigurationDetails
            )
            lastAuthError = err
            return .failure(err)
        }

        isAuthenticating = true
        lastAuthError = nil
        defer { isAuthenticating = false }

        do {
            let oauthProfile = try await ScrollingoGoogleOAuthService.shared.authenticateWithGoogle(config: runtimeConfig)
            return completeGoogleSignIn(
                googleSubjectId: oauthProfile.googleSubjectId,
                email: oauthProfile.email,
                displayName: oauthProfile.displayName,
                firebaseIdToken: oauthProfile.firebaseIdToken,
                firebaseLocalId: oauthProfile.firebaseLocalId,
                firebaseRefreshToken: oauthProfile.firebaseRefreshToken,
                context: context
            )
        } catch let oauthErr as ScrollingoGoogleOAuthError {
            switch oauthErr {
            case .cancelledByUser:
                lastAuthError = .userCancelled
                return .failure(.userCancelled)
            case .alreadyInProgress:
                let err = AccountAuthError.validation(field: .general, message: "Phiên đăng nhập Google đang mở, vui lòng hoàn tất.")
                lastAuthError = err
                return .failure(err)
            case .missingFirebaseConfig:
                let err = AccountAuthError.providerNotConfigured(
                    provider: "Đăng nhập Google",
                    missingDetails: Self.googleMissingConfigurationDetails
                )
                lastAuthError = err
                return .failure(err)
            default:
                let err = AccountAuthError.validation(field: .general, message: oauthErr.localizedDescription)
                lastAuthError = err
                return .failure(err)
            }
        } catch let urlErr as URLError {
            if urlErr.code == .notConnectedToInternet || urlErr.code == .networkConnectionLost || urlErr.code == .timedOut {
                lastAuthError = .networkUnavailable
                return .failure(.networkUnavailable)
            }
            let err = AccountAuthError.validation(field: .general, message: urlErr.localizedDescription)
            lastAuthError = err
            return .failure(err)
        } catch {
            let err = AccountAuthError.validation(field: .general, message: error.localizedDescription)
            lastAuthError = err
            return .failure(err)
        }
    }

    public func requestEmailPasswordResetAsync(email rawEmail: String) async -> Result<String, AccountAuthError> {
        let cleanEmail = ScrollingoAuthValidator.normalizeEmail(rawEmail)
        guard Self.isValidEmail(cleanEmail) else {
            lastAuthError = .invalidEmail
            return .failure(.invalidEmail)
        }

        guard let runtimeConfig = ScrollingoFirebaseConfigService.shared.loadRuntimeOAuthConfig() else {
            return requestEmailPasswordReset(email: cleanEmail)
        }

        guard let endpoint = URL(string: "https://identitytoolkit.googleapis.com/v1/accounts:sendOobCode?key=\(runtimeConfig.apiKey)") else {
            let err = AccountAuthError.validation(field: .general, message: "Không thể khởi tạo yêu cầu khôi phục mật khẩu.")
            lastAuthError = err
            return .failure(err)
        }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(runtimeConfig.bundleId, forHTTPHeaderField: "X-Ios-Bundle-Identifier")

        let payload: [String: Any] = [
            "requestType": "PASSWORD_RESET",
            "email": cleanEmail
        ]
        guard let body = try? JSONSerialization.data(withJSONObject: payload) else {
            let err = AccountAuthError.validation(field: .general, message: "Không thể đóng gói yêu cầu khôi phục.")
            lastAuthError = err
            return .failure(err)
        }
        request.httpBody = body

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                lastAuthError = .networkUnavailable
                return .failure(.networkUnavailable)
            }
            if (200...299).contains(http.statusCode) {
                let msg = "Nếu email \(cleanEmail) đã đăng ký trên Firebase, liên kết đặt lại mật khẩu đã được gửi."
                lastAuthError = nil
                lastInfoMessage = msg
                return .success(msg)
            }
            let json = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
            let errObj = json["error"] as? [String: Any]
            let code = (errObj?["message"] as? String) ?? ""
            if code.contains("OPERATION_NOT_ALLOWED") {
                let msg = "Nhà cung cấp Email/Mật khẩu chưa được bật trong Firebase Console (\(runtimeConfig.projectId)). Tài khoản local trên máy có thể dùng mục Đổi mật khẩu trong Cài đặt, hoặc đăng nhập Google / Apple."
                let err = AccountAuthError.providerNotConfigured(provider: "Firebase Email Reset", missingDetails: msg)
                lastAuthError = err
                return .failure(err)
            }
            let neutralMsg = "Nếu email hợp lệ trên hệ thống Firebase, hướng dẫn đặt lại mật khẩu sẽ được gửi tới hộp thư của bạn."
            lastAuthError = nil
            lastInfoMessage = neutralMsg
            return .success(neutralMsg)
        } catch let urlErr as URLError {
            if urlErr.code == .notConnectedToInternet || urlErr.code == .networkConnectionLost || urlErr.code == .timedOut {
                lastAuthError = .networkUnavailable
                return .failure(.networkUnavailable)
            }
            let err = AccountAuthError.validation(field: .general, message: urlErr.localizedDescription)
            lastAuthError = err
            return .failure(err)
        } catch {
            let err = AccountAuthError.validation(field: .general, message: error.localizedDescription)
            lastAuthError = err
            return .failure(err)
        }
    }

    public static func mapAppleSignInButtonError(_ error: Error) -> AccountAuthError {
        if let authError = error as? ASAuthorizationError {
            switch authError.code {
            case .canceled:
                return .userCancelled
            case .unknown, .notHandled, .invalidResponse:
                return .appleCapabilityNotProvisioned
            default:
                break
            }
        }
        let nsErr = error as NSError
        if nsErr.domain == ASAuthorizationError.errorDomain {
            if nsErr.code == ASAuthorizationError.canceled.rawValue {
                return .userCancelled
            }
            if nsErr.code == ASAuthorizationError.unknown.rawValue
                || nsErr.code == ASAuthorizationError.notHandled.rawValue
                || nsErr.code == ASAuthorizationError.invalidResponse.rawValue {
                return .appleCapabilityNotProvisioned
            }
        }
        if nsErr.domain == NSURLErrorDomain {
            return .networkUnavailable
        }
        return .providerNotConfigured(provider: "Đăng nhập Apple", missingDetails: error.localizedDescription)
    }

    public static func mapAuthorizationError(_ error: Error) -> AccountAuthError {
        let nsErr = error as NSError
        if nsErr.domain == ASAuthorizationError.errorDomain,
           nsErr.code == ASAuthorizationError.canceled.rawValue {
            return .userCancelled
        }
        if nsErr.domain == NSURLErrorDomain {
            return .networkUnavailable
        }
        return .providerNotConfigured(provider: "Đăng nhập Apple", missingDetails: error.localizedDescription)
    }

    // MARK: - Sign Out & Account-Scoped Progress Switching

    public func signOut(context: ModelContext) {
        let guestProfile = AccountProfile(
            id: "guest_local",
            provider: .guest,
            displayName: "Người học Scrollingo",
            email: nil,
            username: nil
        )
        switchActiveAccount(to: guestProfile, context: context, carryGuestProgressIfNew: false)
        lastAuthError = nil
        lastInfoMessage = "Đã đăng xuất về chế độ Khách trên thiết bị."
    }

    /// Xóa vĩnh viễn tài khoản đang đăng nhập cùng toàn bộ dữ liệu học tập, avatar, phiên làm việc và thông tin ghi nhớ (App Store Guideline 5.1.1(v)).
    @discardableResult
    public func deleteActiveAccount(
        context: ModelContext,
        avatarService: AvatarStorageService = .shared,
        cloudSyncService: ScrollingoCloudSyncService? = nil
    ) async -> Result<String, AccountAuthError> {
        let target = currentAccount
        guard target.provider != .guest else {
            let err = AccountAuthError.validation(field: .general, message: "Chế độ Khách không có tài khoản đăng nhập để xóa.")
            lastAuthError = err
            return .failure(err)
        }

        let resolvedCloudSync = cloudSyncService ?? .shared
        let storedSession = resolvedCloudSync.loadFirebaseSession(for: target.id)
        let legacyToken = defaults.string(forKey: firebaseIdTokenPrefix + target.id)
        let sessionToDelete: ScrollingoFirebaseUserSession? = storedSession ?? legacyToken.flatMap { token in
            let cleanToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanToken.isEmpty else { return nil }
            return ScrollingoFirebaseUserSession(uid: target.id, idToken: cleanToken, refreshToken: nil)
        }

        var deletedRemote = false
        if let sessionToDelete,
           let runtimeConfig = ScrollingoFirebaseConfigService.shared.loadRuntimeOAuthConfig() {
            let appleRevokeURL: URL?
            if target.provider == .apple,
               let rawURL = Bundle.main.object(forInfoDictionaryKey: "ScrollingoAppleRevokeEndpoint") as? String {
                appleRevokeURL = URL(string: rawURL.trimmingCharacters(in: .whitespacesAndNewlines))
            } else {
                appleRevokeURL = nil
            }
            do {
                try await resolvedCloudSync.deleteRemoteAccountAndData(
                    ownerId: target.id,
                    session: sessionToDelete,
                    runtimeConfig: runtimeConfig,
                    appleRevokeEndpointURL: appleRevokeURL
                )
                deletedRemote = true
            } catch {
                let err = AccountAuthError.validation(field: .general, message: error.localizedDescription)
                lastAuthError = err
                return .failure(err)
            }
        }

        // Xóa khỏi danh bạ đăng nhập Email trên thiết bị (nếu là tài khoản Email)
        var registry = loadEmailRegistry()
        let normalizedTargetEmail = target.email.map { ScrollingoAuthValidator.normalizeEmail($0) }
        let keysToRemove = registry.keys.filter { key in
            guard let cred = registry[key] else { return false }
            if cred.profile.id == target.id { return true }
            if let email = normalizedTargetEmail, key == email { return true }
            return false
        }
        if !keysToRemove.isEmpty {
            for key in keysToRemove {
                registry.removeValue(forKey: key)
            }
            saveEmailRegistry(registry)
        }

        // Xóa cache hồ sơ Sign in with Apple
        if target.provider == .apple,
           let data = defaults.data(forKey: appleCachedProfilesKey),
           var dict = try? JSONDecoder().decode([String: CachedAppleProfile].self, from: data) {
            let rawSub = target.id.hasPrefix("apple_") ? String(target.id.dropFirst(6)) : target.id
            dict.removeValue(forKey: rawSub)
            dict.removeValue(forKey: target.id)
            if let encoded = try? JSONEncoder().encode(dict) {
                defaults.set(encoded, forKey: appleCachedProfilesKey)
            }
        }

        // Gỡ khỏi danh sách tài khoản gần đây & xóa toàn bộ snapshot/tùy chọn theo ownerId
        let remainingRemembered = rememberedAccounts.filter { $0.id != target.id }
        rememberedAccounts = remainingRemembered
        if let data = try? JSONEncoder().encode(remainingRemembered) {
            defaults.set(data, forKey: rememberedAccountsKey)
        }

        defaults.removeObject(forKey: workspacePrefix + target.id)
        defaults.removeObject(forKey: progressPrefix + target.id)
        defaults.removeObject(forKey: localMutationPrefix + target.id)
        defaults.removeObject(forKey: firebaseIdTokenPrefix + target.id)
        defaults.removeObject(forKey: "scrollingo.onboarding.status.\(target.id)")
        defaults.removeObject(forKey: "scrollingo.onboarding.v2_evaluated.\(target.id)")
        defaults.removeObject(forKey: "scrollingo.tour.status.\(target.id)")

        resolvedCloudSync.clearFirebaseSession(for: target.id)
        avatarService.deleteAllAvatars(for: target.id)

        let guestProfile = AccountProfile(
            id: "guest_local",
            provider: .guest,
            displayName: "Người học Scrollingo",
            email: nil,
            username: nil
        )
        switchActiveAccount(
            to: guestProfile,
            context: context,
            carryGuestProgressIfNew: false,
            skipSavingOutgoingWorkspace: true
        )

        let message = deletedRemote
            ? "Đã xóa vĩnh viễn tài khoản và toàn bộ dữ liệu liên quan."
            : "Đã xóa tài khoản và toàn bộ dữ liệu trên thiết bị."
        lastAuthError = nil
        lastInfoMessage = message
        return .success(message)
    }

    /// Lưu toàn bộ workspace hiện tại (bộ từ của tôi, bộ từ tự tạo, từ tự thêm, tiến độ từ vựng, lịch sử ôn tập/streak, phiên đang học & tùy chọn cá nhân)
    /// vào hồ sơ đang đăng nhập trước khi nạp workspace riêng của tài khoản đích.
    public func switchActiveAccount(
        to target: AccountProfile,
        context: ModelContext,
        carryGuestProgressIfNew: Bool = false,
        skipSavingOutgoingWorkspace: Bool = false
    ) {
        let now = Date()
        let allWords = (try? context.fetch(FetchDescriptor<VocabularyWord>())) ?? []
        let allTopics = (try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
        let allReviews = (try? context.fetch(FetchDescriptor<ReviewRecord>())) ?? []

        // Cùng một tài khoản -> cập nhật hồ sơ, lưu snapshot và làm mới thống kê mà không xóa dữ liệu đang mở
        if target.id == currentAccount.id {
            saveWorkspaceSnapshot(
                forAccountID: target.id,
                words: allWords,
                topics: allTopics,
                reviews: allReviews
            )
            currentAccount = target
            if let encoded = try? JSONEncoder().encode(target) {
                defaults.set(encoded, forKey: activeAccountStorageKey)
            }
            defaults.set(target.displayName, forKey: "userDisplayName")
            VocabularyStatisticsService.shared.refreshIfNeeded(context: context, force: true)
            NotificationCenter.default.post(name: .scrollingoAccountDidChange, object: target.id)
            return
        }

        // Bước 1: Lưu toàn bộ workspace của tài khoản sắp rời đi (trừ khi đang xóa vĩnh viễn tài khoản đó)
        if !skipSavingOutgoingWorkspace {
            saveWorkspaceSnapshot(
                forAccountID: currentAccount.id,
                words: allWords,
                topics: allTopics,
                reviews: allReviews
            )
        }

        let existingTargetWorkspace = loadWorkspaceSnapshot(forAccountID: target.id)
        let existingLegacyProgress = loadLegacyProgressSnapshots(forAccountID: target.id)
        let hasExistingTargetData = (existingTargetWorkspace != nil || existingLegacyProgress != nil)

        if !hasExistingTargetData && carryGuestProgressIfNew {
            saveWorkspaceSnapshot(
                forAccountID: target.id,
                words: allWords,
                topics: allTopics,
                reviews: allReviews
            )
        } else {
            // Bước 2: Gỡ sạch dữ liệu riêng của tài khoản cũ trước khi nạp workspace tài khoản đích
            for review in allReviews {
                review.word = nil
                context.delete(review)
            }

            let customTopics = allTopics.filter { !$0.isBuiltIn && !$0.isForumFlashCollection }
            let customOnlyWords = allWords.filter { isExclusiveCustomWord($0) }

            for word in customOnlyWords {
                word.topics = []
                context.delete(word)
            }
            for topic in customTopics {
                topic.words = []
                context.delete(topic)
            }
            ActiveLearningSessionStore.clear(defaults: defaults)

            if let workspace = existingTargetWorkspace {
                // Bước 3A: Khôi phục đầy đủ workspace V2 đã lưu của tài khoản đích
                restoreWorkspace(workspace, words: allWords, topics: allTopics, context: context, now: now)
            } else if let legacyProgress = existingLegacyProgress {
                // Tương thích dữ liệu snapshot V1 cũ
                let remainingBuiltInTopics = ((try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? [])
                    .filter { $0.isBuiltIn || $0.isForumFlashCollection }
                for topic in remainingBuiltInTopics {
                    applyFreshDefaultCollectionState(to: topic)
                }
                let remainingWords = (try? context.fetch(FetchDescriptor<VocabularyWord>())) ?? []
                applyWordProgressMap(legacyProgress, to: remainingWords, now: now)
                applyPreferences(.cleanDefaults)
            } else {
                // Bước 3B: Tài khoản hoàn toàn mới -> khởi tạo trắng toàn bộ bộ từ, tiến độ, streak & tùy chọn
                let remainingBuiltInTopics = ((try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? [])
                    .filter { $0.isBuiltIn || $0.isForumFlashCollection }
                for topic in remainingBuiltInTopics {
                    applyFreshDefaultCollectionState(to: topic)
                }
                let remainingWords = (try? context.fetch(FetchDescriptor<VocabularyWord>())) ?? []
                applyWordProgressMap([:], to: remainingWords, now: now)
                applyPreferences(.cleanDefaults)
            }

            let topicsAfter = (try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
            for topic in topicsAfter {
                topic.recalculateCachedSummary(now: now)
            }
            try? context.save()
        }

        currentAccount = target
        if let encoded = try? JSONEncoder().encode(target) {
            defaults.set(encoded, forKey: activeAccountStorageKey)
        }
        defaults.set(target.displayName, forKey: "userDisplayName")
        AvatarStorageService.shared.clearMemoryCache()
        VocabularyStatisticsService.shared.refreshIfNeeded(context: context, force: true)
        NotificationCenter.default.post(name: .scrollingoAccountDidChange, object: target.id)
    }

    private func isExclusiveCustomWord(_ word: VocabularyWord) -> Bool {
        word.sourceName == nil
            && !word.topics.isEmpty
            && word.topics.allSatisfy { !$0.isBuiltIn && !$0.isForumFlashCollection }
    }

    private func builtInStableKey(for topic: VocabularyTopic) -> String {
        if let sid = topic.collectionStableID, !sid.isEmpty {
            return sid
        }
        return topic.name
    }

    private func applyFreshDefaultCollectionState(to topic: VocabularyTopic) {
        if topic.isForumFlashCollection {
            topic.isInMyLibrary = false
            topic.isEnabled = false
            topic.sortOrder = nil
            return
        }
        let isExploreInitial = (
            topic.name == "Communication"
                || topic.name == "Business"
                || topic.name == "IELTS / TOEIC"
        )
        topic.isInMyLibrary = !isExploreInitial
        topic.isEnabled = true
        topic.sortOrder = nil
    }

    private func applyWordProgressMap(
        _ targetSnapshots: [UUID: WordProgressRecordSnapshot],
        to words: [VocabularyWord],
        now: Date
    ) {
        for word in words {
            if let snap = targetSnapshots[word.id] {
                word.memoryLevelRaw = snap.memoryLevelRaw
                word.learningStatusRaw = snap.learningStatusRaw
                word.repetitionLevel = snap.repetitionLevel
                word.intervalDays = snap.intervalDays
                word.correctCount = snap.correctCount
                word.incorrectCount = snap.incorrectCount
                word.hintUsageCount = snap.hintUsageCount
                word.needsExtraReview = snap.needsExtraReview
                word.spacedRecallSuccessCount = snap.spacedRecallSuccessCount
                word.lastSpacedPromotionAt = snap.lastSpacedPromotionAt
                word.recognitionCorrectCount = snap.recognitionCorrectCount
                word.selfReportedKnownAt = snap.selfReportedKnownAt
                word.learnedAt = snap.learnedAt
                word.lastReviewedAt = snap.lastReviewedAt
                word.nextReviewAt = snap.nextReviewAt
                word.familiarizationStateRaw = snap.familiarizationStateRaw
                word.introducedAt = snap.introducedAt
                word.multipleChoicePassed = snap.multipleChoicePassed
                word.writingPassed = snap.writingPassed
                word.speakingPassed = snap.speakingPassed
                word.isFavorite = snap.isFavorite ?? false
                word.lapseCount = snap.lapseCount ?? 0
                word.correctStreak = snap.correctStreak
                word.mcFailCount = snap.mcFailCount
                word.writingFailCount = snap.writingFailCount
                word.speakingFailCount = snap.speakingFailCount
                word.isMarkedNotRememberedInSession = snap.isMarkedNotRememberedInSession
                word.lastEscalatedSessionID = snap.lastEscalatedSessionID
                word.distinctRecallContextHashesRaw = snap.distinctRecallContextHashesRaw
                word.lastDemotedSessionID = snap.lastDemotedSessionID
                word.recentExampleHistoryRaw = snap.recentExampleHistoryRaw
                word.skillProfileJSON = snap.skillProfileJSON
            } else {
                let isAlreadyCleanDefault = word.learningStatusRaw == "new"
                    && word.repetitionLevel == 0
                    && word.intervalDays == 0
                    && word.correctCount == 0
                    && word.incorrectCount == 0
                    && word.hintUsageCount == 0
                    && (word.memoryLevelRaw == nil || word.memoryLevelRaw == WordMemoryLevel.newWord.rawValue)
                    && (word.needsExtraReview == nil || word.needsExtraReview == false)
                    && (word.spacedRecallSuccessCount == nil || word.spacedRecallSuccessCount == 0)
                    && word.lastSpacedPromotionAt == nil
                    && (word.recognitionCorrectCount == nil || word.recognitionCorrectCount == 0)
                    && word.selfReportedKnownAt == nil
                    && word.learnedAt == nil
                    && word.lastReviewedAt == nil
                    && (word.familiarizationStateRaw == nil || word.familiarizationStateRaw == FamiliarizationState.unseen.rawValue)
                    && word.introducedAt == nil
                    && word.multipleChoicePassed != true
                    && word.writingPassed != true
                    && word.speakingPassed != true
                    && !word.isFavorite
                    && (word.lapseCount == nil || word.lapseCount == 0)
                    && (word.correctStreak == nil || word.correctStreak == 0)
                    && (word.mcFailCount == nil || word.mcFailCount == 0)
                    && (word.writingFailCount == nil || word.writingFailCount == 0)
                    && (word.speakingFailCount == nil || word.speakingFailCount == 0)
                    && word.isMarkedNotRememberedInSession != true
                    && word.lastEscalatedSessionID == nil
                    && word.distinctRecallContextHashesRaw == nil
                    && word.lastDemotedSessionID == nil
                    && word.recentExampleHistoryRaw == nil
                    && word.skillProfileJSON == nil
                if isAlreadyCleanDefault {
                    continue
                }
                word.memoryLevelRaw = WordMemoryLevel.newWord.rawValue
                word.learningStatusRaw = "new"
                word.repetitionLevel = 0
                word.intervalDays = 0
                word.correctCount = 0
                word.incorrectCount = 0
                word.hintUsageCount = 0
                word.needsExtraReview = false
                word.spacedRecallSuccessCount = 0
                word.lastSpacedPromotionAt = nil
                word.recognitionCorrectCount = 0
                word.selfReportedKnownAt = nil
                word.learnedAt = nil
                word.lastReviewedAt = nil
                word.nextReviewAt = now
                word.familiarizationStateRaw = FamiliarizationState.unseen.rawValue
                word.introducedAt = nil
                word.multipleChoicePassed = false
                word.writingPassed = false
                word.speakingPassed = false
                word.isFavorite = false
                word.lapseCount = 0
                word.correctStreak = 0
                word.mcFailCount = 0
                word.writingFailCount = 0
                word.speakingFailCount = 0
                word.isMarkedNotRememberedInSession = false
                word.lastEscalatedSessionID = nil
                word.distinctRecallContextHashesRaw = nil
                word.lastDemotedSessionID = nil
                word.recentExampleHistoryRaw = nil
                word.skillProfileJSON = nil
            }
        }
    }

    private func captureCurrentPreferences() -> AccountPreferencesSnapshot {
        let newWordsLimit = defaults.object(forKey: "newWordsPerSessionLimit") != nil
            ? defaults.integer(forKey: "newWordsPerSessionLimit")
            : AccountPreferencesSnapshot.cleanDefaults.newWordsPerSessionLimit
        let accentRaw = defaults.string(forKey: PronunciationAccent.preferredAccentStorageKey)
            ?? AccountPreferencesSnapshot.cleanDefaults.preferredPronunciationAccent
        let showIPA = defaults.object(forKey: "showIPADuringQuiz") as? Bool
            ?? AccountPreferencesSnapshot.cleanDefaults.showIPADuringQuiz
        let autoSpeak = defaults.object(forKey: "autoSpeakNewWord") as? Bool
            ?? AccountPreferencesSnapshot.cleanDefaults.autoSpeakNewWord
        let soundOn = defaults.object(forKey: "soundEffectsEnabled") as? Bool
            ?? AccountPreferencesSnapshot.cleanDefaults.soundEffectsEnabled
        let hapticOn = defaults.object(forKey: "hapticFeedbackEnabled") as? Bool
            ?? AccountPreferencesSnapshot.cleanDefaults.hapticFeedbackEnabled
        let appearance = defaults.string(forKey: "appAppearance")
            ?? AccountPreferencesSnapshot.cleanDefaults.appAppearance
        let dailyGoal = DailyGoalAndStreakService.currentDailyWordGoal(defaults: defaults)
        let dailyNewWordsLimit = DailyGoalAndStreakService.currentDailyNewWordsLimit(defaults: defaults)
        let freezeEnabled = DailyGoalAndStreakService.isStreakFreezeEnabled(defaults: defaults)
        let freezeTokens = DailyGoalAndStreakService.currentFreezeTokens(defaults: defaults)
        let freezeUsedDays = DailyGoalAndStreakService.usedFreezeDayKeys(defaults: defaults)

        return AccountPreferencesSnapshot(
            newWordsPerSessionLimit: newWordsLimit,
            preferredPronunciationAccent: accentRaw,
            showIPADuringQuiz: showIPA,
            autoSpeakNewWord: autoSpeak,
            soundEffectsEnabled: soundOn,
            hapticFeedbackEnabled: hapticOn,
            appAppearance: appearance,
            dailyWordGoal: dailyGoal,
            dailyNewWordsLimit: dailyNewWordsLimit,
            streakFreezeEnabled: freezeEnabled,
            streakFreezeTokensRemaining: freezeTokens,
            streakFreezeUsedDayKeys: freezeUsedDays
        )
    }

    private func applyPreferences(_ prefs: AccountPreferencesSnapshot) {
        defaults.set(prefs.newWordsPerSessionLimit, forKey: "newWordsPerSessionLimit")
        defaults.set(prefs.preferredPronunciationAccent, forKey: PronunciationAccent.preferredAccentStorageKey)
        defaults.set(prefs.showIPADuringQuiz, forKey: "showIPADuringQuiz")
        defaults.set(prefs.autoSpeakNewWord, forKey: "autoSpeakNewWord")
        defaults.set(prefs.soundEffectsEnabled, forKey: "soundEffectsEnabled")
        defaults.set(prefs.hapticFeedbackEnabled, forKey: "hapticFeedbackEnabled")
        defaults.set(prefs.appAppearance, forKey: "appAppearance")
        DailyGoalAndStreakService.setDailyWordGoal(
            prefs.dailyWordGoal ?? DailyGoalAndStreakService.defaultDailyWordGoal,
            defaults: defaults
        )
        DailyGoalAndStreakService.setDailyNewWordsLimit(
            prefs.dailyNewWordsLimit ?? DailyGoalAndStreakService.defaultDailyNewWordsLimit,
            defaults: defaults
        )
        defaults.set(prefs.streakFreezeEnabled ?? true, forKey: DailyGoalAndStreakService.streakFreezeEnabledKey)
        defaults.set(
            prefs.streakFreezeTokensRemaining ?? DailyGoalAndStreakService.maxFreezeTokens,
            forKey: DailyGoalAndStreakService.streakFreezeTokensKey
        )
        defaults.set(prefs.streakFreezeUsedDayKeys ?? [], forKey: DailyGoalAndStreakService.streakFreezeUsedDaysKey)
    }

    private func rememberAccount(_ profile: AccountProfile) {
        guard profile.provider != .guest else { return }
        var list = rememberedAccounts.filter { $0.id != profile.id }
        list.insert(profile, at: 0)
        if list.count > 6 {
            list = Array(list.prefix(6))
        }
        rememberedAccounts = list
        if let data = try? JSONEncoder().encode(list) {
            defaults.set(data, forKey: rememberedAccountsKey)
        }
    }

    private func loadCachedAppleProfile(for sanitizedSub: String) -> CachedAppleProfile? {
        guard let data = defaults.data(forKey: appleCachedProfilesKey),
              let dict = try? JSONDecoder().decode([String: CachedAppleProfile].self, from: data) else {
            return nil
        }
        return dict[sanitizedSub]
    }

    private func saveCachedAppleProfile(_ profile: CachedAppleProfile, for sanitizedSub: String) {
        var dict: [String: CachedAppleProfile] = [:]
        if let data = defaults.data(forKey: appleCachedProfilesKey),
           let decoded = try? JSONDecoder().decode([String: CachedAppleProfile].self, from: data) {
            dict = decoded
        }
        dict[sanitizedSub] = profile
        if let encoded = try? JSONEncoder().encode(dict) {
            defaults.set(encoded, forKey: appleCachedProfilesKey)
        }
    }

    private func buildWordProgressSnapshots(words: [VocabularyWord]) -> [WordProgressRecordSnapshot] {
        let tracked = words.filter {
            $0.isLearned
                || $0.correctCount > 0
                || $0.incorrectCount > 0
                || $0.repetitionLevel > 0
                || ($0.recognitionCorrectCount ?? 0) > 0
                || $0.introducedAt != nil
                || $0.isFlaggedForExtraReview
                || $0.isFavorite
                || ($0.lapseCount ?? 0) > 0
                || ($0.correctStreak ?? 0) > 0
                || ($0.mcFailCount ?? 0) > 0
                || ($0.writingFailCount ?? 0) > 0
                || ($0.speakingFailCount ?? 0) > 0
        }
        return tracked.map { w in
            WordProgressRecordSnapshot(
                wordID: w.id,
                memoryLevelRaw: w.memoryLevelRaw ?? w.memoryLevel.rawValue,
                learningStatusRaw: w.learningStatusRaw,
                repetitionLevel: w.repetitionLevel,
                intervalDays: w.intervalDays,
                correctCount: w.correctCount,
                incorrectCount: w.incorrectCount,
                hintUsageCount: w.hintUsageCount,
                needsExtraReview: w.needsExtraReview,
                spacedRecallSuccessCount: w.spacedRecallSuccessCount,
                lastSpacedPromotionAt: w.lastSpacedPromotionAt,
                recognitionCorrectCount: w.recognitionCorrectCount,
                selfReportedKnownAt: w.selfReportedKnownAt,
                learnedAt: w.learnedAt,
                lastReviewedAt: w.lastReviewedAt,
                nextReviewAt: w.nextReviewAt,
                familiarizationStateRaw: w.familiarizationStateRaw,
                introducedAt: w.introducedAt,
                multipleChoicePassed: w.multipleChoicePassed,
                writingPassed: w.writingPassed,
                speakingPassed: w.speakingPassed,
                isFavorite: w.isFavorite,
                lapseCount: w.lapseCount,
                correctStreak: w.correctStreak,
                mcFailCount: w.mcFailCount,
                writingFailCount: w.writingFailCount,
                speakingFailCount: w.speakingFailCount,
                isMarkedNotRememberedInSession: w.isMarkedNotRememberedInSession,
                lastEscalatedSessionID: w.lastEscalatedSessionID,
                distinctRecallContextHashesRaw: w.distinctRecallContextHashesRaw,
                lastDemotedSessionID: w.lastDemotedSessionID,
                recentExampleHistoryRaw: w.recentExampleHistoryRaw,
                skillProfileJSON: w.skillProfileJSON
            )
        }
    }

    private func saveProgressSnapshot(forAccountID accountID: String, words: [VocabularyWord]) {
        let snapshots = buildWordProgressSnapshots(words: words)
        if let data = try? JSONEncoder().encode(snapshots) {
            defaults.set(data, forKey: progressPrefix + accountID)
        }
    }

    private func loadLegacyProgressSnapshots(forAccountID accountID: String) -> [UUID: WordProgressRecordSnapshot]? {
        guard let data = defaults.data(forKey: progressPrefix + accountID),
              let decoded = try? JSONDecoder().decode([WordProgressRecordSnapshot].self, from: data) else {
            return nil
        }
        return Dictionary(uniqueKeysWithValues: decoded.map { ($0.wordID, $0) })
    }

    public func buildCurrentWorkspaceSnapshot(context: ModelContext) -> AccountWorkspaceSnapshot {
        let allWords = (try? context.fetch(FetchDescriptor<VocabularyWord>())) ?? []
        let allTopics = (try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
        let allReviews = (try? context.fetch(FetchDescriptor<ReviewRecord>())) ?? []
        return makeWorkspaceSnapshot(words: allWords, topics: allTopics, reviews: allReviews)
    }

    public func applyRestoredWorkspaceSnapshot(_ workspace: AccountWorkspaceSnapshot, context: ModelContext) {
        let now = Date()
        let allWords = (try? context.fetch(FetchDescriptor<VocabularyWord>())) ?? []
        let allTopics = (try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
        let allReviews = (try? context.fetch(FetchDescriptor<ReviewRecord>())) ?? []

        for review in allReviews {
            review.word = nil
            context.delete(review)
        }
        let customTopics = allTopics.filter { !$0.isBuiltIn && !$0.isForumFlashCollection }
        let customOnlyWords = allWords.filter { isExclusiveCustomWord($0) }
        for word in customOnlyWords {
            word.topics = []
            context.delete(word)
        }
        for topic in customTopics {
            topic.words = []
            context.delete(topic)
        }
        ActiveLearningSessionStore.clear(defaults: defaults)

        restoreWorkspace(workspace, words: allWords, topics: allTopics, context: context, now: now)
        let topicsAfter = (try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
        for topic in topicsAfter {
            topic.recalculateCachedSummary(now: now)
        }
        try? context.save()
        if let encoded = try? JSONEncoder().encode(workspace) {
            defaults.set(encoded, forKey: workspacePrefix + currentAccount.id)
        }
        VocabularyStatisticsService.shared.refreshIfNeeded(context: context, force: true)
    }

    private func restoreWorkspace(
        _ workspace: AccountWorkspaceSnapshot,
        words _: [VocabularyWord],
        topics _: [VocabularyTopic],
        context: ModelContext,
        now: Date
    ) {
        let existingAfterDeleteWords = (try? context.fetch(FetchDescriptor<VocabularyWord>())) ?? []
        var wordByID = Dictionary(uniqueKeysWithValues: existingAfterDeleteWords.map { ($0.id, $0) })

        for cw in workspace.customWords where wordByID[cw.id] == nil {
            let restoredWord = VocabularyWord(
                id: cw.id,
                word: cw.word,
                partOfSpeech: cw.partOfSpeech,
                ipa: cw.ipa,
                vietnameseMeaning: cw.vietnameseMeaning,
                englishDefinition: cw.englishDefinition,
                exampleSentence: cw.exampleSentence,
                exampleTranslation: cw.exampleTranslation,
                cefrLevel: cw.cefrLevel,
                topicTagsRaw: cw.topicTagsRaw,
                collocationsRaw: cw.collocationsRaw,
                commonMistakeTip: cw.commonMistakeTip,
                grammarPattern: cw.grammarPattern,
                registerTag: cw.registerTag,
                customIllustrationFilename: cw.customIllustrationFilename,
                usagePattern: cw.usagePattern,
                additionalExamplesRaw: cw.additionalExamplesRaw,
                inSentenceExplanation: cw.inSentenceExplanation,
                usageComparisonNote: cw.usageComparisonNote,
                ipaUK: cw.ipaUK,
                ipaUS: cw.ipaUS,
                ipaSource: cw.ipaSource,
                createdAt: cw.createdAt,
                nextReviewAt: now
            )
            context.insert(restoredWord)
            wordByID[restoredWord.id] = restoredWord
        }

        for ct in workspace.customCollections {
            let linkedWords = ct.wordIDs.compactMap { wordByID[$0] }
            let restoredTopic = VocabularyTopic(
                id: ct.id,
                name: ct.name,
                iconName: ct.iconName,
                colorHex: ct.colorHex,
                isDefault: false,
                isEnabled: ct.isEnabled,
                isInMyLibrary: ct.isInMyLibrary,
                sourceTypeRaw: CollectionSourceType.userCreated.rawValue,
                summaryText: ct.summaryText,
                cefrLevelTag: ct.cefrLevelTag,
                sortOrder: ct.sortOrder,
                createdAt: ct.createdAt,
                words: linkedWords
            )
            context.insert(restoredTopic)
        }

        let remainingBuiltInTopics = ((try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? [])
            .filter { $0.isBuiltIn || $0.isForumFlashCollection }
        let builtInByID = Dictionary(uniqueKeysWithValues: workspace.builtInCollections.map { ($0.topicID, $0) })
        var builtInByKey: [String: BuiltInCollectionStateSnapshot] = [:]
        for item in workspace.builtInCollections {
            builtInByKey[item.stableKey] = item
        }

        for topic in remainingBuiltInTopics {
            let key = builtInStableKey(for: topic)
            if let snap = builtInByID[topic.id] ?? builtInByKey[key] {
                topic.isInMyLibrary = snap.isInMyLibrary
                topic.isEnabled = snap.isEnabled
                topic.sortOrder = snap.sortOrder
            } else {
                applyFreshDefaultCollectionState(to: topic)
            }
        }

        let targetProgressMap = Dictionary(uniqueKeysWithValues: workspace.wordProgress.map { ($0.wordID, $0) })
        let currentAllWords = (try? context.fetch(FetchDescriptor<VocabularyWord>())) ?? []
        applyWordProgressMap(targetProgressMap, to: currentAllWords, now: now)

        for revSnap in workspace.reviewRecords {
            let linkedWord = revSnap.wordID.flatMap { wordByID[$0] }
            let restoredReview = ReviewRecord(
                id: revSnap.id,
                reviewedAt: revSnap.reviewedAt,
                resultTypeRaw: revSnap.resultTypeRaw,
                hintLevelUsed: revSnap.hintLevelUsed,
                timeTakenSeconds: revSnap.timeTakenSeconds,
                userResponse: revSnap.userResponse,
                stageRaw: revSnap.stageRaw,
                attemptNumber: revSnap.attemptNumber,
                sessionTypeRaw: revSnap.sessionTypeRaw,
                eventKey: revSnap.eventKey,
                sessionID: revSnap.sessionID,
                senseID: revSnap.senseID,
                exampleID: revSnap.exampleID,
                exerciseTypeRaw: revSnap.exerciseTypeRaw,
                errorTypeRaw: revSnap.errorTypeRaw,
                previousMemoryLevelRaw: revSnap.previousMemoryLevelRaw,
                newMemoryLevelRaw: revSnap.newMemoryLevelRaw,
                previousIntervalDays: revSnap.previousIntervalDays,
                newIntervalDays: revSnap.newIntervalDays,
                isScheduledReview: revSnap.isScheduledReview,
                word: linkedWord
            )
            context.insert(restoredReview)
        }

        if let sessionData = workspace.activeSessionData {
            defaults.set(sessionData, forKey: ActiveLearningSessionStore.storageKey)
        } else {
            ActiveLearningSessionStore.clear(defaults: defaults)
        }
        applyPreferences(workspace.preferences)
    }

    private func makeWorkspaceSnapshot(
        words: [VocabularyWord],
        topics: [VocabularyTopic],
        reviews: [ReviewRecord]
    ) -> AccountWorkspaceSnapshot {
        let wordProgress = buildWordProgressSnapshots(words: words)

        let builtInSnaps: [BuiltInCollectionStateSnapshot] = topics
            .filter { $0.isBuiltIn || $0.isForumFlashCollection }
            .map { topic in
                BuiltInCollectionStateSnapshot(
                    topicID: topic.id,
                    stableKey: builtInStableKey(for: topic),
                    isInMyLibrary: topic.isAddedToLibrary,
                    isEnabled: topic.isEnabledForStudy,
                    sortOrder: topic.sortOrder
                )
            }

        let customCollectionSnaps: [CustomCollectionSnapshot] = topics
            .filter { !$0.isBuiltIn && !$0.isForumFlashCollection }
            .map { topic in
                CustomCollectionSnapshot(
                    id: topic.id,
                    name: topic.name,
                    iconName: topic.iconName,
                    colorHex: topic.colorHex,
                    summaryText: topic.summaryText,
                    cefrLevelTag: topic.cefrLevelTag,
                    sortOrder: topic.sortOrder,
                    isInMyLibrary: topic.isAddedToLibrary,
                    isEnabled: topic.isEnabledForStudy,
                    createdAt: topic.createdAt,
                    wordIDs: topic.words.map(\.id)
                )
            }

        let customWordSnaps: [CustomWordSnapshot] = words
            .filter { isExclusiveCustomWord($0) }
            .map { w in
                CustomWordSnapshot(
                    id: w.id,
                    word: w.word,
                    partOfSpeech: w.partOfSpeech,
                    ipa: w.ipa,
                    ipaUK: w.ipaUK,
                    ipaUS: w.ipaUS,
                    ipaSource: w.ipaSource,
                    vietnameseMeaning: w.vietnameseMeaning,
                    englishDefinition: w.englishDefinition,
                    exampleSentence: w.exampleSentence,
                    exampleTranslation: w.exampleTranslation,
                    additionalExamplesRaw: w.additionalExamplesRaw,
                    usagePattern: w.usagePattern,
                    grammarPattern: w.grammarPattern,
                    cefrLevel: w.cefrLevel,
                    topicTagsRaw: w.topicTagsRaw,
                    collocationsRaw: w.collocationsRaw,
                    commonMistakeTip: w.commonMistakeTip,
                    registerTag: w.registerTag,
                    inSentenceExplanation: w.inSentenceExplanation,
                    usageComparisonNote: w.usageComparisonNote,
                    customIllustrationFilename: w.customIllustrationFilename,
                    createdAt: w.createdAt
                )
            }

        let reviewSnaps: [ReviewRecordSnapshot] = reviews.map { rev in
            ReviewRecordSnapshot(
                id: rev.id,
                wordID: rev.word?.id,
                reviewedAt: rev.reviewedAt,
                resultTypeRaw: rev.resultTypeRaw,
                hintLevelUsed: rev.hintLevelUsed,
                timeTakenSeconds: rev.timeTakenSeconds,
                userResponse: rev.userResponse,
                stageRaw: rev.stageRaw,
                attemptNumber: rev.attemptNumber,
                sessionTypeRaw: rev.sessionTypeRaw,
                eventKey: rev.eventKey,
                sessionID: rev.sessionID,
                senseID: rev.senseID,
                exampleID: rev.exampleID,
                exerciseTypeRaw: rev.exerciseTypeRaw,
                errorTypeRaw: rev.errorTypeRaw,
                previousMemoryLevelRaw: rev.previousMemoryLevelRaw,
                newMemoryLevelRaw: rev.newMemoryLevelRaw,
                previousIntervalDays: rev.previousIntervalDays,
                newIntervalDays: rev.newIntervalDays,
                isScheduledReview: rev.isScheduledReview
            )
        }

        return AccountWorkspaceSnapshot(
            wordProgress: wordProgress,
            builtInCollections: builtInSnaps,
            customCollections: customCollectionSnaps,
            customWords: customWordSnaps,
            reviewRecords: reviewSnaps,
            activeSessionData: defaults.data(forKey: ActiveLearningSessionStore.storageKey),
            preferences: captureCurrentPreferences()
        )
    }

    private func saveWorkspaceSnapshot(
        forAccountID accountID: String,
        words: [VocabularyWord],
        topics: [VocabularyTopic],
        reviews: [ReviewRecord]
    ) {
        let workspace = makeWorkspaceSnapshot(words: words, topics: topics, reviews: reviews)
        if let data = try? JSONEncoder().encode(workspace.wordProgress) {
            defaults.set(data, forKey: progressPrefix + accountID)
        }
        if let encoded = try? JSONEncoder().encode(workspace) {
            defaults.set(encoded, forKey: workspacePrefix + accountID)
        }
    }

    private func loadWorkspaceSnapshot(forAccountID accountID: String) -> AccountWorkspaceSnapshot? {
        guard let data = defaults.data(forKey: workspacePrefix + accountID),
              let decoded = try? JSONDecoder().decode(AccountWorkspaceSnapshot.self, from: data) else {
            return nil
        }
        return decoded
    }

    private func loadEmailRegistry() -> [String: StoredEmailCredential] {
        if let keychainData = keychainStore.data(forKey: emailAccountsStorageKey),
           let decoded = try? JSONDecoder().decode([String: StoredEmailCredential].self, from: keychainData) {
            return decoded
        }
        if let legacyData = defaults.data(forKey: emailAccountsStorageKey),
           let decoded = try? JSONDecoder().decode([String: StoredEmailCredential].self, from: legacyData) {
            keychainStore.setData(legacyData, forKey: emailAccountsStorageKey)
            defaults.removeObject(forKey: emailAccountsStorageKey)
            return decoded
        }
        return [:]
    }

    private func saveEmailRegistry(_ registry: [String: StoredEmailCredential]) {
        if let data = try? JSONEncoder().encode(registry) {
            keychainStore.setData(data, forKey: emailAccountsStorageKey)
            defaults.removeObject(forKey: emailAccountsStorageKey)
        }
    }

    private func sha256Hex(_ input: String) -> String {
        let digest = SHA256.hash(data: Data(input.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func sanitizeIdentifier(_ raw: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-"))
        let scalars = raw.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let sanitized = String(scalars)
        return sanitized.isEmpty ? "unknown" : sanitized
    }

    private static func randomNonceString(length: Int = 32) -> String {
        let charset: [Character] = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var rng = SystemRandomNumberGenerator()
        return String((0..<length).map { _ in
            charset[Int(rng.next() % UInt64(charset.count))]
        })
    }
}

extension AccountSessionManager: ASAuthorizationControllerDelegate {
    nonisolated public func authorizationController(
        controller: ASAuthorizationController,
        didCompleteWithAuthorization authorization: ASAuthorization
    ) {
        let _ = controller
        Task { @MainActor in
            self.appleContinuation?.resume(returning: .success(authorization))
            self.appleContinuation = nil
        }
    }

    nonisolated public func authorizationController(
        controller: ASAuthorizationController,
        didCompleteWithError error: Error
    ) {
        let _ = controller
        Task { @MainActor in
            self.appleContinuation?.resume(returning: .failure(error))
            self.appleContinuation = nil
        }
    }
}

