# DATABASE & PERSISTENCE SCHEMA
## VocabShield Data Models (SwiftData & App Groups)
**Document Version:** 1.0.0  
**Storage Engines:** SwiftData (Private container) & App Group UserDefaults / JSON Storage

---

## 1. SwiftData Entity Definitions

### 1.1 `VocabularyWord`
Represents an individual vocabulary entry with lexical metadata, learning metrics, and timestamps.

```swift
@Model
final class VocabularyWord {
    #Unique<[VocabularyWord]>([\.id])
    #Index<[VocabularyWord]>([\.word], [\.nextReviewAt], [\.learningStatusRaw])

    var id: UUID
    var word: String
    var partOfSpeech: String // noun, verb, adjective, adverb, idiom, phrase
    var ipa: String
    var vietnameseMeaning: String
    var englishDefinition: String?
    var exampleSentence: String
    var exampleTranslation: String
    var isFavorite: Bool
    
    // Spaced Repetition Metrics
    var learningStatusRaw: String // "new", "learning", "reviewing", "mastered"
    var repetitionLevel: Int // 0 to 5
    var intervalDays: Int // Days until next review
    var correctCount: Int
    var incorrectCount: Int
    var hintUsageCount: Int
    
    // Timestamps
    var createdAt: Date
    var lastReviewedAt: Date?
    var nextReviewAt: Date
    
    // Relationships
    @Relationship(inverse: \VocabularyTopic.words)
    var topics: [VocabularyTopic]
    
    @Relationship(deleteRule: .cascade)
    var reviewRecords: [ReviewRecord]
}
```

### 1.2 `VocabularyTopic`
Groups words by theme or domain.

```swift
@Model
final class VocabularyTopic {
    #Unique<[VocabularyTopic]>([\.id], [\.name])
    
    var id: UUID
    var name: String
    var iconName: String
    var colorHex: String
    var isDefault: Bool
    var createdAt: Date
    
    var words: [VocabularyWord]
}
```

### 1.3 `ReviewRecord`
Audit trail of every quiz attempt for SRS calculation and dashboard analytics.

```swift
@Model
final class ReviewRecord {
    #Unique<[ReviewRecord]>([\.id])
    #Index<[ReviewRecord]>([\.reviewedAt])
    
    var id: UUID
    var wordId: UUID
    var reviewedAt: Date
    var resultTypeRaw: String // "correctFirstTry", "correctWithHint", "incorrect", "revealed"
    var hintLevelUsed: Int // 0 to 4
    var timeTakenSeconds: Double
    var userResponse: String
    var word: VocabularyWord?
}
```

### 1.4 `LearningSession`
Aggregates a batch quiz session (e.g. unlock challenge or regular practice).

```swift
@Model
final class LearningSession {
    #Unique<[LearningSession]>([\.id])
    
    var id: UUID
    var startedAt: Date
    var completedAt: Date
    var totalQuestions: Int
    var correctAnswers: Int
    var sessionTypeRaw: String // "practice", "unlockChallenge", "quickReview"
    var earnedUnlockMinutes: Int
}
```

### 1.5 `AppLimitRule`
Local configuration record of monitored applications.

```swift
@Model
final class AppLimitRule {
    #Unique<[AppLimitRule]>([\.id])
    
    var id: UUID
    var appDisplayName: String
    var applicationTokenData: Data // Encoded ApplicationToken
    var dailyLimitMinutes: Int // 5 to 180
    var isEnabled: Bool
    var createdAt: Date
    var lastModifiedAt: Date
    var desiredStateRaw: String // "monitoring", "paused", "disabled"
    var appliedStateRaw: String // "active", "pending", "failed"
}
```

### 1.6 `UnlockSession`
Maintains granted unlock periods to prevent premature re-shielding.

```swift
@Model
final class UnlockSession {
    #Unique<[UnlockSession]>([\.id])
    
    var id: UUID
    var ruleId: UUID
    var unlockStart: Date
    var unlockEnd: Date
    var grantedMinutes: Int
    var sessionStatusRaw: String // "active", "expired", "revoked"
    var quizResultId: UUID?
}
```

### 1.7 `NotificationPreference`
User configurations for Passive Learning notifications.

```swift
@Model
final class NotificationPreference {
    #Unique<[NotificationPreference]>([\.id])
    
    var id: UUID
    var isEnabled: Bool
    var morningEnabled: Bool
    var morningTimeHour: Int // Default 7
    var morningTimeMinute: Int // Default 30
    var middayEnabled: Bool
    var middayTimeHour: Int // Default 12
    var middayTimeMinute: Int // Default 15
    var nightEnabled: Bool
    var nightTimeHour: Int // Default 22
    var nightTimeMinute: Int // Default 30
    var wordsPerNotification: Int // 1 to 3
    var prioritizeDueWords: Bool
    var soundEnabled: Bool
}
```

