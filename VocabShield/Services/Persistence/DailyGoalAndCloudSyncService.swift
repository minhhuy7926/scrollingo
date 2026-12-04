import Foundation
import SwiftData
#if canImport(UIKit)
import UIKit
#endif

/// Quản lý Mục tiêu học hàng ngày (5/10/15 từ) và Lá chắn bảo vệ chuỗi (Streak Freeze).
public enum DailyGoalAndStreakService {
    public static let dailyWordGoalKey = "dailyWordGoal"
    public static let dailyNewWordsLimitKey = "dailyNewWordsLimit"
    public static let streakFreezeEnabledKey = "streakFreezeEnabled"
    public static let streakFreezeTokensKey = "streakFreezeTokensRemaining"
    public static let streakFreezeUsedDaysKey = "streakFreezeUsedDayKeys"

    public static let defaultDailyWordGoal: Int = 5
    public static let unlimitedNewWordsPerDay: Int = 0
    public static let defaultDailyNewWordsLimit: Int = 20
    public static let maxFreezeTokens: Int = 2
    public static let supportedDailyGoals: [Int] = [5, 10, 15, 20]
    public static let supportedDailyNewWordsLimits: [Int] = [5, 10, 15, 20, 30, 0]

    public static func currentDailyWordGoal(defaults: UserDefaults = .standard) -> Int {
        let saved = defaults.integer(forKey: dailyWordGoalKey)
        return supportedDailyGoals.contains(saved) ? saved : defaultDailyWordGoal
    }

    public static func setDailyWordGoal(_ goal: Int, defaults: UserDefaults = .standard) {
        let clamped = supportedDailyGoals.contains(goal) ? goal : defaultDailyWordGoal
        defaults.set(clamped, forKey: dailyWordGoalKey)
    }

    public static func currentDailyNewWordsLimit(defaults: UserDefaults = .standard) -> Int {
        guard defaults.object(forKey: dailyNewWordsLimitKey) != nil else {
            return defaultDailyNewWordsLimit
        }
        let saved = defaults.integer(forKey: dailyNewWordsLimitKey)
        return supportedDailyNewWordsLimits.contains(saved) ? saved : defaultDailyNewWordsLimit
    }

    public static func setDailyNewWordsLimit(_ limit: Int, defaults: UserDefaults = .standard) {
        let clamped = supportedDailyNewWordsLimits.contains(limit) ? limit : defaultDailyNewWordsLimit
        defaults.set(clamped, forKey: dailyNewWordsLimitKey)
    }

    public static func remainingNewWordsQuotaToday(learnedNewToday: Int, limit: Int) -> Int? {
        guard limit > 0 else { return nil }
        return max(0, limit - max(0, learnedNewToday))
    }

    public static func effectiveNewWordsCountForSession(
        requestedPerSession: Int,
        learnedNewToday: Int,
        dailyLimit: Int
    ) -> Int {
        let safePerSession = max(1, requestedPerSession)
        guard let remaining = remainingNewWordsQuotaToday(learnedNewToday: learnedNewToday, limit: dailyLimit) else {
            return safePerSession
        }
        return min(safePerSession, remaining)
    }

    public static func isStreakFreezeEnabled(defaults: UserDefaults = .standard) -> Bool {
        if defaults.object(forKey: streakFreezeEnabledKey) == nil {
            return true
        }
        return defaults.bool(forKey: streakFreezeEnabledKey)
    }

    public static func currentFreezeTokens(defaults: UserDefaults = .standard) -> Int {
        if defaults.object(forKey: streakFreezeTokensKey) == nil {
            return maxFreezeTokens
        }
        return max(0, min(maxFreezeTokens, defaults.integer(forKey: streakFreezeTokensKey)))
    }

    public static func usedFreezeDayKeys(defaults: UserDefaults = .standard) -> [String] {
        defaults.stringArray(forKey: streakFreezeUsedDaysKey) ?? []
    }

    public static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    /// Tính chuỗi ngày học liên tục có hỗ trợ Streak Freeze khi lỡ đúng 1 ngày (ví dụ hôm qua chưa học nhưng hôm kia có học).
    public static func evaluateStreakWithFreeze(
        activeStudyDays: Set<Date>,
        todayStart: Date,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard
    ) -> (streak: Int, isProtectedToday: Bool, tokensRemaining: Int) {
        var tokens = currentFreezeTokens(defaults: defaults)
        guard !activeStudyDays.isEmpty else {
            return (0, false, tokens)
        }

        let activeDayKeys = Set(activeStudyDays.map { dayKey(for: $0, calendar: calendar) })
        var usedFreezeKeys = Set(usedFreezeDayKeys(defaults: defaults))

        let todayKey = dayKey(for: todayStart, calendar: calendar)
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: todayStart),
              let twoDaysAgo = calendar.date(byAdding: .day, value: -2, to: todayStart) else {
            let single = activeDayKeys.contains(todayKey) ? 1 : 0
            return (single, false, tokens)
        }
        let yesterdayKey = dayKey(for: yesterday, calendar: calendar)
        let twoDaysAgoKey = dayKey(for: twoDaysAgo, calendar: calendar)

