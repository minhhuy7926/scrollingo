import Foundation
import Testing
import SwiftData
import CryptoKit
@testable import VocabShield

@Suite("Sprint A: Keychain, PBKDF2, Cloud Sync & App Store Release Checks")
struct SprintASecurityAndSyncTests {

    @Test("A1: Keychain & PBKDF2-HMAC-SHA256 storage + automatic legacy SHA-256 upgrade")
    @MainActor
    func testKeychainPBKDF2AndLegacyUpgrade() throws {
        let suiteName = "test.sprintA.keychain.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        let keychain = ScrollingoKeychainStore(serviceName: "com.vocabshield.tests.keychain.\(UUID().uuidString)")
        defer {
            keychain.removeAllValues()
            defaults.removePersistentDomain(forName: suiteName)
        }

        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let manager = AccountSessionManager(defaults: defaults, keychainStore: keychain)

        let regResult = manager.registerAccount(
            displayName: "Học viên A1",
            username: "hocvien_a1",
            email: "a1@example.com",
            password: "StrongPassword!123",
            confirmPassword: "StrongPassword!123",
            context: context
        )
        _ = try regResult.get()

        // Không lưu email registry plaintext trong UserDefaults
        #expect(defaults.data(forKey: "scrollingo_email_accounts_registry_v1") == nil)
        let keychainRaw = try #require(keychain.data(forKey: "scrollingo_email_accounts_registry_v1"))
        let keychainJSON = String(decoding: keychainRaw, as: UTF8.self)
        #expect(keychainJSON.contains(ScrollingoPasswordHasher.pbkdf2Prefix))
        #expect(keychainJSON.contains("210000"))

        // Sai mật khẩu phải thất bại; đúng mật khẩu đăng nhập lại được
        let wrongSignIn = manager.signInWithIdentifier("a1@example.com", password: "WrongPassword!999", context: context)
        if case .success = wrongSignIn {
            Issue.record("Wrong password must fail")
        }
        let okSignIn = manager.signInWithIdentifier("@hocvien_a1", password: "StrongPassword!123", context: context)
        _ = try okSignIn.get()

        // Giả lập tài khoản SHA-256 cũ trong UserDefaults -> đăng nhập thành công phải tự nâng cấp lên PBKDF2 trong Keychain và xóa UserDefaults
        let legacySuite = "test.sprintA.legacy.\(UUID().uuidString)"
        let legacyDefaults = try #require(UserDefaults(suiteName: legacySuite))
        let legacyKeychain = ScrollingoKeychainStore(serviceName: "com.vocabshield.tests.legacy.\(UUID().uuidString)")
        defer {
            legacyKeychain.removeAllValues()
            legacyDefaults.removePersistentDomain(forName: legacySuite)
        }

        let legacySalt = "abc123salt"
        let legacyPass = "LegacyPass!99"
        let legacyDigest = SHA256.hash(data: Data("\(legacySalt):\(legacyPass)".utf8))
            .map { String(format: "%02x", $0) }
            .joined()
        let legacyRecord: [String: Any] = [
            "legacy@example.com": [
                "profile": [
                    "id": "email_legacy@example.com",
                    "provider": "email",
                    "displayName": "Legacy User",
                    "email": "legacy@example.com",
                    "signedInAt": 0
                ],
                "saltHex": legacySalt,
                "passwordHashHex": legacyDigest
            ]
        ]
        legacyDefaults.set(try JSONSerialization.data(withJSONObject: legacyRecord), forKey: "scrollingo_email_accounts_registry_v1")

        let legacyManager = AccountSessionManager(defaults: legacyDefaults, keychainStore: legacyKeychain)
        _ = try legacyManager.signInWithEmail(email: "legacy@example.com", password: legacyPass, context: context).get()

        #expect(legacyDefaults.data(forKey: "scrollingo_email_accounts_registry_v1") == nil)
        let upgradedRaw = try #require(legacyKeychain.data(forKey: "scrollingo_email_accounts_registry_v1"))
        let upgradedStr = String(decoding: upgradedRaw, as: UTF8.self)
        #expect(upgradedStr.contains(ScrollingoPasswordHasher.pbkdf2Prefix))
    }

