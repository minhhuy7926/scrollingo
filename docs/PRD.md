# PRODUCT REQUIREMENTS DOCUMENT (PRD)
## VocabShield — Turn Screen Time into Learning Time
**Document Version:** 1.1.0 (Luxury Theme Update)  
**Status:** Approved  
**Platform:** iOS 17.0+ (SwiftUI, SwiftData, Screen Time API)

---

## 1. Executive Summary & Vision

### 1.1 Product Vision
**VocabShield** bridges the gap between passive habit distraction and active vocabulary acquisition. Instead of completely blocking an iPhone or abruptly cutting off entertainment without purpose, VocabShield enforces user-defined app limits (TikTok, Instagram, YouTube, etc.) using Apple's official Screen Time API (`FamilyControls`, `DeviceActivity`, `ManagedSettings`). When an entertainment quota is reached, a system shield halts access. The user opens VocabShield, completes a quick vocabulary challenge, and earns an unlocked session or enters a safe emergency exit.

In parallel, VocabShield reinforces retention via **Passive Learning Notifications** at fixed daily checkpoints (07:30 Morning, 12:15 Midday, 22:30 Night), presenting concise word flash-cards directly on the lock screen without requiring app interaction.

### 1.2 Target Persona
- **English Learners & Test Takers:** Preparing for IELTS, TOEIC, TOEFL, GRE, or university exams.
- **Digital Wellbeing Seekers:** Users experiencing compulsive social media usage who want friction-based learning habit loops.
- **Working Professionals & Youth:** Busy individuals wanting a minimalist, high-end, luxury aesthetic app experience.

---

## 2. Core Functional Requirements

### FR-1: Vocabulary Management
- **FR-1.1:** Add, edit, archive, and delete words.
- **FR-1.2:** Word attributes: `word`, `partOfSpeech`, `ipa`, `vietnameseMeaning`, `englishDefinition` (optional), `exampleSentence`, `exampleTranslation`, `audioPronunciation` (system TTS via AVFoundation AVSpeechSynthesizer), `topics`, `tags`, `learningStatus`.
- **FR-1.3:** Built-in default topics: Daily Life, Work, Technology, Education, Health, Travel, Communication, Business, Architecture, IELTS/TOEIC.
- **FR-1.4:** Support custom topics created by users.
- **FR-1.5:** Multi-topic association without duplicating word records.
- **FR-1.6:** Search by keyword (English word, Vietnamese meaning, topic, tag).

### FR-2: Custom App Limits & Screen Time
- **FR-2.1:** Authorization via `AuthorizationCenter.shared.requestAuthorization(for: .individual)`.
- **FR-2.2:** App selection via SwiftUI `FamilyActivityPicker` (storing opaque `ApplicationToken` instances).
- **FR-2.3:** Individual daily limits per application ranging from 5 to 180 minutes per day.
- **FR-2.4:** State reconciliation: Desired State vs. Applied State, tracked via stable Rule IDs.
- **FR-2.5:** Active monitoring schedule: 00:00 to 23:59 daily repeat using `DeviceActivityCenter`.
- **FR-2.6:** Shield enforcement via `ManagedSettingsStore` applying `shield.applications`.

### FR-3: Vocabulary Shield & Unlock
- **FR-3.1:** Shield display via `ShieldConfigurationDataSource` showing friendly, motivating copy ("Time for a vocabulary break! Open VocabShield to review your words.").
- **FR-3.2:** Quiz Unlock flow: User opens VocabShield, receives a challenge (Vietnamese Meaning → Type English Word).
- **FR-3.3:** Accurate evaluation with whitespace trimming, case-insensitivity, and diacritic handling.
- **FR-3.4:** Unlock Session tracking: `ruleId`, `unlockStart`, `unlockEnd`, `grantedDuration`, `sessionStatus`.
- **FR-3.5:** Removal of shield during granted session and re-enforcement when session expires or schedule triggers.

### FR-4: Progressive Hints
- **FR-4.1:** Hint Level 1: No hints.
- **FR-4.2:** Hint Level 2: First letter or masked string (e.g. `c _ _`).
- **FR-4.3:** Hint Level 3: Audio pronunciation (AVSpeechSynthesizer).
- **FR-4.4:** Hint Level 4: Reveal answer with mandatory re-typing required to proceed (does NOT award full SRS mastery).

