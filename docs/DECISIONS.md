# ARCHITECTURAL & TECHNICAL DECISION LOG (ADR)
## VocabShield Project
**Document Version:** 1.0.0

---

## ADR-001: Selection of Primary Architecture
- **Date:** 2026-11-15 (Sprint 0)
- **Status:** Accepted
- **Context:** VocabShield needs maintainable, testable separation of UI, business rules, and system framework interactions across extensions.
- **Decision:** Feature-First + MVVM with `@Observable` (iOS 17 Observation Framework) + Dependency Injection + Service Layer.
- **Consequences:** Avoids heavy third-party dependencies (no external TCA or RxSwift). Allows each feature to be developed, previewed, and tested in isolation.

---

## ADR-002: Screen Time Architecture & Shield UX Flow
- **Date:** 2026-11-15 (Sprint 0)
- **Status:** Accepted
- **Context:** User requested that when TikTok reaches 15 minutes, a shield appears and the user reviews vocabulary to unlock. Can the quiz be taken directly inside the Shield view?
- **Decision:** The system Shield UI (`ShieldConfigurationDataSource`) is hosted out-of-process and only displays static text, colors, and system buttons. It cannot render a SwiftUI `TextField` for typing answers. The primary button on the shield ("Review Words to Unlock") dismisses the blocked app and deep-links directly into `VocabShield://unlock?ruleId=...` where the interactive quiz is immediately presented.
- **Consequences:** Fully adheres to official Apple API boundaries while delivering a frictionless unlock experience.

---

## ADR-003: Persistence Strategy — SwiftData & App Groups
- **Date:** 2026-11-15 (Sprint 0)
- **Status:** Accepted
- **Context:** SwiftData cannot safely share a live database connection between the main app and `DeviceActivityMonitorExtension` without complex multi-process coordination.
- **Decision:** Use SwiftData for all rich application models in the main app container. Use App Group `UserDefaults` (`group.com.vocabshield.app`) for lightweight shared state (monitored tokens, active unlock expiration timestamps, emergency flags).
- **Consequences:** Eliminates database lock contentions and extension crashes while ensuring instant threshold reaction times.

---

## ADR-004: Passive Learning Notification Architecture
- **Date:** 2026-11-15 (Sprint 0)
- **Status:** Accepted
- **Context:** The requirement mandates 3 daily notifications (07:30, 12:15, 22:30) with format `Word /IPA/ — Meaning`, without counting passive views as mastered words.
- **Decision:** Use `UserNotifications` with pre-scheduled calendar triggers refreshed whenever the app opens or vocabulary changes. Tapping a notification opens the word detail. Passive notifications do not alter SRS intervals.
- **Consequences:** Reliable delivery without depending on unreliable background app refresh tasks.

---

## ADR-005: Audio Pronunciation via AVFoundation
- **Date:** 2026-11-15 (Sprint 0)
- **Status:** Accepted
- **Context:** Vocabulary requires pronunciation audio without requiring external network downloads or large MP3 bundles.
- **Decision:** Use `AVSpeechSynthesizer` with the system English voice (`en-US` / `en-GB`).
- **Consequences:** Zero bundle size overhead, instantaneous local playback, 100% offline capability.