        var checkDay: Date?
        var isProtectedToday = false

        if activeDayKeys.contains(todayKey) {
            checkDay = todayStart
            isProtectedToday = usedFreezeKeys.contains(yesterdayKey)
        } else if activeDayKeys.contains(yesterdayKey) {
            checkDay = yesterday
            isProtectedToday = false
        } else if activeDayKeys.contains(twoDaysAgoKey) {
            if usedFreezeKeys.contains(yesterdayKey) {
                isProtectedToday = true
                checkDay = twoDaysAgo
            } else if isStreakFreezeEnabled(defaults: defaults), tokens > 0 {
                tokens -= 1
                usedFreezeKeys.insert(yesterdayKey)
                defaults.set(tokens, forKey: streakFreezeTokensKey)
                defaults.set(Array(usedFreezeKeys).sorted(), forKey: streakFreezeUsedDaysKey)
                isProtectedToday = true
                checkDay = twoDaysAgo
            } else {
                return (0, false, tokens)
            }
        } else {
            return (0, false, tokens)
        }

        var streak = 0
        var cursor = checkDay
        var remainingGuard = 1095
        while let current = cursor, remainingGuard > 0 {
            remainingGuard -= 1
            let key = dayKey(for: current, calendar: calendar)
            if activeDayKeys.contains(key) {
                streak += 1
            } else if !usedFreezeKeys.contains(key) {
                break
            }
            cursor = calendar.date(byAdding: .day, value: -1, to: current)
        }

        return (streak, isProtectedToday, tokens)
    }
}

/// Dữ liệu đồng bộ đám mây (Firestore / Sao lưu JSON) cô lập theo từng tài khoản.
public struct ScrollingoCloudSyncPayload: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var ownerId: String
    public var displayName: String
    public var updatedAt: Date
    public var workspace: AccountWorkspaceSnapshot
    public var avatarBase64: String?

    public init(
        schemaVersion: Int = 1,
        ownerId: String,
        displayName: String,
        updatedAt: Date = Date(),
        workspace: AccountWorkspaceSnapshot,
        avatarBase64: String? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.ownerId = ownerId
        self.displayName = displayName
        self.updatedAt = updatedAt
        self.workspace = workspace
        self.avatarBase64 = avatarBase64
    }
}

public enum ScrollingoCloudSyncError: LocalizedError, Equatable {
    case guestAccountNotSupported
    case missingFirebaseSession
    case missingFirebaseConfig
    case invalidEndpoint
    case firestoreError(String)
    case malformedBackup
    case accountChangedDuringSync

    public var errorDescription: String? {
        switch self {
        case .guestAccountNotSupported:
            return "Đăng nhập bằng Google hoặc Apple để sao lưu tiến độ học giữa các thiết bị."
        case .missingFirebaseSession:
            return "Vui lòng đăng nhập lại bằng Google để bật sao lưu tiến độ."
        case .missingFirebaseConfig:
            return "Tính năng sao lưu trực tuyến tạm thời chưa sẵn sàng. Tiến độ vẫn được lưu an toàn trên iPhone."
        case .invalidEndpoint:
            return "Không thể kết nối máy chủ sao lưu. Vui lòng thử lại sau."
        case .firestoreError(let detail):
            return detail
        case .malformedBackup:
            return "Tệp sao lưu Scrollingo không hợp lệ hoặc bị hỏng."
        case .accountChangedDuringSync:
            return "Tài khoản đã thay đổi trong lúc đồng bộ. Đã hủy ghi đè để bảo vệ dữ liệu."
        }
    }
}

/// Phiên xác thực Firebase lưu riêng theo `ownerId` để gọi Firestore REST API & tự làm mới `idToken`.
public struct ScrollingoFirebaseUserSession: Codable, Equatable, Sendable {
    public var uid: String
    public var idToken: String
    public var refreshToken: String?
    public var updatedAt: Date

    public init(uid: String, idToken: String, refreshToken: String? = nil, updatedAt: Date = Date()) {
        self.uid = uid
        self.idToken = idToken
        self.refreshToken = refreshToken
        self.updatedAt = updatedAt
    }
}

/// Lý do kích hoạt tự động sao lưu đám mây ở nền.
public enum CloudAutoSyncReason: String, Sendable {
    case appLaunch
    case accountSignedIn
    case studyProgressUpdated
    case appBackgrounded
}

/// Dịch vụ Cloud Sync qua Firebase Firestore REST API (`scrollingo-d0814`) & Sao lưu/Khôi phục JSON ngoại tuyến.
@MainActor
public final class ScrollingoCloudSyncService: ObservableObject {
    public static let shared = ScrollingoCloudSyncService()
    public nonisolated static let autoBackupEnabledKey = "scrollingo_auto_cloud_backup_enabled_v1"
    public nonisolated static let defaultAutoSyncCooldownSeconds: TimeInterval = 45