    @Test("A2: Cloud Sync uses real local mutation timestamp (new device preserves remote collections, prefs & displayName)")
    @MainActor
    func testCloudSyncTimestampPreservesRemoteOnFreshDevice() async throws {
        let suiteName = "test.sprintA.sync.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        let keychain = ScrollingoKeychainStore(serviceName: "com.vocabshield.tests.sync.\(UUID().uuidString)")
        defer {
            keychain.removeAllValues()
            defaults.removePersistentDomain(forName: suiteName)
        }

        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        SampleVocabularySeeder.ensureBuiltInCatalogCollections(context: context)
        let allTopics = try context.fetch(FetchDescriptor<VocabularyTopic>())
        let sampleBuiltIn = try #require(allTopics.first(where: { $0.isBuiltIn }))
        sampleBuiltIn.isInMyLibrary = false
        sampleBuiltIn.isEnabled = false
        try context.save()

        var remotePrefs = AccountPreferencesSnapshot.cleanDefaults
        remotePrefs.preferredPronunciationAccent = "uk"
        remotePrefs.dailyWordGoal = 15
        remotePrefs.dailyNewWordsLimit = 30
        remotePrefs.streakFreezeTokensRemaining = 1

        let remoteDate = Date(timeIntervalSince1970: 1_780_000_000)
        let remotePayload = ScrollingoCloudSyncPayload(
            ownerId: "apple_test_sync",
            displayName: "Tên Trên Đám Mây",
            updatedAt: remoteDate,
            workspace: AccountWorkspaceSnapshot(
                wordProgress: [],
                builtInCollections: [
                    BuiltInCollectionStateSnapshot(
                        topicID: sampleBuiltIn.id,
                        stableKey: sampleBuiltIn.collectionStableID ?? sampleBuiltIn.name,
                        isInMyLibrary: true,
                        isEnabled: true,
                        sortOrder: 4
                    )
                ],
                customCollections: [],
                customWords: [],
                reviewRecords: [],
                activeSessionData: nil,
                preferences: remotePrefs
            )
        )
        let remoteDocData = try ScrollingoCloudSyncService.encodeFirestoreDocument(payload: remotePayload)

        final class SyncCaptureBox: @unchecked Sendable {
            var patchedBodyData: Data?
        }
        let capture = SyncCaptureBox()

        let mockTransport: ScrollingoCloudSyncService.NetworkTransport = { request in
            guard let url = request.url else { throw URLError(.badURL) }
            if request.httpMethod == "GET" {
                let resp = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
                return (remoteDocData, resp)
            }
            if request.httpMethod == "PATCH" {
                capture.patchedBodyData = request.httpBody
                let resp = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
                return (Data("{}".utf8), resp)
            }
            let resp = HTTPURLResponse(url: url, statusCode: 404, httpVersion: nil, headerFields: nil)!
            return (Data(), resp)
        }

        let manager = AccountSessionManager(defaults: defaults, keychainStore: keychain)
        let syncService = ScrollingoCloudSyncService(defaults: defaults, keychainStore: keychain, networkTransport: mockTransport)

        // Thiết bị mới đăng nhập lần đầu -> chưa có mutation local nào (`lastLocalWorkspaceMutationDate == nil`)
        _ = manager.handleAppleSignInCompletion(
            userIdentifier: "test_sync",
            email: "sync@example.com",
            fullName: nil,
            identityToken: nil,
            context: context
        )
        syncService.saveFirebaseSession(
            ownerId: manager.currentAccount.id,
            uid: "uid_apple_sync",
            idToken: "fb_token_123",
            refreshToken: "fb_refresh_123"
        )

        #expect(manager.lastLocalWorkspaceMutationDate(for: manager.currentAccount.id) == nil)
        let outcome = await syncService.syncActiveAccount(context: context, accountManager: manager)
        _ = try outcome.get()

        let patchedData = try #require(capture.patchedBodyData)
        let patched = try ScrollingoCloudSyncService.decodeFirestoreDocument(data: patchedData)
        #expect(patched.displayName == "Tên Trên Đám Mây")
        #expect(patched.workspace.preferences.dailyWordGoal == 15)
        #expect(patched.workspace.preferences.dailyNewWordsLimit == 30)
        #expect(patched.workspace.builtInCollections.first(where: { $0.topicID == sampleBuiltIn.id })?.isInMyLibrary == true)
        #expect(manager.currentAccount.displayName == "Tên Trên Đám Mây")
        #expect(manager.lastLocalWorkspaceMutationDate(for: manager.currentAccount.id) != nil)
    }

