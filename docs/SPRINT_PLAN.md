# VOCABSHIELD — SPRINT ROADMAP & MASTER PLAN
## 10-Sprint Product Execution Plan (Sprint 0 through Sprint 9)
**Document Version:** 1.0.0  
**Methodology:** /duan v2.8 Orchestration with Controlled Gates

---

## Sprint Summary Roadmap

```
+-------------------------------------------------------------------------------------------------+
| Sprint 0: Environment, Skill Audit & Screen Time Feasibility                                   |
| -> Compiler verification, Screen Time PoC, Master Architecture & Docs                          |
+-------------------------------------------------------------------------------------------------+
                                                |
+-------------------------------------------------------------------------------------------------+
| Sprint 1: App Foundation & Design System                                                        |
| -> 5-Tab Navigation, Pink Theme tokens, SwiftData model container initialization                |
+-------------------------------------------------------------------------------------------------+
                                                |
+-------------------------------------------------------------------------------------------------+
| Sprint 2: Vocabulary Management                                                                 |
| -> Full CRUD, Topic filtering, Search, Word Details, Audio pronunciation via AVFoundation      |
+-------------------------------------------------------------------------------------------------+
                                                |
+-------------------------------------------------------------------------------------------------+
| Sprint 3: Quiz Engine & Spaced Repetition (SRS)                                                 |
| -> Meaning -> Type Word, Progressive Hints (4 levels), Leitner/SM-2 SRS algorithm               |
+-------------------------------------------------------------------------------------------------+
                                                |
+-------------------------------------------------------------------------------------------------+
| Sprint 4: Passive Learning Notifications                                                        |
| -> Fixed 07:30, 12:15, 22:30 schedules, Word/IPA/Meaning payload, Notification settings        |
+-------------------------------------------------------------------------------------------------+
                                                |
+-------------------------------------------------------------------------------------------------+
| Sprint 5: Custom App Limits & Screen Time Engine                                                |
| -> FamilyControls authorization, FamilyActivityPicker, DeviceActivityCenter schedules          |
+-------------------------------------------------------------------------------------------------+
                                                |
+-------------------------------------------------------------------------------------------------+
| Sprint 6: Shield, Vocabulary Unlock & Emergency Exit                                            |
| -> DeviceActivityMonitorExtension, ShieldConfigurationExtension, Unlock Session, Emergency Exit|
+-------------------------------------------------------------------------------------------------+
                                                |
+-------------------------------------------------------------------------------------------------+
| Sprint 7: Learning Dashboard & UI Polish                                                        |
| -> Swift Charts, streaks, dark mode polish, VoiceOver & accessibility verification              |
+-------------------------------------------------------------------------------------------------+
                                                |
+-------------------------------------------------------------------------------------------------+
| Sprint 8: Advanced Features & Widget Extension                                                  |
| -> Home Screen Widget (Word of the Day), Live Activities, Optional AI Vocabulary Assistant      |
+-------------------------------------------------------------------------------------------------+
                                                |
+-------------------------------------------------------------------------------------------------+
| Sprint 9: App Store & Release Readiness                                                         |
| -> App Store review audit, Privacy Manifest, regression test suite, TestFlight checklist       |
+-------------------------------------------------------------------------------------------------+
```

---

## Detailed Sprint Breakdown

### Sprint 0 — Environment, Skill Audit & Screen Time Feasibility (Current)
- **Skills:** `duan`, `swift-architecture`, `swiftui-pro`, `swift-concurrency`, `swift-testing-expert`.
- **Deliverables:**
  - Environment Audit (Xcode 26.3, Swift 6.2.4, Signing Identities, Connected iPhone 15 Pro Max).
  - Skill Audit (Available vs Missing matrix).
  - Screen Time Feasibility Report & SDK verification tests.
  - Complete Documentation Suite (`docs/` + `SPEC.md`, `PLAN.md`, `PROGRESS.md`).
- **Exit Gate:** User reviews and approves Sprint 0 baseline before Sprint 1 scaffolding begins.