---

## 2. App Group Shared Store (Extensions)

Because `DeviceActivityMonitorExtension` and `ShieldConfigurationExtension` execute in separated processes that cannot open the main app's SwiftData database concurrently, light synchronization data is stored in the shared container (`group.com.vocabshield.app`):

### Keys in Shared `UserDefaults`:
1. `kMonitoredAppTokens`: `[Data]` — Array of encoded `ApplicationToken` representations.
2. `kActiveShieldRules`: `[String: Int]` — Mapping of rule ID to limit minutes.
3. `kActiveUnlockSessions`: `[String: Double]` — Mapping of rule ID to unlock expiration epoch timestamp.
4. `kEmergencyExitActive`: `Bool` — Flag indicating user engaged emergency override.
5. `kLastShieldEventTimestamp`: `Double` — Epoch timestamp of last threshold event.

---

## 3. V53.0 Lightweight Migration Extensions (Learning Engine V2 — Phase 1)

All schema additions in V53.0 are **optional / nullable** so existing user SwiftData stores upgrade via automatic lightweight migration without data loss:

### 3.1 `VocabularyWord` Additions
- `distinctRecallContextHashesRaw: String?` — Pipe-delimited FNV-1a context fingerprints on which the word was independently recalled during initial learning or scheduled review (requires `>= 2` for `Mastered`).
- `lastDemotedSessionID: String?` — Guards against multiple memory-level demotions within the same session.
- `recentExampleHistoryRaw: String?` — Timestamped recent `exampleID` history used by `ContextSelector` to avoid repeating sentences across sessions and Screen Time Quizzes.
- `skillProfileJSON: String?` — Active V54.0 Phase 2 JSON payload encoding `WordSkillProfile` (`recognition`, `activeRecall`, `listening`, `contextUsage`, `pronunciation`). Each skill stores `SkillEvidenceRecord` (`score: Int?`, `attempts`, `correctCount`, `lastPracticedAt`), leaving unpracticed skills at `score == nil` (`"Chưa đánh giá"`). Derived read-only from legacy per-word mastery flags only when JSON is absent.

### 3.2 `ReviewRecord` Additions
- `eventKey: String?` — Unique `<sessionID>:<itemID>:<attemptNumber>` idempotency key preventing duplicate SRS updates on retry, session restore, or Firebase sync.
- `sessionID: UUID?`, `senseID: String?`, `exampleID: String?`, `exerciseTypeRaw: String?`, `errorTypeRaw: String?`
- `previousMemoryLevelRaw: String?`, `newMemoryLevelRaw: String?`, `previousIntervalDays: Int?`, `newIntervalDays: Int?`, `isScheduledReview: Bool?`

### 3.3 Cloud Sync Merge Rules (`ScrollingoCloudSyncService.mergePayloads`)
- Merges `WordProgressRecordSnapshot` by latest `lastReviewedAt`, taking the union of `distinctRecallContextHashesRaw` and `recentExampleHistoryRaw`, and merging `skillProfileJSON` per skill via `SkillTracker.mergeProfilesJSON` (retaining assessed scores over unassessed `nil` and merging `attempts` / `correctCount` / `lastPracticedAt`).
- Deduplicates `ReviewRecordSnapshot` across both `id` and non-empty `eventKey`.

### 3.4 V55.0 Phase 3 Additions (Zero Schema Migration Risk)
- **ForumFlash `collocationsRaw` enrichment (`ForumFlashImporter.executeImport`):** Automatically extracts up to 3 clean ASCII collocations from `row.pattern` into existing optional column `collocationsRaw` when missing (never mutating `isUserCustomized == true` words, keeping `cefrLevel == nil` and `insertedWordsCount == 5_000`).
- **Stateless `FSRSMemoryState` Reconstruction:** `FSRSScheduler.reconstructState(for:asOf:)` computes `stability`, `difficulty`, and `retrievability` deterministically from existing `ReviewRecord` history without adding stored SwiftData columns or risking migration errors.
- **Targeted Multi-Sense Sync (`MultiSenseCoordinator`):** Uses a spelling-indexed `#Predicate` lookup to keep identical senses synchronized across multiple Collections while preserving separate `VocabularyWord` rows per distinct sense.