    @Test("A3: Guideline 5.1.1(v) account deletion deletes Firestore doc + Auth user, and fails closed on remote error")
    @MainActor
    func testRemoteAccountDeletionAndFailClosed() async throws {
        let suiteName = "test.sprintA.delete.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        let keychain = ScrollingoKeychainStore(serviceName: "com.vocabshield.tests.delete.\(UUID().uuidString)")
        defer {
            keychain.removeAllValues()
            defaults.removePersistentDomain(forName: suiteName)
        }

        final class DeleteRequestLog: @unchecked Sendable {
            var shouldFailDelete = true
            var sawFirestoreDelete = false
            var sawAuthDelete = false
        }
        let reqLog = DeleteRequestLog()

        let transport: ScrollingoCloudSyncService.NetworkTransport = { request in
            guard let url = request.url else { throw URLError(.badURL) }
            if url.host == "firestore.googleapis.com" && request.httpMethod == "DELETE" {
                reqLog.sawFirestoreDelete = true
                let code = reqLog.shouldFailDelete ? 500 : 200
                return (Data("{}".utf8), HTTPURLResponse(url: url, statusCode: code, httpVersion: nil, headerFields: nil)!)
            }
            if url.absoluteString.contains("accounts:delete") && request.httpMethod == "POST" {
                reqLog.sawAuthDelete = true
                return (Data("{}".utf8), HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
            }
            return (Data(), HTTPURLResponse(url: url, statusCode: 404, httpVersion: nil, headerFields: nil)!)
        }

        let db = DatabaseService(inMemory: true)
        let context = db.mainContext
        let manager = AccountSessionManager(defaults: defaults, keychainStore: keychain)
        let avatarService = AvatarStorageService(defaults: defaults)
        let syncService = ScrollingoCloudSyncService(defaults: defaults, keychainStore: keychain, networkTransport: transport)

        _ = manager.handleAppleSignInCompletion(
            userIdentifier: "apple_del_user",
            email: "del@example.com",
            fullName: nil,
            identityToken: nil,
            context: context
        )
        let appleOwnerID = manager.currentAccount.id
        syncService.saveFirebaseSession(
            ownerId: appleOwnerID,
            uid: "uid_apple_del",
            idToken: "fb_id_token",
            refreshToken: nil
        )

        // 1. Khi xóa trên server lỗi -> không được xóa local và trả về failure
        reqLog.shouldFailDelete = true
        let failedResult = await manager.deleteActiveAccount(
            context: context,
            avatarService: avatarService,
            cloudSyncService: syncService
        )
        if case .success = failedResult {
            Issue.record("Account deletion must fail when remote Firestore deletion fails")
        }
        #expect(manager.currentAccount.id == appleOwnerID)
        #expect(syncService.loadFirebaseSession(for: appleOwnerID) != nil)

        // 2. Khi xóa trên Firestore + Auth đều 200 -> xóa sạch session Keychain & chuyển về guest_local
        reqLog.shouldFailDelete = false
        reqLog.sawFirestoreDelete = false
        reqLog.sawAuthDelete = false
        let successResult = await manager.deleteActiveAccount(
            context: context,
            avatarService: avatarService,
            cloudSyncService: syncService
        )
        _ = try successResult.get()
        #expect(reqLog.sawFirestoreDelete == true)
        #expect(reqLog.sawAuthDelete == true)
        #expect(syncService.loadFirebaseSession(for: appleOwnerID) == nil)
        #expect(manager.currentAccount.id == "guest_local")
    }

    @Test("A4: OAuth encoder, fail-closed state check & Info.plist + all 4 Extension PrivacyInfo manifests")
    @MainActor
    func testOAuthSecurityAndAppStoreManifests() throws {
        // 1. Form URL encoding escapes +, &, =, /
        let encoded = ScrollingoFormURLEncoder.encodeComponent("a+b&c=d/e")
        #expect(encoded == "a%2Bb%26c%3Dd%2Fe")

        // 2. State validation fails closed on nil or empty expectedState
        let callbackURL = try #require(URL(string: "https://scrollingo-d0814.firebaseapp.com/__/auth/handler?state=abc&code=123"))
        var failedOnNil = false
        do {
            try ScrollingoGoogleOAuthService.verifyOAuthState(expectedState: nil, callbackURL: callbackURL)
        } catch let err as ScrollingoGoogleOAuthError {
            failedOnNil = (err == .stateMismatch)
        }
        #expect(failedOnNil == true)

        var failedOnEmpty = false
        do {
            try ScrollingoGoogleOAuthService.verifyOAuthState(expectedState: "", callbackURL: callbackURL)
        } catch let err as ScrollingoGoogleOAuthError {
            failedOnEmpty = (err == .stateMismatch)
        }
        #expect(failedOnEmpty == true)

        // 3. Info.plist export compliance & iPhone/iPad orientations (đọc trực tiếp Info.plist trong bundle vì CoreFoundation lọc khóa ~ipad ở runtime trên iPhone)
        let infoPlistURL = Bundle.main.bundleURL.appendingPathComponent("Info.plist")
        let infoData = try Data(contentsOf: infoPlistURL)
        let info = try #require(try PropertyListSerialization.propertyList(from: infoData, format: nil) as? [String: Any])
        #expect((info["ITSAppUsesNonExemptEncryption"] as? Bool) == false)
        #expect(info["UIRequiresFullScreen"] == nil)
        let iphoneOrientations = try #require(info["UISupportedInterfaceOrientations"] as? [String])
        #expect(iphoneOrientations == ["UIInterfaceOrientationPortrait"])
        let ipadOrientations = try #require(info["UISupportedInterfaceOrientations~ipad"] as? [String])
        #expect(Set(ipadOrientations) == Set([
            "UIInterfaceOrientationPortrait",
            "UIInterfaceOrientationPortraitUpsideDown",
            "UIInterfaceOrientationLandscapeLeft",
            "UIInterfaceOrientationLandscapeRight"
        ]))

        // 4. Cả 4 App Extensions trong PlugIns/ đều nhúng PrivacyInfo.xcprivacy hợp lệ
        let plugInsURL = try #require(Bundle.main.builtInPlugInsURL)
        let expectedExtensions = [
            "DeviceActivityMonitorExtension.appex",
            "ShieldConfigurationExtension.appex",
            "ShieldActionExtension.appex",
            "ScrollingoWidgetExtension.appex"
        ]
        for appexName in expectedExtensions {
            let manifestURL = plugInsURL.appendingPathComponent(appexName).appendingPathComponent("PrivacyInfo.xcprivacy")
            #expect(FileManager.default.fileExists(atPath: manifestURL.path), "Missing PrivacyInfo.xcprivacy in \(appexName)")
            let data = try Data(contentsOf: manifestURL)
            let plist = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
            let apiTypes = try #require(plist["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
            let udEntry = try #require(apiTypes.first(where: { ($0["NSPrivacyAccessedAPIType"] as? String) == "NSPrivacyAccessedAPICategoryUserDefaults" }))
            let reasons = try #require(udEntry["NSPrivacyAccessedAPITypeReasons"] as? [String])
            #expect(reasons.contains("1C8F.1"))
        }
    }
}
