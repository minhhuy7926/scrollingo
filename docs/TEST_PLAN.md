# MASTER TEST PLAN & VERIFICATION STRATEGY
## VocabShield Quality Assurance & Test Architecture
**Document Version:** 1.0.0  
**Testing Frameworks:** Swift Testing (`import Testing`) & XCTest (`import XCTest`)

---

## 1. Test Philosophy & Rules

1. **Evidence First:** Tests only pass when backed by executed commands, logs, and verifiable assertions.
2. **Swift Testing by Default:** Prefer modern `@Suite`, `@Test`, `#expect`, `#require` for all domain, service, and data layer tests.
3. **Hardware Truth:** Simulator can verify UI layout, navigation, and local notifications; Screen Time monitoring callbacks and live system shields MUST be verified on a physical iPhone.
4. **Mock Isolation:** Use clean dependency injection protocols (`ScreenTimeManaging`, `NotificationScheduling`, `AudioPlaying`) so unit tests never trigger OS-level permission dialogs.

---

## 2. Test Pyramid & Coverage Target

```
          / \
         /   \      Real Device Manual & E2E Tests (Screen Time, Shield, Push)
        / UI  \     UI Tests (XCTest XCUIApplication for Onboarding, Quiz flow)
       /-------\
      / Integr. \   Integration Tests (SwiftData in-memory, App Group UserDefaults)
     /-----------\
    /  Unit Tests \ Swift Testing Suites (QuizEngine, SRS, NotificationScheduler)
   +---------------+
```

---

## 3. Test Suites Inventory

### TS-1: Spaced Repetition Engine (`SRSEngineTests`)
- `test_newWord_initialReviewDueImmediately()`: New word starts at level 0, due date <= now.
- `test_correctAnswer_incrementsLevelAndExtendsInterval()`: Correct answer escalates level (0 -> 1 -> 2...) with increasing days.
- `test_incorrectAnswer_resetsLevelToOne()`: Incorrect answer resets interval to 1 day.
- `test_hintUsed_preventsMasteryEscalation()`: Answer with hint counts as correct but delays level advancement.
- `test_masteredWord_requiresConsecutiveCorrectReviews()`: Single correct answer cannot mark a word as Mastered.

### TS-2: Quiz & Progressive Hints (`QuizEngineTests`)
- `test_evaluateAnswer_exactMatch_returnsCorrectFirstTry()`
- `test_evaluateAnswer_caseInsensitiveAndTrimmed_returnsCorrectFirstTry()`
- `test_evaluateAnswer_diacriticTolerance_matchesNormalized()`
- `test_progressiveHint_levelOne_providesMaskedString()`
- `test_progressiveHint_levelFour_revealsAnswer_requiresRetype()`

### TS-3: Passive Notification Scheduler (`NotificationSchedulerTests`)
- `test_formatPayload_matchesWordIPAMeaningFormat()`: e.g. "Car /kɑːr/ — Xe ô tô".
- `test_generateSchedule_createsMorningMiddayNightTriggers()`
- `test_updateSettings_cancelsOldAndRegistersNewRequests()`
- `test_viewingNotification_doesNotModifySRSInterval()`

### TS-4: Custom App Limits & Reconciliation (`AppLimitManagerTests`)
- `test_validateLimit_rejectsUnder5OrOver180Minutes()`
- `test_stateReconciliation_desiredVsApplied()`
- `test_emergencyExit_clearsAllActiveShields()`
- `test_snooze_decrementsDailyAllowance_capsAtTwo()`

### TS-5: SwiftData Persistence & Model Integrity (`PersistenceTests`)
- `test_uniqueConstraint_preventsDuplicateWord()`
- `test_cascadeDelete_removesReviewRecordsWithWord()`
- `test_seedDefaultTopics_populatesTenRequiredTopics()`

---

## 4. Test Execution & Evidence Logging

All automated test runs will be executed via `xcodebuild test` or Swift package CLI, outputting results to external DerivedData and `.xcresult` bundles outside the repository, with status logged in accordance with `/duan` v2.8 evidence standards.