### Sprint 1 — App Foundation & Design System
- **Skills:** `duan`, `swift-architecture`, `swiftui-pro`, `swiftdata`.
- **Deliverables:**
  - Xcode App Project setup with modern Swift 6 settings.
  - Pink Design Tokens (`Theme.swift`, `Colors.swift`).
  - Five-Tab App Shell (`HomeView`, `VocabularyView`, `PracticeView`, `LimitsView`, `SettingsView`).
  - SwiftData schema initialization with seed topics.

### Sprint 2 — Vocabulary Management
- **Skills:** `swiftui-pro`, `swiftdata`, `swift-testing-expert`.
- **Deliverables:**
  - Vocabulary CRUD views (`AddWordSheet`, `WordDetailView`, `EditWordSheet`).
  - Topic carousel and topic management.
  - Live search and filter by part of speech / learning status.
  - Pronunciation playback using `AVSpeechSynthesizer`.

### Sprint 3 — Quiz & Spaced Repetition (SRS)
- **Skills:** `swift-architecture`, `swiftdata`, `swift-testing-expert`.
- **Deliverables:**
  - `QuizEngine` (Meaning → Type English Word) with case/diacritic normalization.
  - 4-Tier Progressive Hint System (Masked text, Audio, Answer Reveal).
  - `SRSEngine` interval calculation (Leitner 5-box system).
  - Comprehensive Swift Testing unit test suite.

### Sprint 4 — Passive Learning Notifications
- **Skills:** `swiftui-pro`, `swift-concurrency`, `swift-testing-expert`, `ios-accessibility`.
- **Deliverables:**
  - `NotificationScheduler` with `UserNotifications` framework.
  - Scheduling 07:30, 12:15, and 22:30 recurring notifications.
  - Notification payload formatter: `Word /IPA/ — Meaning`.
  - Settings UI for custom times and topic filters.
  - Deep linking from notification tap to Word Detail.

### Sprint 5 — Custom App Limits
- **Skills:** `swift-architecture`, `swiftui-pro`, `swift-concurrency`, `swift-testing-expert`.
- **Deliverables:**
  - `ScreenTimeManager` wrapper around `AuthorizationCenter`.
  - `FamilyActivityPicker` integration for user app selection.
  - Custom daily limit slider (5 to 180 minutes).
  - Desired vs Applied State reconciliation engine.

### Sprint 6 — Unlock & Emergency Exit
- **Skills:** `swift-architecture`, `swift-concurrency`, `swift-testing-expert`, `ios-accessibility`.
- **Deliverables:**
  - `DeviceActivityMonitorExtension` implementation.
  - `ShieldConfigurationExtension` pink-themed shield styling.
  - Vocabulary Challenge Unlock flow.
  - `UnlockSession` manager.
  - Unconditional Emergency Exit and Snooze (5 min, max 2/day).

### Sprint 7 — Dashboard & UI Polish
- **Skills:** `ui-ux-pro-max`, `swiftui-pro`, `impeccable`, `ios-accessibility`.
- **Deliverables:**
  - Swift Charts for daily retention and weekly progress.
  - Streak tracking logic.
  - Accessibility audit (VoiceOver traits, Dynamic Type sizes).
  - Light & Dark mode visual polish.

### Sprint 8 — Advanced Features
- **Skills:** `ios-networking`, `swift-concurrency`, `swift-architecture`, `swiftui-pro`.
- **Deliverables:**
  - Home & Lock Screen WidgetKit extension (Word of the Day).
  - Live Activity for active study sessions.
  - Optional AI Vocabulary Assistant service (isolated with no hard-coded secrets).

### Sprint 9 — Release Readiness
- **Skills:** `app-store-review`, `swift-testing-expert`, `ios-accessibility`, `duan`.
- **Deliverables:**
  - Privacy Manifest (`PrivacyInfo.xcprivacy`).
  - Entitlements verification for App Store submission.
  - Full regression test run.
  - Release readiness checklist.