    @Published public private(set) var isSyncing: Bool = false
    @Published public private(set) var lastSyncedAt: Date?
    @Published public private(set) var lastStatusMessage: String?
    @Published public private(set) var lastAutoSyncAttemptAt: Date?

    public typealias NetworkTransport = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    private let defaults: UserDefaults
    private let keychainStore: ScrollingoKeychainStore
    private let networkTransport: NetworkTransport
    private let sessionPrefix = "scrollingo_firebase_session_v1_"
    private let legacyIdTokenPrefix = "scrollingo_firebase_idtoken_v1_"
    private let lastSyncPrefix = "scrollingo_cloud_last_sync_v1_"
    private var activeAutoSyncTask: Task<Void, Never>?

    public init(
        defaults: UserDefaults = .standard,
        keychainStore: ScrollingoKeychainStore? = nil,
        networkTransport: @escaping NetworkTransport = { try await URLSession.shared.data(for: $0) }
    ) {
        self.defaults = defaults
        self.keychainStore = keychainStore ?? ScrollingoKeychainStore.resolved(for: defaults)
        self.networkTransport = networkTransport
    }

    public var isAutoBackupEnabled: Bool {
        get { defaults.object(forKey: Self.autoBackupEnabledKey) as? Bool ?? true }
        set {
            defaults.set(newValue, forKey: Self.autoBackupEnabledKey)
            objectWillChange.send()
        }
    }

    public func markAutoSyncAttempt(at date: Date = Date()) {
        lastAutoSyncAttemptAt = date
    }

    public func canRunAutoSync(
        for profile: AccountProfile,
        force: Bool,
        hasRuntimeConfig: Bool,
        now: Date = Date(),
        cooldownSeconds: TimeInterval = ScrollingoCloudSyncService.defaultAutoSyncCooldownSeconds
    ) -> Bool {
        guard isAutoBackupEnabled else { return false }
        guard profile.provider != .guest else { return false }
        guard !isSyncing else { return false }
        guard hasRuntimeConfig else { return false }
        guard loadFirebaseSession(for: profile.id) != nil else { return false }
        if !force, let lastAttempt = lastAutoSyncAttemptAt,
           now.timeIntervalSince(lastAttempt) < cooldownSeconds {
            return false
        }
        return true
    }

    public func canRunAutoSync(
        for profile: AccountProfile,
        force: Bool,
        now: Date = Date(),
        cooldownSeconds: TimeInterval = ScrollingoCloudSyncService.defaultAutoSyncCooldownSeconds
    ) -> Bool {
        canRunAutoSync(
            for: profile,
            force: force,
            hasRuntimeConfig: ScrollingoFirebaseConfigService.shared.loadRuntimeOAuthConfig() != nil,
            now: now,
            cooldownSeconds: cooldownSeconds
        )
    }

    public func scheduleAutoSyncIfEligible(
        context: ModelContext,
        accountManager: AccountSessionManager? = nil,
        reason: CloudAutoSyncReason,
        force: Bool = false
    ) {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else {
            return
        }
        guard activeAutoSyncTask == nil else { return }

        let resolvedAccountManager = accountManager ?? .shared
        let profile = resolvedAccountManager.currentAccount
        guard canRunAutoSync(for: profile, force: force) else { return }

        lastAutoSyncAttemptAt = Date()
        activeAutoSyncTask = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.activeAutoSyncTask = nil }

            #if canImport(UIKit)
            var bgTaskID: UIBackgroundTaskIdentifier = .invalid
            if reason == .appBackgrounded {
                bgTaskID = UIApplication.shared.beginBackgroundTask(withName: "ScrollingoAutoCloudBackup") {
                    if bgTaskID != .invalid {
                        UIApplication.shared.endBackgroundTask(bgTaskID)
                        bgTaskID = .invalid
                    }
                }
            }
            defer {
                if bgTaskID != .invalid {
                    UIApplication.shared.endBackgroundTask(bgTaskID)
                    bgTaskID = .invalid
                }
            }
            #endif

