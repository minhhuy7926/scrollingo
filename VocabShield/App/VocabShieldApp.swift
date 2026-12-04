import SwiftUI
import SwiftData
import UserNotifications
#if canImport(UIKit)
import UIKit
#endif

@main
struct ScrollingoApp: App {
    private let databaseService = DatabaseService.shared
    @AppStorage("appAppearance") private var appAppearance: String = "system"

    init() {
        _ = AppTypography.registerBundledFontsIfNeeded()
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
        NotificationScheduler.shared.registerNotificationCategories()
        let autoSpeakMigratedKey = "scrollingo_v41_autospeak_default_migrated"
        if !UserDefaults.standard.bool(forKey: autoSpeakMigratedKey) {
            UserDefaults.standard.set(true, forKey: AudioService.autoSpeakNewWordStorageKey)
            UserDefaults.standard.set(true, forKey: autoSpeakMigratedKey)
        }
        // Ensure the 20 mandatory sample words are seeded on initial launch (sạch 0 từ đã học cho người dùng thực tế)
        let keepSampleProgress = CommandLine.arguments.contains("-seed_sample_progress")
            || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        SampleVocabularySeeder.seedDefaultWordsIfNeeded(
            context: DatabaseService.shared.mainContext,
            preserveSampleProgress: keepSampleProgress
        )
    }

    private var preferredColorScheme: ColorScheme? {
        switch appAppearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .preferredColorScheme(preferredColorScheme)
                .onOpenURL { url in
                    _ = ScrollingoGoogleOAuthService.shared.handleOpenURL(url)
                }
                .task {
                    performInitialMonitoringCheck()
                }
        }
        .modelContainer(databaseService.modelContainer)
    }

    @MainActor
    private func performInitialMonitoringCheck() {
        let context = databaseService.mainContext
        NotificationScheduler.shared.cleanupLegacyStudyReminders()
        #if DEBUG
        if CommandLine.arguments.contains("-verify_device_mic_pipeline") {
            Task { @MainActor in
                let report = await AudioService.shared.runDeviceMicPipelineDiagnostic()
                if let data = try? JSONEncoder().encode(report),
                   let json = String(data: data, encoding: .utf8) {
                    print("MIC_DIAG_JSON=\(json)")
                    if let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                        try? data.write(to: docs.appendingPathComponent("mic_pipeline_diagnostic.json"))
                    }
                }
            }
        }
        #endif
        let studyReminderMigrationKey = "scrollingo_v61_actions_and_notifications_refreshed"
        let isRunningXCTest = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        if !isRunningXCTest, !UserDefaults.standard.bool(forKey: studyReminderMigrationKey) {
            #if canImport(UIKit)
            if UIApplication.shared.alternateIconName != nil {
                UIApplication.shared.setAlternateIconName(nil) { _ in }
            }
            #endif
            NotificationScheduler.shared.registerNotificationCategories()
            NotificationScheduler.shared.purgeStaleDeliveredNotifications()
            NotificationScheduler.shared.cancelStudyReminderNotifications()
            let pref = (try? context.fetch(FetchDescriptor<NotificationPreference>()))?.first
            if let pref, pref.isEnabled {
                var descriptor = FetchDescriptor<VocabularyWord>(
                    sortBy: [SortDescriptor(\.nextReviewAt, order: .forward)]
                )
                descriptor.fetchLimit = 60
                let fetched = ((try? context.fetch(descriptor)) ?? []).filter { $0.isEligibleForActiveStudy }
                let nonConnectors = fetched.filter { !QuizEngine.isConnectorOrDiscourseWord($0) }
                let words = nonConnectors.isEmpty ? fetched : nonConnectors
                let prefSnapshot = NotificationPreferenceSnapshot(from: pref)
                let wordSnapshots = words.map(NotificationWordSnapshot.init(from:))
                Task {
                    _ = await NotificationScheduler.shared.scheduleDailyNotifications(
                        preferenceSnapshot: prefSnapshot,
                        wordSnapshots: wordSnapshots
                    )
                    UserDefaults.standard.set(true, forKey: studyReminderMigrationKey)
                }
            } else {
                UserDefaults.standard.set(true, forKey: studyReminderMigrationKey)
            }
        }
        let ownerId = AccountSessionManager.shared.currentAccount.id
        let hasRealActivity = ScrollingoOnboardingStore.hasRealUserLearningActivity(in: context)
        if !ScrollingoOnboardingStore.shared.shouldExpectFirstTimeOnboarding(
            for: ownerId,
            hasExistingAccountData: hasRealActivity
        ) {
            Task {
                _ = await NotificationScheduler.shared.requestAuthorization()
            }
        }
        let rules = (try? context.fetch(FetchDescriptor<AppLimitRule>())) ?? []
        var mutated = false
        for rule in rules where rule.applicationToken == nil && rule.isEnabled {
            rule.isEnabled = false
            rule.appliedStateRaw = "pending"
            mutated = true
        }
        if mutated {
            try? context.save()
            SharedScreenTimeStore.shared.clearAllRuleUnlockWindows()
            UnlockSessionManager.shared.stopUnlockSession()
            SharedScreenTimeStore.shared.markStopped()
        }
        _ = ScreenTimeManager.shared.reconcile(rules: rules)
        _ = ScreenTimeMonitoringCoordinator.shared.sync(
            inputs: rules.map(\.monitoringInput),
            reason: .appLaunch
        )
    }
}
