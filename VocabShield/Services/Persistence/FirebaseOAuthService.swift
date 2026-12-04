import Foundation
import AuthenticationServices
import CryptoKit
#if canImport(UIKit)
import UIKit
#if DEBUG
import WebKit
#endif
#endif

// MARK: - V39.0 Firebase Config Inspection & Google OAuth Service (scrollingo-d0814 — Tham khảo EduPetal)

public struct ScrollingoFirebaseConfigInspectionResult: Sendable, Equatable {
    public let isPlistFound: Bool
    public let projectId: String
    public let plistBundleId: String
    public let expectedBundleId: String
    public let isBundleIdMatched: Bool
    public let isSignInEnabled: Bool
    public let hasOAuthClientId: Bool
    public let googleAppId: String?
    public let encodedAppScheme: String?
    public let clientId: String?
    public let reversedClientId: String?
    public let hasCallbackURLSchemeConfigured: Bool

    public var isGoogleOAuthReady: Bool {
        #if DEBUG
        isPlistFound && isBundleIdMatched && isSignInEnabled && (hasOAuthClientId || googleAppId != nil)
        #else
        isPlistFound && isBundleIdMatched && isSignInEnabled && (clientId != nil && reversedClientId != nil)
        #endif
    }

    public init(
        isPlistFound: Bool,
        projectId: String,
        plistBundleId: String,
        expectedBundleId: String = "com.vocabshield.app",
        isBundleIdMatched: Bool,
        isSignInEnabled: Bool,
        hasOAuthClientId: Bool,
        googleAppId: String? = nil,
        encodedAppScheme: String? = nil,
        clientId: String? = nil,
        reversedClientId: String? = nil,
        hasCallbackURLSchemeConfigured: Bool
    ) {
        self.isPlistFound = isPlistFound
        self.projectId = projectId
        self.plistBundleId = plistBundleId
        self.expectedBundleId = expectedBundleId
        self.isBundleIdMatched = isBundleIdMatched
        self.isSignInEnabled = isSignInEnabled
        self.hasOAuthClientId = hasOAuthClientId
        self.googleAppId = googleAppId
        self.encodedAppScheme = encodedAppScheme
        self.clientId = clientId
        self.reversedClientId = reversedClientId
        self.hasCallbackURLSchemeConfigured = hasCallbackURLSchemeConfigured
    }
}

public struct ScrollingoFirebaseOAuthRuntimeConfig: Sendable {
    public let apiKey: String
    public let projectId: String
    public let bundleId: String
    public let googleAppId: String
    public let encodedAppScheme: String
    public let clientId: String?
    public let reversedClientId: String?
}

/// Kiểm tra và nạp cấu hình Firebase (`GoogleService-Info.plist` hoặc Asset Data Set `FirebaseGoogleServiceInfo`) an toàn, tuyệt đối không in API_KEY ra log.
public final class ScrollingoFirebaseConfigService: @unchecked Sendable {
    public static let shared = ScrollingoFirebaseConfigService()
    public static let expectedAppBundleId = "com.vocabshield.app"

    private let fileManager = FileManager.default

    public init() {}