            let outcome = await self.syncActiveAccount(context: context, accountManager: resolvedAccountManager)
            if case .success = outcome {
                VocabularyStatisticsService.shared.refreshIfNeeded(
                    context: context,
                    force: true,
                    triggerCloudSync: false
                )
            }
        }
    }

    public func saveFirebaseSession(
        ownerId: String,
        uid: String,
        idToken: String,
        refreshToken: String?
    ) {
        let cleanOwner = ownerId.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanUID = uid.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanToken = idToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanOwner.isEmpty, !cleanUID.isEmpty, !cleanToken.isEmpty else { return }
        let session = ScrollingoFirebaseUserSession(
            uid: cleanUID,
            idToken: cleanToken,
            refreshToken: refreshToken,
            updatedAt: Date()
        )
        if let encoded = try? JSONEncoder().encode(session) {
            keychainStore.setData(encoded, forKey: sessionPrefix + cleanOwner)
            defaults.removeObject(forKey: sessionPrefix + cleanOwner)
            defaults.removeObject(forKey: legacyIdTokenPrefix + cleanOwner)
        }
    }

    public func loadFirebaseSession(for ownerId: String) -> ScrollingoFirebaseUserSession? {
        let key = sessionPrefix + ownerId
        if let keychainData = keychainStore.data(forKey: key),
           let decoded = try? JSONDecoder().decode(ScrollingoFirebaseUserSession.self, from: keychainData) {
            return decoded
        }
        if let legacyData = defaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode(ScrollingoFirebaseUserSession.self, from: legacyData) {
            keychainStore.setData(legacyData, forKey: key)
            defaults.removeObject(forKey: key)
            return decoded
        }
        return nil
    }

    public func clearFirebaseSession(for ownerId: String) {
        keychainStore.removeValue(forKey: sessionPrefix + ownerId)
        defaults.removeObject(forKey: sessionPrefix + ownerId)
        defaults.removeObject(forKey: legacyIdTokenPrefix + ownerId)
        defaults.removeObject(forKey: lastSyncPrefix + ownerId)
    }

    public func lastSyncedDate(for ownerId: String) -> Date? {
        defaults.object(forKey: lastSyncPrefix + ownerId) as? Date
    }

    // MARK: - Pure Firestore Codec & Deterministic Safe Merge

    public static func encodeFirestoreDocument(payload: ScrollingoCloudSyncPayload) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let jsonData = try encoder.encode(payload)
        guard let payloadString = String(data: jsonData, encoding: .utf8) else {
            throw ScrollingoCloudSyncError.malformedBackup
        }
        let isoFormatter = ISO8601DateFormatter()
        let firestoreDoc: [String: Any] = [
            "fields": [
                "ownerId": ["stringValue": payload.ownerId],
                "displayName": ["stringValue": payload.displayName],
                "schemaVersion": ["integerValue": "\(payload.schemaVersion)"],
                "updatedAtIso": ["stringValue": isoFormatter.string(from: payload.updatedAt)],
                "payloadJson": ["stringValue": payloadString]
            ]
        ]
        return try JSONSerialization.data(withJSONObject: firestoreDoc)
    }

    public static func decodeFirestoreDocument(data: Data) throws -> ScrollingoCloudSyncPayload {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let fields = json["fields"] as? [String: Any],
              let payloadField = fields["payloadJson"] as? [String: Any],
              let payloadString = payloadField["stringValue"] as? String,
              let payloadData = payloadString.data(using: .utf8) else {
            throw ScrollingoCloudSyncError.malformedBackup
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(ScrollingoCloudSyncPayload.self, from: payloadData)
    }

    public static func mergePayloads(
        local: ScrollingoCloudSyncPayload,
        remote: ScrollingoCloudSyncPayload
    ) -> ScrollingoCloudSyncPayload {
        let remoteIsNewer = remote.updatedAt > local.updatedAt

        // 1. Hợp nhất tiến độ từ vựng: giữ bản có lần ôn mới hơn hoặc cấp độ/điểm đúng cao hơn, đồng thời union ngữ cảnh đã nhớ
        var progressByWordID = Dictionary(uniqueKeysWithValues: local.workspace.wordProgress.map { ($0.wordID, $0) })
        for remoteProg in remote.workspace.wordProgress {
            if let existing = progressByWordID[remoteProg.wordID] {
                let existingDate = existing.lastReviewedAt ?? existing.learnedAt ?? .distantPast
                let remoteDate = remoteProg.lastReviewedAt ?? remoteProg.learnedAt ?? .distantPast
                let takeRemote: Bool
                if remoteDate != existingDate {
                    takeRemote = remoteDate > existingDate
                } else if remoteProg.repetitionLevel != existing.repetitionLevel {
                    takeRemote = remoteProg.repetitionLevel > existing.repetitionLevel
                } else {
                    takeRemote = remoteProg.correctCount > existing.correctCount
                }
                var mergedProg = takeRemote ? remoteProg : existing
                mergedProg.distinctRecallContextHashesRaw = VocabularyWord.mergeDistinctContextHashesRaw(
                    existing.distinctRecallContextHashesRaw,
                    remoteProg.distinctRecallContextHashesRaw
                )
                mergedProg.recentExampleHistoryRaw = VocabularyWord.mergeRecentExampleHistoryRaw(
                    existing.recentExampleHistoryRaw,
                    remoteProg.recentExampleHistoryRaw
                )
                mergedProg.skillProfileJSON = SkillTracker.mergeProfilesJSON(
                    existing.skillProfileJSON,
                    remoteProg.skillProfileJSON
                )
                progressByWordID[remoteProg.wordID] = mergedProg
            } else {
                progressByWordID[remoteProg.wordID] = remoteProg
            }
        }

        // 2. Hợp nhất toàn bộ lịch sử ôn tập (union theo ID và eventKey để không ghi trùng)
        var reviewsByID = Dictionary(uniqueKeysWithValues: local.workspace.reviewRecords.map { ($0.id, $0) })
        var seenEventKeys = Set(local.workspace.reviewRecords.compactMap { r -> String? in
            guard let k = r.eventKey?.trimmingCharacters(in: .whitespacesAndNewlines), !k.isEmpty else { return nil }
            return k
        })
        for r in remote.workspace.reviewRecords where reviewsByID[r.id] == nil {
            if let key = r.eventKey?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty {
                guard seenEventKeys.insert(key).inserted else { continue }
            }
            reviewsByID[r.id] = r
        }

        // 3. Hợp nhất từ tự thêm (union theo ID)
        var customWordsByID = Dictionary(uniqueKeysWithValues: local.workspace.customWords.map { ($0.id, $0) })
        for w in remote.workspace.customWords {
            if customWordsByID[w.id] == nil || remoteIsNewer {
                customWordsByID[w.id] = w
            }
        }

        // 4. Hợp nhất bộ từ tự tạo (union theo ID & hợp nhất danh sách wordIDs)
        var collectionsByID = Dictionary(uniqueKeysWithValues: local.workspace.customCollections.map { ($0.id, $0) })
        for col in remote.workspace.customCollections {
            if var existing = collectionsByID[col.id] {
                var mergedIDs = existing.wordIDs
                var seen = Set(mergedIDs)
                for wid in col.wordIDs where seen.insert(wid).inserted {
                    mergedIDs.append(wid)
                }
                if remoteIsNewer {
                    existing = CustomCollectionSnapshot(
                        id: col.id,
                        name: col.name,
                        iconName: col.iconName,
                        colorHex: col.colorHex,
                        summaryText: col.summaryText,
                        cefrLevelTag: col.cefrLevelTag,
                        sortOrder: col.sortOrder,
                        isInMyLibrary: col.isInMyLibrary,
                        isEnabled: col.isEnabled,
                        createdAt: min(existing.createdAt, col.createdAt),
                        wordIDs: mergedIDs
                    )
                } else {
                    existing = CustomCollectionSnapshot(
                        id: existing.id,
                        name: existing.name,
                        iconName: existing.iconName,
                        colorHex: existing.colorHex,
                        summaryText: existing.summaryText,
                        cefrLevelTag: existing.cefrLevelTag,
                        sortOrder: existing.sortOrder,
                        isInMyLibrary: existing.isInMyLibrary,
                        isEnabled: existing.isEnabled,
                        createdAt: min(existing.createdAt, col.createdAt),
                        wordIDs: mergedIDs
                    )
                }
                collectionsByID[col.id] = existing
            } else {
                collectionsByID[col.id] = col
            }
        }

        let chosenBuiltIn = remoteIsNewer ? remote.workspace.builtInCollections : local.workspace.builtInCollections
        let chosenPrefs = remoteIsNewer ? remote.workspace.preferences : local.workspace.preferences
        let chosenSession = remoteIsNewer ? (remote.workspace.activeSessionData ?? local.workspace.activeSessionData) : (local.workspace.activeSessionData ?? remote.workspace.activeSessionData)
        let chosenAvatar = remoteIsNewer ? (remote.avatarBase64 ?? local.avatarBase64) : (local.avatarBase64 ?? remote.avatarBase64)

        let mergedWorkspace = AccountWorkspaceSnapshot(
            wordProgress: Array(progressByWordID.values),
            builtInCollections: chosenBuiltIn,
            customCollections: Array(collectionsByID.values).sorted { $0.createdAt < $1.createdAt },
            customWords: Array(customWordsByID.values).sorted { $0.createdAt < $1.createdAt },
            reviewRecords: Array(reviewsByID.values).sorted { $0.reviewedAt < $1.reviewedAt },
            activeSessionData: chosenSession,
            preferences: chosenPrefs
        )

        return ScrollingoCloudSyncPayload(
            schemaVersion: max(local.schemaVersion, remote.schemaVersion),
            ownerId: local.ownerId,
            displayName: remoteIsNewer ? remote.displayName : local.displayName,
            updatedAt: Date(),
            workspace: mergedWorkspace,
            avatarBase64: chosenAvatar
        )
    }

    // MARK: - Live Firestore REST Sync & Offline JSON Export/Import

    public func syncActiveAccount(
        context: ModelContext,
        accountManager: AccountSessionManager? = nil,
        avatarService: AvatarStorageService = .shared
    ) async -> Result<String, Error> {
        let accountManager = accountManager ?? .shared
        let profile = accountManager.currentAccount
        guard profile.provider != .guest else {
            let err = ScrollingoCloudSyncError.guestAccountNotSupported
            lastStatusMessage = err.localizedDescription
            return .failure(err)
        }
        guard var session = loadFirebaseSession(for: profile.id) else {
            let err = ScrollingoCloudSyncError.missingFirebaseSession
            lastStatusMessage = err.localizedDescription
            return .failure(err)
        }
        guard let config = ScrollingoFirebaseConfigService.shared.loadRuntimeOAuthConfig() else {
            let err = ScrollingoCloudSyncError.missingFirebaseConfig
            lastStatusMessage = err.localizedDescription
            return .failure(err)
        }

        isSyncing = true
        defer { isSyncing = false }

        let expectedOwnerID = profile.id

        do {
            let localWorkspace = accountManager.buildCurrentWorkspaceSnapshot(context: context)
            let localMutationDate = accountManager.lastLocalWorkspaceMutationDate(for: expectedOwnerID) ?? .distantPast
            let localPayload = ScrollingoCloudSyncPayload(
                ownerId: expectedOwnerID,
                displayName: profile.displayName,
                updatedAt: localMutationDate,
                workspace: localWorkspace,
                avatarBase64: encodeAvatarBase64(ownerId: expectedOwnerID, avatarService: avatarService)
            )

            guard let docURL = URL(string: "https://firestore.googleapis.com/v1/projects/\(config.projectId)/databases/(default)/documents/scrollingo_users/\(session.uid)") else {
                throw ScrollingoCloudSyncError.invalidEndpoint
            }

            // 1. Lấy bản từ Firestore (làm mới token nếu 401)
            let getResult = try await performAuthenticatedFirestoreRequest(
                url: docURL,
                method: "GET",
                body: nil,
                session: &session,
                ownerId: expectedOwnerID,
                config: config
            )
            guard accountManager.currentAccount.id == expectedOwnerID else {
                throw ScrollingoCloudSyncError.accountChangedDuringSync
            }

            let finalPayload: ScrollingoCloudSyncPayload
            if getResult.statusCode == 200,
               let remotePayload = try? Self.decodeFirestoreDocument(data: getResult.data) {
                let merged = Self.mergePayloads(local: localPayload, remote: remotePayload)
                let remoteWasNewer = remotePayload.updatedAt > localPayload.updatedAt
                accountManager.applyRestoredWorkspaceSnapshot(merged.workspace, context: context)
                if remoteWasNewer,
                   !merged.displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                   merged.displayName != profile.displayName {
                    accountManager.updateActiveDisplayName(merged.displayName)
                }
                restoreAvatarIfNeeded(
                    base64: merged.avatarBase64,
                    ownerId: expectedOwnerID,
                    avatarService: avatarService,
                    overwriteExisting: remoteWasNewer
                )
                finalPayload = merged
            } else if getResult.statusCode == 404 {
                if let msg = extractFirestoreErrorMessage(from: getResult.data),
                   msg.lowercased().contains("database (default) does not exist") {
                    throw ScrollingoCloudSyncError.firestoreError("Dịch vụ sao lưu trực tuyến đang được hoàn thiện. Tiến độ của bạn vẫn được lưu an toàn trên iPhone.")
                }
                finalPayload = localPayload
            } else {
                throw ScrollingoCloudSyncError.firestoreError("Không thể kết nối máy chủ sao lưu lúc này. Vui lòng thử lại sau.")
            }

            guard accountManager.currentAccount.id == expectedOwnerID else {
                throw ScrollingoCloudSyncError.accountChangedDuringSync
            }

            // 2. Đẩy bản đã hợp nhất lên máy chủ (tự làm mới token nếu 401)
            let patchBody = try Self.encodeFirestoreDocument(payload: finalPayload)
            let patchResult = try await performAuthenticatedFirestoreRequest(
                url: docURL,
                method: "PATCH",
                body: patchBody,
                session: &session,
                ownerId: expectedOwnerID,
                config: config
            )
            guard (200...299).contains(patchResult.statusCode) else {
                throw ScrollingoCloudSyncError.firestoreError("Không thể kết nối máy chủ sao lưu lúc này. Vui lòng thử lại sau.")
            }
            guard accountManager.currentAccount.id == expectedOwnerID else {
                throw ScrollingoCloudSyncError.accountChangedDuringSync
            }

            let now = Date()
            accountManager.recordLocalWorkspaceMutation(for: expectedOwnerID, at: finalPayload.updatedAt)
            defaults.set(now, forKey: lastSyncPrefix + expectedOwnerID)
            lastSyncedAt = now
            let okMessage = "Đã sao lưu tiến độ học thành công (\(finalPayload.workspace.wordProgress.count) từ đã học)."
            lastStatusMessage = okMessage
            return .success(okMessage)
        } catch {
            lastStatusMessage = error.localizedDescription
            return .failure(error)
        }
    }

    public func exportWorkspaceBackupData(
        context: ModelContext,
        accountManager: AccountSessionManager? = nil,
        avatarService: AvatarStorageService = .shared
    ) throws -> Data {
        let accountManager = accountManager ?? .shared
        let profile = accountManager.currentAccount
        let payload = ScrollingoCloudSyncPayload(
            ownerId: profile.id,
            displayName: profile.displayName,
            updatedAt: Date(),
            workspace: accountManager.buildCurrentWorkspaceSnapshot(context: context),
            avatarBase64: encodeAvatarBase64(ownerId: profile.id, avatarService: avatarService)
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(payload)
    }

    @discardableResult
    public func importWorkspaceBackupData(
        _ data: Data,
        context: ModelContext,
        accountManager: AccountSessionManager? = nil,
        avatarService: AvatarStorageService = .shared
    ) throws -> ScrollingoCloudSyncPayload {
        let accountManager = accountManager ?? .shared
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let remotePayload = try decoder.decode(ScrollingoCloudSyncPayload.self, from: data)
        let profile = accountManager.currentAccount
        let localPayload = ScrollingoCloudSyncPayload(
            ownerId: profile.id,
            displayName: profile.displayName,
            updatedAt: .distantPast,
            workspace: accountManager.buildCurrentWorkspaceSnapshot(context: context)
        )
        let merged = Self.mergePayloads(local: localPayload, remote: remotePayload)
        accountManager.applyRestoredWorkspaceSnapshot(merged.workspace, context: context)
        restoreAvatarIfNeeded(base64: merged.avatarBase64, ownerId: profile.id, avatarService: avatarService)
        return merged
    }

    private func encodeAvatarBase64(ownerId: String, avatarService: AvatarStorageService) -> String? {
        #if canImport(UIKit)
        guard let path = avatarService.avatarPath(for: ownerId),
              let img = avatarService.loadAvatar(named: path, ownerId: ownerId),
              let jpeg = img.jpegData(compressionQuality: 0.75) else {
            return nil
        }
        return jpeg.base64EncodedString()
        #else
        return nil
        #endif
    }

    private func restoreAvatarIfNeeded(
        base64: String?,
        ownerId: String,
        avatarService: AvatarStorageService,
        overwriteExisting: Bool = false
    ) {
        #if canImport(UIKit)
        guard let base64,
              let data = Data(base64Encoded: base64),
              !data.isEmpty,
              (overwriteExisting || avatarService.avatarPath(for: ownerId) == nil),
              let image = UIImage(data: data) else {
            return
        }
        _ = try? avatarService.saveAvatar(image: image, prefix: "cloud", ownerId: ownerId)
        #endif
    }

    public func deleteRemoteAccountAndData(
        ownerId: String,
        session initialSession: ScrollingoFirebaseUserSession,
        runtimeConfig: ScrollingoFirebaseOAuthRuntimeConfig,
        appleRevokeEndpointURL: URL? = nil
    ) async throws {
        var activeSession = initialSession
        guard let docURL = URL(string: "https://firestore.googleapis.com/v1/projects/\(runtimeConfig.projectId)/databases/(default)/documents/scrollingo_users/\(activeSession.uid)"),
              let authDeleteURL = URL(string: "https://identitytoolkit.googleapis.com/v1/accounts:delete?key=\(runtimeConfig.apiKey)") else {
            throw ScrollingoCloudSyncError.invalidEndpoint
        }

        // 1. Xóa tài liệu dữ liệu người dùng trên Firestore (chấp nhận 2xx hoặc 404 đã không còn)
        let deleteDocResult = try await performAuthenticatedFirestoreRequest(
            url: docURL,
            method: "DELETE",
            body: nil,
            session: &activeSession,
            ownerId: ownerId,
            config: runtimeConfig
        )
        guard (200...299).contains(deleteDocResult.statusCode) || deleteDocResult.statusCode == 404 else {
            throw ScrollingoCloudSyncError.firestoreError("Không thể xóa dữ liệu sao lưu trên máy chủ lúc này. Vui lòng thử lại sau.")
        }

        // 2. Xóa tài khoản khỏi Firebase Auth (tự làm mới token nếu hết hạn)
        func sendAuthDeleteRequest(idToken: String) async throws -> (statusCode: Int, data: Data) {
            var request = URLRequest(url: authDeleteURL)
            request.httpMethod = "POST"
            request.timeoutInterval = 15
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(runtimeConfig.bundleId, forHTTPHeaderField: "X-Ios-Bundle-Identifier")
            request.httpBody = try JSONSerialization.data(withJSONObject: ["idToken": idToken])
            let (data, response) = try await networkTransport(request)
            guard let http = response as? HTTPURLResponse else {
                throw ScrollingoCloudSyncError.firestoreError("Phản hồi xóa tài khoản từ máy chủ không hợp lệ.")
            }
            return (http.statusCode, data)
        }

        var authDeleteResult = try await sendAuthDeleteRequest(idToken: activeSession.idToken)
        if !(200...299).contains(authDeleteResult.statusCode),
           let refreshToken = activeSession.refreshToken,
           !refreshToken.isEmpty {
            let errText = (extractFirestoreErrorMessage(from: authDeleteResult.data) ?? "").uppercased()
            if authDeleteResult.statusCode == 401
                || errText.contains("INVALID_ID_TOKEN")
                || errText.contains("TOKEN_EXPIRED") {
                if let refreshed = try? await Self.refreshFirebaseToken(
                    refreshToken: refreshToken,
                    config: runtimeConfig,
                    networkTransport: networkTransport
                ) {
                    activeSession.idToken = refreshed.idToken
                    activeSession.refreshToken = refreshed.refreshToken ?? activeSession.refreshToken
                    saveFirebaseSession(
                        ownerId: ownerId,
                        uid: activeSession.uid,
                        idToken: activeSession.idToken,
                        refreshToken: activeSession.refreshToken
                    )
                    authDeleteResult = try await sendAuthDeleteRequest(idToken: activeSession.idToken)
                }
            }
        }
        guard (200...299).contains(authDeleteResult.statusCode) else {
            let errText = (extractFirestoreErrorMessage(from: authDeleteResult.data) ?? "").uppercased()
            if errText.contains("CREDENTIAL_TOO_OLD_LOGIN_AGAIN") {
                throw ScrollingoCloudSyncError.firestoreError("Phiên đăng nhập đã cũ. Vui lòng đăng nhập lại rồi thực hiện xóa tài khoản để đảm bảo an toàn.")
            }
            throw ScrollingoCloudSyncError.firestoreError("Không thể xóa tài khoản trên máy chủ xác thực lúc này. Vui lòng thử lại.")
        }

        // 3. Thu hồi token Sign in with Apple qua endpoint máy chủ nếu được cấu hình
        if let appleRevokeEndpointURL {
            var revokeReq = URLRequest(url: appleRevokeEndpointURL)
            revokeReq.httpMethod = "POST"
            revokeReq.timeoutInterval = 15
            revokeReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
            revokeReq.setValue("Bearer \(activeSession.idToken)", forHTTPHeaderField: "Authorization")
            revokeReq.httpBody = try JSONSerialization.data(withJSONObject: [
                "ownerId": ownerId,
                "uid": activeSession.uid
            ])
            let (_, revokeResp) = try await networkTransport(revokeReq)
            if let http = revokeResp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw ScrollingoCloudSyncError.firestoreError("Không thể thu hồi phiên Sign in with Apple trên máy chủ.")
            }
        }
    }

    private func performAuthenticatedFirestoreRequest(
        url: URL,
        method: String,
        body: Data?,
        session: inout ScrollingoFirebaseUserSession,
        ownerId: String,
        config: ScrollingoFirebaseOAuthRuntimeConfig
    ) async throws -> (statusCode: Int, data: Data) {
        var result = try await performFirestoreRequest(url: url, method: method, idToken: session.idToken, body: body)
        if result.statusCode == 401,
           let refreshToken = session.refreshToken,
           !refreshToken.isEmpty,
           let refreshed = try? await Self.refreshFirebaseToken(
               refreshToken: refreshToken,
               config: config,
               networkTransport: networkTransport
           ) {
            session.idToken = refreshed.idToken
            session.refreshToken = refreshed.refreshToken ?? session.refreshToken
            saveFirebaseSession(ownerId: ownerId, uid: session.uid, idToken: session.idToken, refreshToken: session.refreshToken)
            result = try await performFirestoreRequest(url: url, method: method, idToken: session.idToken, body: body)
        }
        return result
    }

    private func performFirestoreRequest(
        url: URL,
        method: String,
        idToken: String,
        body: Data?
    ) async throws -> (statusCode: Int, data: Data) {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 18
        request.setValue("Bearer \(idToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = body

        let (data, response) = try await networkTransport(request)
        guard let http = response as? HTTPURLResponse else {
            throw ScrollingoCloudSyncError.firestoreError("Phản hồi từ máy chủ sao lưu không hợp lệ.")
        }
        return (http.statusCode, data)
    }

    private func extractFirestoreErrorMessage(from data: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let errObj = json["error"] as? [String: Any],
              let message = errObj["message"] as? String else {
            return nil
        }
        return message
    }

    private static func refreshFirebaseToken(
        refreshToken: String,
        config: ScrollingoFirebaseOAuthRuntimeConfig,
        networkTransport: NetworkTransport = { try await URLSession.shared.data(for: $0) }
    ) async throws -> (idToken: String, refreshToken: String?) {
        guard let endpoint = URL(string: "https://securetoken.googleapis.com/v1/token?key=\(config.apiKey)") else {
            throw ScrollingoCloudSyncError.invalidEndpoint
        }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue(config.bundleId, forHTTPHeaderField: "X-Ios-Bundle-Identifier")

        let encodedBody = ScrollingoFormURLEncoder.encodeParameters([
            ("grant_type", "refresh_token"),
            ("refresh_token", refreshToken)
        ])
        request.httpBody = encodedBody.data(using: .utf8)

        let (data, response) = try await networkTransport(request)
        guard let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let idToken = json["id_token"] as? String,
              !idToken.isEmpty else {
            throw ScrollingoCloudSyncError.missingFirebaseSession
        }
        return (idToken, json["refresh_token"] as? String)
    }
}