### FR-5: Emergency Exit & Snooze
- **FR-5.1:** Emergency Exit: Unconditional, immediate unshielding without quiz requirement.
- **FR-5.2:** Safety: Never block emergency services, Phone, Messages, or vital apps.
- **FR-5.3:** Auditable log: Record timestamp and reason for emergency exit.
- **FR-5.4:** Snooze: 5-minute temporary grace period, capped at maximum 2 times per day.

### FR-6: Passive Learning Notifications
- **FR-6.1:** 3 fixed default notification milestones:
  - 07:30 Morning Vocabulary (1–2 priority words due for review or newly added).
  - 12:15 Midday Reminder (reinforces morning words).
  - 22:30 Night Reminder (evening consolidation of daily words).
- **FR-6.2:** Notification payload format: `[Word] /IPA/ — [Vietnamese Meaning]`.
- **FR-6.3:** Customization: Toggle milestone, alter trigger time, choose word count (1–3), filter topics, toggle audio/meaning.
- **FR-6.4:** Notification interaction: Tapping notification deep-links to Word Detail or Quick Review.
- **FR-6.5:** Strictly Passive: Receiving or viewing a notification NEVER marks a word as mastered in SRS.

### FR-7: Spaced Repetition System (SRS)
- **FR-7.1:** Algorithmic calculation based on modified SuperMemo-2 / Leitner intervals:
  - Level 0 (New): Interval 0 days (immediate/same-day).
  - Level 1: Interval 1 day.
  - Level 2: Interval 3 days.
  - Level 3: Interval 7 days.
  - Level 4: Interval 14 days.
  - Level 5 (Mastered): Interval 30 days.
- **FR-7.2:** Penalty: Incorrect answer resets interval to Level 1.
- **FR-7.3:** Hint Penalty: Answer with hint increases review count but delays mastery escalation.

### FR-8: Learning Dashboard & Analytics
- **FR-8.1:** Metrics: Total Words, New, Learning, Due Today, Mastered, Today's Quiz Count, Accuracy Rate, Current Streak.
- **FR-8.2:** Swift Charts: Daily words reviewed (7-day bar chart), Mastery progression (area/line chart).
- **FR-8.3:** Strict privacy boundary: Screen Time metrics remain isolated in Screen Time extensions; learning data is stored locally in SwiftData.

---

## 3. Non-Functional Requirements

### 3.1 Security & Privacy
- **Local-first:** No mandatory login, no tracking SDKs, all vocabulary and review history stored on-device in SwiftData.
- **Token Privacy:** `ApplicationToken` is opaque and stored only in App Group `UserDefaults` for extension sharing. Never exported off-device.
- **No Private APIs:** 100% compliant with App Store Guidelines Section 2.5.1 and Section 5.1.

### 3.2 Reliability & Fault Tolerance
- **Time Zone Transitions:** Monitoring schedule and notifications listen to `NSSystemTimeZoneDidChange` and reschedule.
- **Extension Isolation:** Extensions communicate via App Groups (`group.com.vocabshield.app`) using thread-safe defaults and file coordinators.
- **Clean Fallback:** If Screen Time permissions are revoked, app gracefully shifts to standalone Vocabulary Learning mode with explicit UI guidance.

### 3.3 Accessibility & HIG Compliance
- **Dynamic Type:** All labels scale automatically with system text size preferences.
- **VoiceOver:** Full accessibility labels, hints, and traits on buttons and flashcards.
- **Color Contrast:** WCAG AA compliance in both Light and Dark mode using modern minimal luxury tokens: Obsidian Black (`#121214`), Champagne Gold (`#D4AF37`), Alabaster (`#F8F9FA`).

---

## 4. Acceptance Criteria & Out of Scope

### Out of Scope for MVP:
- CloudKit multi-device sync (deferred to Sprint 8+).
- Remote AI backend proxy (deferred to post-MVP).
- Full device lockdown / parental remote control (VocabShield is self-control only).