    public func inspectConfiguration(customPlistURL: URL? = nil) -> ScrollingoFirebaseConfigInspectionResult {
        guard let dict = loadPlistDictionary(customPlistURL: customPlistURL) else {
            return ScrollingoFirebaseConfigInspectionResult(
                isPlistFound: false,
                projectId: "",
                plistBundleId: "",
                expectedBundleId: Self.expectedAppBundleId,
                isBundleIdMatched: false,
                isSignInEnabled: false,
                hasOAuthClientId: false,
                hasCallbackURLSchemeConfigured: checkURLSchemeConfigured(reversedClientId: nil, encodedAppScheme: nil)
            )
        }

        let plistBundleId = (dict["BUNDLE_ID"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let projectId = (dict["PROJECT_ID"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let isSignInEnabled = (dict["IS_SIGNIN_ENABLED"] as? Bool) ?? false

        let rawGoogleAppId = (dict["GOOGLE_APP_ID"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let validGoogleAppId = (rawGoogleAppId?.isEmpty == false && rawGoogleAppId?.contains("REPLACE_WITH") == false) ? rawGoogleAppId : nil
        let encodedScheme = validGoogleAppId.map { "app-\($0.replacingOccurrences(of: ":", with: "-"))" }

        let rawClientId = (dict["CLIENT_ID"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawReversedClientId = (dict["REVERSED_CLIENT_ID"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let validClientId = (rawClientId?.isEmpty == false && rawClientId?.contains("REPLACE_WITH") == false) ? rawClientId : nil
        let validReversedId = (rawReversedClientId?.isEmpty == false && rawReversedClientId?.contains("REPLACE_WITH") == false) ? rawReversedClientId : nil

        let isBundleMatched = (plistBundleId == Self.expectedAppBundleId)
        let hasOAuth = (validClientId != nil && validReversedId != nil) || (validGoogleAppId != nil && isSignInEnabled)
        let hasURLScheme = checkURLSchemeConfigured(reversedClientId: validReversedId, encodedAppScheme: encodedScheme)

        return ScrollingoFirebaseConfigInspectionResult(
            isPlistFound: true,
            projectId: projectId,
            plistBundleId: plistBundleId,
            expectedBundleId: Self.expectedAppBundleId,
            isBundleIdMatched: isBundleMatched,
            isSignInEnabled: isSignInEnabled,
            hasOAuthClientId: hasOAuth,
            googleAppId: validGoogleAppId,
            encodedAppScheme: encodedScheme,
            clientId: validClientId,
            reversedClientId: validReversedId,
            hasCallbackURLSchemeConfigured: hasURLScheme
        )
    }

    public func loadRuntimeOAuthConfig(customPlistURL: URL? = nil) -> ScrollingoFirebaseOAuthRuntimeConfig? {
        guard let dict = loadPlistDictionary(customPlistURL: customPlistURL) else {
            return nil
        }

        let apiKey = (dict["API_KEY"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let projectId = (dict["PROJECT_ID"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let bundleId = (dict["BUNDLE_ID"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let googleAppId = (dict["GOOGLE_APP_ID"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let isSignInEnabled = (dict["IS_SIGNIN_ENABLED"] as? Bool) ?? false

        guard isSignInEnabled,
              !apiKey.isEmpty, !apiKey.contains("REPLACE_WITH"),
              !projectId.isEmpty,
              bundleId == Self.expectedAppBundleId,
              !googleAppId.isEmpty else {
            return nil
        }

        let encodedScheme = "app-\(googleAppId.replacingOccurrences(of: ":", with: "-"))"
        let rawClientId = (dict["CLIENT_ID"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawReversedId = (dict["REVERSED_CLIENT_ID"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)

        return ScrollingoFirebaseOAuthRuntimeConfig(
            apiKey: apiKey,
            projectId: projectId,
            bundleId: bundleId,
            googleAppId: googleAppId,
            encodedAppScheme: encodedScheme,
            clientId: (rawClientId?.isEmpty == false && rawClientId?.contains("REPLACE_WITH") == false) ? rawClientId : nil,
            reversedClientId: (rawReversedId?.isEmpty == false && rawReversedId?.contains("REPLACE_WITH") == false) ? rawReversedId : nil
        )
    }

    public func loadPlistDictionary(customPlistURL: URL? = nil) -> [String: Any]? {
        // Nếu truyền customPlistURL rõ ràng (khi kiểm thử), chỉ đọc đúng đường dẫn đó và không fallback sang Bundle.
        if let customPlistURL {
            guard fileManager.fileExists(atPath: customPlistURL.path),
                  let dict = NSDictionary(contentsOf: customPlistURL) as? [String: Any] else {
                return nil
            }
            return dict
        }

        if let directURL = Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist"),
           let dict = NSDictionary(contentsOf: directURL) as? [String: Any] {
            return dict
        }

        #if canImport(UIKit)
        let candidateBundles = [Bundle.main, Bundle(for: ScrollingoFirebaseConfigService.self)] + Bundle.allBundles
        for bundle in candidateBundles {
            if let asset = NSDataAsset(name: "FirebaseGoogleServiceInfo", bundle: bundle),
               let parsed = try? PropertyListSerialization.propertyList(from: asset.data, format: nil) as? [String: Any] {
                return parsed
            }
        }
        #endif

        return nil
    }

    private func checkURLSchemeConfigured(reversedClientId: String?, encodedAppScheme: String?) -> Bool {
        let candidateBundles = [Bundle.main, Bundle(for: ScrollingoFirebaseConfigService.self)]
        for bundle in candidateBundles {
            if let urlTypes = bundle.infoDictionary?["CFBundleURLTypes"] as? [[String: Any]] {
                let allSchemes = urlTypes.flatMap { ($0["CFBundleURLSchemes"] as? [String]) ?? [] }
                if let scheme = encodedAppScheme, !scheme.isEmpty, allSchemes.contains(scheme) {
                    return true
                }
                if let rev = reversedClientId, !rev.isEmpty, allSchemes.contains(rev) {
                    return true
                }
                if allSchemes.contains(Self.expectedAppBundleId) || allSchemes.contains(where: { $0.hasPrefix("app-1-") }) {
                    return true
                }
            }
        }
        return false
    }
}

public struct ScrollingoGoogleOAuthProfile: Sendable, Equatable {
    public let googleSubjectId: String
    public let email: String
    public let displayName: String
    public let photoURL: String?
    public let firebaseIdToken: String?
    public let firebaseLocalId: String?
    public let firebaseRefreshToken: String?

    public init(
        googleSubjectId: String,
        email: String,
        displayName: String,
        photoURL: String? = nil,
        firebaseIdToken: String? = nil,
        firebaseLocalId: String? = nil,
        firebaseRefreshToken: String? = nil
    ) {
        self.googleSubjectId = googleSubjectId
        self.email = email
        self.displayName = displayName
        self.photoURL = photoURL
        self.firebaseIdToken = firebaseIdToken
        self.firebaseLocalId = firebaseLocalId
        self.firebaseRefreshToken = firebaseRefreshToken
    }
}

public enum ScrollingoGoogleOAuthError: Error, LocalizedError, Equatable {
    case cancelledByUser
    case alreadyInProgress
    case missingFirebaseConfig
    case invalidHandlerURL
    case missingCallbackURL
    case stateMismatch
    case firebaseAuthError(String)
    case tokenExchangeFailed(String)

    public var errorDescription: String? {
        switch self {
        case .cancelledByUser:
            return "Bạn đã hủy đăng nhập Google."
        case .alreadyInProgress:
            return "Đang mở cửa sổ đăng nhập Google."
        case .missingFirebaseConfig:
            return "Thiếu cấu hình Firebase hợp lệ (GoogleService-Info.plist)."
        case .invalidHandlerURL:
            return "Không thể khởi tạo phiên xác thực Google OAuth."
        case .missingCallbackURL:
            return "Không nhận được phản hồi xác thực từ Google."
        case .stateMismatch:
            return "Phiên xác thực không hợp lệ hoặc đã hết hạn (lệch mã state bảo mật). Vui lòng thử lại."
        case .firebaseAuthError(let msg):
            return "Xác thực Google không thành công: \(msg)"
        case .tokenExchangeFailed(let msg):
            return "Không thể xác minh tài khoản Google với Firebase Auth: \(msg)"
        }
    }
}

/// Dịch vụ Google OAuth chuẩn Firebase Identity Toolkit (`accounts:createAuthUri` + WebSheet / PKCE + `accounts:signInWithIdp`) và đồng bộ Apple ID Token lên Firebase (`scrollingo-d0814`).
@MainActor
public final class ScrollingoGoogleOAuthService: NSObject {
    public static let shared = ScrollingoGoogleOAuthService()

    private var isSignInInProgress: Bool = false
    private var activeWebSession: ASWebAuthenticationSession?
    private var pendingOpenURLHandler: ((URL) -> Bool)?
    #if canImport(UIKit) && DEBUG
    private var activeSheetController: ScrollingoGoogleOAuthWebSheetController?
    #endif

    public override init() {
        super.init()
    }

    @discardableResult
    public func handleOpenURL(_ url: URL) -> Bool {
        if let handler = pendingOpenURLHandler {
            return handler(url)
        }
        return false
    }

    public func authenticateWithGoogle(config: ScrollingoFirebaseOAuthRuntimeConfig) async throws -> ScrollingoGoogleOAuthProfile {
        guard !isSignInInProgress else {
            throw ScrollingoGoogleOAuthError.alreadyInProgress
        }
        isSignInInProgress = true
        defer {
            isSignInInProgress = false
            pendingOpenURLHandler = nil
            activeWebSession = nil
            #if canImport(UIKit) && DEBUG
            activeSheetController = nil
            #endif
        }

        if let iosClientId = config.clientId,
           let reversedScheme = config.reversedClientId,
           !iosClientId.isEmpty,
           !reversedScheme.isEmpty {
            return try await performNativePKCEGoogleSignIn(
                clientId: iosClientId,
                reversedClientId: reversedScheme,
                config: config
            )
        }

        #if DEBUG
        let authSession = try await Self.createGoogleAuthURI(config: config)
        let callbackURL = try await presentDirectGoogleSignInSheet(authURL: authSession.authURL, config: config)
        try Self.verifyOAuthState(expectedState: authSession.expectedState, callbackURL: callbackURL)
        let extractedRequestURI = try Self.extractOAuthRequestURI(from: callbackURL)
        return try await Self.exchangeOAuthCodeWithFirebase(
            requestURI: extractedRequestURI,
            sessionId: authSession.sessionId,
            config: config
        )
        #else
        throw ScrollingoGoogleOAuthError.missingFirebaseConfig
        #endif
    }

    nonisolated public static func deleteFirebaseAccount(
        idToken: String,
        config: ScrollingoFirebaseOAuthRuntimeConfig
    ) async -> Bool {
        guard !idToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let endpointURL = URL(string: "https://identitytoolkit.googleapis.com/v1/accounts:delete?key=\(config.apiKey)") else {
            return false
        }
        var request = URLRequest(url: endpointURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(config.bundleId, forHTTPHeaderField: "X-Ios-Bundle-Identifier")

        guard let body = try? JSONSerialization.data(withJSONObject: ["idToken": idToken]) else {
            return false
        }
        request.httpBody = body

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse {
                return (200...299).contains(http.statusCode)
            }
            return false
        } catch {
            return false
        }
    }

    nonisolated public static func syncAppleCredentialWithFirebase(
        ownerId: String? = nil,
        idToken: String,
        rawNonce: String?,
        config: ScrollingoFirebaseOAuthRuntimeConfig
    ) async {
        guard let endpointURL = URL(string: "https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=\(config.apiKey)") else {
            return
        }
        var request = URLRequest(url: endpointURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(config.bundleId, forHTTPHeaderField: "X-Ios-Bundle-Identifier")

        var formPairs: [(String, String)] = [
            ("id_token", idToken),
            ("providerId", "apple.com")
        ]
        if let rawNonce, !rawNonce.isEmpty {
            formPairs.append(("nonce", rawNonce))
        }
        let postBody = ScrollingoFormURLEncoder.encodeParameters(formPairs)
        let payload: [String: Any] = [
            "postBody": postBody,
            "requestUri": "http://localhost",
            "returnSecureToken": true,
            "returnIdpCredential": true
        ]
        guard let body = try? JSONSerialization.data(withJSONObject: payload) else { return }
        request.httpBody = body
        if let (data, response) = try? await URLSession.shared.data(for: request),
           let http = response as? HTTPURLResponse,
           (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let ownerId,
           let uid = json["localId"] as? String,
           let fbToken = json["idToken"] as? String {
            let refresh = json["refreshToken"] as? String
            await MainActor.run {
                ScrollingoCloudSyncService.shared.saveFirebaseSession(
                    ownerId: ownerId,
                    uid: uid,
                    idToken: fbToken,
                    refreshToken: refresh
                )
            }
        }
    }

    // MARK: - 1. Native PKCE Flow

    private func performNativePKCEGoogleSignIn(
        clientId: String,
        reversedClientId: String,
        config: ScrollingoFirebaseOAuthRuntimeConfig
    ) async throws -> ScrollingoGoogleOAuthProfile {
        let state = Self.generateRandomURLSafeString(byteCount: 24)
        let codeVerifier = Self.generateRandomURLSafeString(byteCount: 32)
        let codeChallenge = Self.generatePKCECodeChallenge(for: codeVerifier)
        let redirectURI = "\(reversedClientId):/oauth2redirect"

        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")
        components?.queryItems = [
            URLQueryItem(name: "client_id", value: clientId),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: "openid email profile"),
            URLQueryItem(name: "prompt", value: "select_account"),
            URLQueryItem(name: "code_challenge", value: codeChallenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "state", value: state)
        ]

        guard let authURL = components?.url else {
            throw ScrollingoGoogleOAuthError.invalidHandlerURL
        }

        let callbackURL = try await performASWebAuthSession(url: authURL, callbackScheme: reversedClientId)
        try Self.verifyOAuthState(expectedState: state, callbackURL: callbackURL)

        let queryItems = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?.queryItems ?? []
        if let err = queryItems.first(where: { $0.name == "error" })?.value {
            if err.localizedCaseInsensitiveContains("access_denied") || err.localizedCaseInsensitiveContains("cancel") {
                throw ScrollingoGoogleOAuthError.cancelledByUser
            }
            throw ScrollingoGoogleOAuthError.firebaseAuthError(err)
        }

        guard let code = queryItems.first(where: { $0.name == "code" })?.value, !code.isEmpty else {
            throw ScrollingoGoogleOAuthError.missingCallbackURL
        }

        let tokens = try await Self.exchangeAuthorizationCodeForGoogleTokens(
            code: code,
            codeVerifier: codeVerifier,
            redirectURI: redirectURI,
            clientId: clientId
        )
        return try await Self.exchangeGoogleIDTokenWithFirebase(
            idToken: tokens.idToken,
            accessToken: tokens.accessToken,
            config: config
        )
    }

    private func performASWebAuthSession(url: URL, callbackScheme: String) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            var isResumed = false
            let resumeOnce: (Result<URL, Error>) -> Void = { [weak self] result in
                guard !isResumed else { return }
                isResumed = true
                self?.activeWebSession = nil
                self?.pendingOpenURLHandler = nil
                continuation.resume(with: result)
            }

            self.pendingOpenURLHandler = { incomingURL in
                guard incomingURL.scheme?.lowercased() == callbackScheme.lowercased() else {
                    return false
                }
                resumeOnce(.success(incomingURL))
                return true
            }

            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: callbackScheme) { callbackURL, error in
                Task { @MainActor in
                    if let error = error as? ASWebAuthenticationSessionError, error.code == .canceledLogin {
                        resumeOnce(.failure(ScrollingoGoogleOAuthError.cancelledByUser))
                        return
                    }
                    if let error {
                        resumeOnce(.failure(ScrollingoGoogleOAuthError.firebaseAuthError(error.localizedDescription)))
                        return
                    }
                    guard let callbackURL else {
                        resumeOnce(.failure(ScrollingoGoogleOAuthError.missingCallbackURL))
                        return
                    }
                    resumeOnce(.success(callbackURL))
                }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            self.activeWebSession = session

            if !session.start() {
                resumeOnce(.failure(ScrollingoGoogleOAuthError.invalidHandlerURL))
            }
        }
    }

    private static func exchangeAuthorizationCodeForGoogleTokens(
        code: String,
        codeVerifier: String,
        redirectURI: String,
        clientId: String
    ) async throws -> (idToken: String, accessToken: String?) {
        guard let tokenURL = URL(string: "https://oauth2.googleapis.com/token") else {
            throw ScrollingoGoogleOAuthError.invalidHandlerURL
        }
        var request = URLRequest(url: tokenURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        var bodyComponents = URLComponents()
        bodyComponents.queryItems = [
            URLQueryItem(name: "code", value: code),
            URLQueryItem(name: "client_id", value: clientId),
            URLQueryItem(name: "code_verifier", value: codeVerifier),
            URLQueryItem(name: "grant_type", value: "authorization_code"),
            URLQueryItem(name: "redirect_uri", value: redirectURI)
        ]
        request.httpBody = bodyComponents.percentEncodedQuery?.data(using: .utf8)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let idToken = json["id_token"] as? String,
              !idToken.isEmpty else {
            throw ScrollingoGoogleOAuthError.tokenExchangeFailed("Không nhận được id_token hợp lệ từ Google OAuth.")
        }
        return (idToken: idToken, accessToken: json["access_token"] as? String)
    }

    private static func exchangeGoogleIDTokenWithFirebase(
        idToken: String,
        accessToken: String?,
        config: ScrollingoFirebaseOAuthRuntimeConfig
    ) async throws -> ScrollingoGoogleOAuthProfile {
        guard let endpointURL = URL(string: "https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=\(config.apiKey)") else {
            throw ScrollingoGoogleOAuthError.invalidHandlerURL
        }
        var request = URLRequest(url: endpointURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(config.bundleId, forHTTPHeaderField: "X-Ios-Bundle-Identifier")

        var formPairs: [(String, String)] = [
            ("id_token", idToken),
            ("providerId", "google.com")
        ]
        if let accessToken, !accessToken.isEmpty {
            formPairs.append(("access_token", accessToken))
        }
        let postBody = ScrollingoFormURLEncoder.encodeParameters(formPairs)
        let payload: [String: Any] = [
            "postBody": postBody,
            "requestUri": "http://localhost",
            "returnSecureToken": true,
            "returnIdpCredential": true
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ScrollingoGoogleOAuthError.tokenExchangeFailed("Firebase Auth từ chối xác thực Google id_token.")
        }
        return try parseSignInWithIdpResponse(json)
    }

    // MARK: - 2. Direct Firebase CreateAuthUri + WebSheet Flow (DEBUG only)

    #if canImport(UIKit) && DEBUG
    private func presentDirectGoogleSignInSheet(
        authURL: URL,
        config: ScrollingoFirebaseOAuthRuntimeConfig
    ) async throws -> URL {
        guard let presenter = Self.topMostViewController() else {
            throw ScrollingoGoogleOAuthError.invalidHandlerURL
        }
        return try await withCheckedThrowingContinuation { continuation in
            let sheet = ScrollingoGoogleOAuthWebSheetController(
                authURL: authURL,
                firebaseHost: "\(config.projectId).firebaseapp.com",
                encodedAppScheme: config.encodedAppScheme
            ) { [weak self] result in
                Task { @MainActor in
                    self?.activeSheetController = nil
                    switch result {
                    case .success(let callbackURL):
                        continuation.resume(returning: callbackURL)
                    case .failure(let error):
                        continuation.resume(throwing: error)
                    }
                }
            }
            let nav = UINavigationController(rootViewController: sheet)
            nav.modalPresentationStyle = .pageSheet
            if let presentation = nav.sheetPresentationController {
                presentation.detents = [.large()]
                presentation.prefersGrabberVisible = true
            }
            self.activeSheetController = sheet
            presenter.present(nav, animated: true)
        }
    }

    private static func topMostViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive || $0.activationState == .foregroundInactive }
        let keyWindow = scenes.flatMap { $0.windows }.first(where: { $0.isKeyWindow })
            ?? scenes.flatMap { $0.windows }.first
        guard var top = keyWindow?.rootViewController else { return nil }
        while let presented = top.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        return top
    }
    #endif

    public static func createGoogleAuthURI(
        config: ScrollingoFirebaseOAuthRuntimeConfig
    ) async throws -> (authURL: URL, sessionId: String, expectedState: String?) {
        guard let endpointURL = URL(string: "https://identitytoolkit.googleapis.com/v1/accounts:createAuthUri?key=\(config.apiKey)") else {
            throw ScrollingoGoogleOAuthError.invalidHandlerURL
        }
        let continueURI = "https://\(config.projectId).firebaseapp.com/__/auth/handler"
        let digest = SHA256.hash(data: Data(UUID().uuidString.utf8))
        let initialSessionId = digest.map { String(format: "%02x", $0) }.joined()

        var request = URLRequest(url: endpointURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(config.bundleId, forHTTPHeaderField: "X-Ios-Bundle-Identifier")

        let payload: [String: Any] = [
            "providerId": "google.com",
            "continueUri": continueURI,
            "authFlowType": "CODE_FLOW",
            "sessionId": initialSessionId,
            "customParameter": ["prompt": "select_account"],
            "oauthScope": "email profile openid"
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let authUriString = json["authUri"] as? String,
              let authURL = URL(string: authUriString) else {
            if let errDict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let errorObj = errDict["error"] as? [String: Any],
               let msg = errorObj["message"] as? String {
                throw ScrollingoGoogleOAuthError.firebaseAuthError(msg)
            }
            throw ScrollingoGoogleOAuthError.invalidHandlerURL
        }

        let returnedSessionId = (json["sessionId"] as? String) ?? initialSessionId
        let expectedState = URLComponents(url: authURL, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { $0.name == "state" })?
            .value
        return (authURL: authURL, sessionId: returnedSessionId, expectedState: expectedState)
    }

    public static func verifyOAuthState(expectedState: String?, callbackURL: URL) throws {
        guard let expected = expectedState, !expected.isEmpty else {
            throw ScrollingoGoogleOAuthError.stateMismatch
        }
        let outerItems = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?.queryItems ?? []

        if let err = outerItems.first(where: { $0.name == "error" || $0.name == "firebaseError" })?.value,
           !err.isEmpty {
            return
        }
        if let directState = outerItems.first(where: { $0.name == "state" })?.value {
            guard directState == expected else { throw ScrollingoGoogleOAuthError.stateMismatch }
            return
        }
        if let deepLinkStr = outerItems.first(where: { $0.name == "deep_link_id" })?.value,
           let deepComponents = URLComponents(string: deepLinkStr),
           let innerLink = deepComponents.queryItems?.first(where: { $0.name == "link" })?.value,
           let innerState = URLComponents(string: innerLink)?.queryItems?.first(where: { $0.name == "state" })?.value {
            guard innerState == expected else { throw ScrollingoGoogleOAuthError.stateMismatch }
            return
        }
        throw ScrollingoGoogleOAuthError.stateMismatch
    }

    public static func extractOAuthRequestURI(from callbackURL: URL) throws -> String {
        guard let outerComponents = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false) else {
            throw ScrollingoGoogleOAuthError.missingCallbackURL
        }
        let outerItems = outerComponents.queryItems ?? []

        if let oauthErr = outerItems.first(where: { $0.name == "error" })?.value {
            if oauthErr.localizedCaseInsensitiveContains("access_denied") || oauthErr.localizedCaseInsensitiveContains("cancel") {
                throw ScrollingoGoogleOAuthError.cancelledByUser
            }
            let desc = outerItems.first(where: { $0.name == "error_description" })?.value ?? oauthErr
            throw ScrollingoGoogleOAuthError.firebaseAuthError(desc)
        }
        if let errStr = outerItems.first(where: { $0.name == "firebaseError" })?.value {
            if errStr.localizedCaseInsensitiveContains("user-cancelled") || errStr.localizedCaseInsensitiveContains("canceled") {
                throw ScrollingoGoogleOAuthError.cancelledByUser
            }
            throw ScrollingoGoogleOAuthError.firebaseAuthError(parseFirebaseErrorJSON(errStr))
        }
        if let code = outerItems.first(where: { $0.name == "code" })?.value, !code.isEmpty {
            return callbackURL.absoluteString
        }
        if let deepLinkStr = outerItems.first(where: { $0.name == "deep_link_id" })?.value,
           let deepComponents = URLComponents(string: deepLinkStr) {
            let deepItems = deepComponents.queryItems ?? []
            if let errStr = deepItems.first(where: { $0.name == "firebaseError" })?.value {
                if errStr.localizedCaseInsensitiveContains("user-cancelled") || errStr.localizedCaseInsensitiveContains("canceled") {
                    throw ScrollingoGoogleOAuthError.cancelledByUser
                }
                throw ScrollingoGoogleOAuthError.firebaseAuthError(parseFirebaseErrorJSON(errStr))
            }
            if let innerLink = deepItems.first(where: { $0.name == "link" })?.value, !innerLink.isEmpty {
                return innerLink
            }
            return deepLinkStr
        }
        if let directLink = outerItems.first(where: { $0.name == "link" })?.value, !directLink.isEmpty {
            return directLink
        }
        throw ScrollingoGoogleOAuthError.missingCallbackURL
    }

    public static func exchangeOAuthCodeWithFirebase(
        requestURI: String,
        sessionId: String,
        config: ScrollingoFirebaseOAuthRuntimeConfig
    ) async throws -> ScrollingoGoogleOAuthProfile {
        guard let endpointURL = URL(string: "https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=\(config.apiKey)") else {
            throw ScrollingoGoogleOAuthError.invalidHandlerURL
        }
        var request = URLRequest(url: endpointURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(config.bundleId, forHTTPHeaderField: "X-Ios-Bundle-Identifier")

        let payload: [String: Any] = [
            "requestUri": requestURI,
            "sessionId": sessionId,
            "returnSecureToken": true,
            "returnIdpCredential": true
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw ScrollingoGoogleOAuthError.tokenExchangeFailed("Phản hồi mạng không hợp lệ.")
        }
        guard (200...299).contains(http.statusCode) else {
            if let errDict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let errorObj = errDict["error"] as? [String: Any],
               let msg = errorObj["message"] as? String {
                throw ScrollingoGoogleOAuthError.tokenExchangeFailed(msg)
            }
            throw ScrollingoGoogleOAuthError.tokenExchangeFailed("Mã lỗi HTTP \(http.statusCode)")
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ScrollingoGoogleOAuthError.tokenExchangeFailed("Không đọc được JSON phản hồi từ máy chủ.")
        }
        return try parseSignInWithIdpResponse(json)
    }

    public static func parseSignInWithIdpResponse(_ json: [String: Any]) throws -> ScrollingoGoogleOAuthProfile {
        var rawUserDict: [String: Any] = [:]
        if let rawUserInfoStr = json["rawUserInfo"] as? String,
           let rawData = rawUserInfoStr.data(using: .utf8),
           let parsed = try? JSONSerialization.jsonObject(with: rawData) as? [String: Any] {
            rawUserDict = parsed
        }
        let email = (json["email"] as? String) ?? (rawUserDict["email"] as? String) ?? ""
        guard !email.isEmpty else {
            throw ScrollingoGoogleOAuthError.tokenExchangeFailed("Tài khoản Google không trả về email.")
        }
        let googleSub = (rawUserDict["sub"] as? String)
            ?? (rawUserDict["id"] as? String)
            ?? (json["federatedId"] as? String)
            ?? (json["localId"] as? String)
            ?? email
        let displayName = (json["displayName"] as? String)
            ?? (json["fullName"] as? String)
            ?? (rawUserDict["name"] as? String)
            ?? String(email.split(separator: "@").first ?? "Người dùng Google")
        let photoURL = (json["photoUrl"] as? String) ?? (rawUserDict["picture"] as? String)
        let firebaseIdToken = (json["idToken"] as? String)
        let firebaseLocalId = (json["localId"] as? String)
        let firebaseRefreshToken = (json["refreshToken"] as? String)
        return ScrollingoGoogleOAuthProfile(
            googleSubjectId: googleSub,
            email: email,
            displayName: displayName,
            photoURL: photoURL,
            firebaseIdToken: firebaseIdToken,
            firebaseLocalId: firebaseLocalId,
            firebaseRefreshToken: firebaseRefreshToken
        )
    }

    private static func parseFirebaseErrorJSON(_ raw: String) -> String {
        if let data = raw.data(using: .utf8),
           let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let message = dict["message"] as? String ?? dict["code"] as? String {
            return message
        }
        return raw
    }

    private static func generateRandomURLSafeString(byteCount: Int = 32) -> String {
        var bytes = [UInt8](repeating: 0, count: byteCount)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        let rawData: Data
        if status == errSecSuccess {
            rawData = Data(bytes)
        } else {
            let key = SymmetricKey(size: .bits256)
            rawData = key.withUnsafeBytes { Data($0) }
        }
        return rawData
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func generatePKCECodeChallenge(for verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return Data(digest)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

#if canImport(UIKit) && DEBUG
@MainActor
private final class ScrollingoGoogleOAuthWebSheetController: UIViewController, WKNavigationDelegate, UIAdaptivePresentationControllerDelegate {
    private let authURL: URL
    private let firebaseHost: String
    private let encodedAppScheme: String
    private var completion: ((Result<URL, ScrollingoGoogleOAuthError>) -> Void)?

    private var webView: WKWebView!
    private let progressView = UIProgressView(progressViewStyle: .bar)
    private var progressObservation: NSKeyValueObservation?

    init(
        authURL: URL,
        firebaseHost: String,
        encodedAppScheme: String,
        completion: @escaping (Result<URL, ScrollingoGoogleOAuthError>) -> Void
    ) {
        self.authURL = authURL
        self.firebaseHost = firebaseHost.lowercased()
        self.encodedAppScheme = encodedAppScheme.lowercased()
        self.completion = completion
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        title = "Đăng nhập Google"

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "Hủy",
            style: .plain,
            target: self,
            action: #selector(didTapCancel)
        )
        navigationController?.presentationController?.delegate = self

        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.preferences.javaScriptCanOpenWindowsAutomatically = true

        webView = WKWebView(frame: .zero, configuration: config)
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.navigationDelegate = self
        webView.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_3_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.3 Mobile/15E148 Safari/604.1"

        progressView.translatesAutoresizingMaskIntoConstraints = false
        progressView.trackTintColor = .clear

        view.addSubview(webView)
        view.addSubview(progressView)

        NSLayoutConstraint.activate([
            progressView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            progressView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            progressView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            progressView.heightAnchor.constraint(equalToConstant: 2),

            webView.topAnchor.constraint(equalTo: progressView.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] wv, _ in
            Task { @MainActor in
                guard let self else { return }
                let progress = Float(wv.estimatedProgress)
                self.progressView.setProgress(progress, animated: true)
                self.progressView.isHidden = progress >= 1.0
            }
        }

        webView.load(URLRequest(url: authURL))
    }

    @objc private func didTapCancel() {
        finish(with: .failure(.cancelledByUser))
    }

    nonisolated func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        Task { @MainActor in
            self.finish(with: .failure(.cancelledByUser))
        }
    }

    private func finish(with result: Result<URL, ScrollingoGoogleOAuthError>) {
        guard let callback = completion else { return }
        completion = nil
        progressObservation?.invalidate()
        progressObservation = nil

        if presentingViewController != nil {
            dismiss(animated: true) {
                callback(result)
            }
        } else {
            callback(result)
        }
    }

    private func shouldInterceptCallbackURL(_ url: URL) -> Bool {
        if let scheme = url.scheme?.lowercased(),
           (scheme == encodedAppScheme || scheme.hasPrefix("com.googleusercontent.apps.")) {
            return true
        }
        if let host = url.host?.lowercased(),
           host == firebaseHost,
           url.path.hasPrefix("/__/auth/") {
            return true
        }
        return false
    }

    @objc(webView:decidePolicyForNavigationAction:decisionHandler:)
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
    ) {
        if let url = navigationAction.request.url, shouldInterceptCallbackURL(url) {
            decisionHandler(.cancel)
            finish(with: .success(url))
            return
        }
        decisionHandler(.allow)
    }

    @objc(webView:didReceiveServerRedirectForProvisionalNavigation:)
    func webView(
        _ webView: WKWebView,
        didReceiveServerRedirectForProvisionalNavigation navigation: WKNavigation!
    ) {
        if let url = webView.url, shouldInterceptCallbackURL(url) {
            webView.stopLoading()
            finish(with: .success(url))
        }
    }

    @objc(webView:didStartProvisionalNavigation:)
    func webView(
        _ webView: WKWebView,
        didStartProvisionalNavigation navigation: WKNavigation!
    ) {
        if let url = webView.url, shouldInterceptCallbackURL(url) {
            webView.stopLoading()
            finish(with: .success(url))
        }
    }
}
#endif

extension ScrollingoGoogleOAuthService: ASWebAuthenticationPresentationContextProviding {
    public func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        #if canImport(UIKit)
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        if let keyWindow = scenes.flatMap({ $0.windows }).first(where: { $0.isKeyWindow }) {
            return keyWindow
        }
        if let firstWindow = scenes.flatMap({ $0.windows }).first {
            return firstWindow
        }
        return ASPresentationAnchor()
        #else
        return ASPresentationAnchor()
        #endif
    }
}

