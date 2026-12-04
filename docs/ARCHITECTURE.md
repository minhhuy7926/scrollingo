# SYSTEM ARCHITECTURE SPECIFICATION
## VocabShield iOS Application
**Document Version:** 1.0.0  
**Architectural Pattern:** Feature-First + MVVM + Service/Repository + Dependency Injection

---

## 1. High-Level System Architecture

VocabShield consists of the **Main iOS Application** and two official Apple Screen Time Extension Targets:

```
+-----------------------------------------------------------------------------------+
|                                  iOS Device                                       |
|                                                                                   |
|  +-----------------------------------------------------------------------------+  |
|  |                            VocabShield Main App                             |  |
|  |  +-----------------------------------------------------------------------+  |  |
|  |  | Presentation (SwiftUI Views, @Observable ViewModels, Navigation)       |  |  |
|  |  +-----------------------------------+-----------------------------------+  |  |
|  |                                      |                                         |
|  |  +-----------------------------------+-----------------------------------+  |  |
|  |  | Domain Services (QuizEngine, SRSEngine, NotificationScheduler)        |  |  |
|  |  +-----------------------------------+-----------------------------------+  |  |
|  |                                      |                                         |
|  |  +-----------------------------------+-----------------------------------+  |  |
|  |  | Infrastructure (SwiftData Context, ScreenTimeManager, AudioService)   |  |  |
|  |  +-----------------------------------------------------------------------+  |  |
|  +---------------------------+---------------------------------+---------------+  |
|                              |                                 |                  |
|                              v                                 v                  |
|              +-------------------------------+  +-------------------------------+ |
|              |    SwiftData Local Store      |  | App Group Shared Suite        | |
|              |    (Private App Container)    |  | ("group.com.vocabshield.app") | |
|              +-------------------------------+  +---------------+---------------+ |
|                                                                 |                 |
|                                                +----------------+----------------+ |
|                                                |                                 | |
|                                                v                                 v |
|              +-----------------------------------+   +---------------------------+ |
|              | DeviceActivityMonitor Extension   |   | ShieldConfiguration Ext   | |
|              | - Interval start/end              |   | - Customizes system UI    | |
|              | - Event threshold callbacks       |   | - Sets title, colors, btn | |
|              | - Applies ManagedSettingsStore    |   +---------------------------+ |
|              +-----------------------------------+                                 |
+-----------------------------------------------------------------------------------+
```

---

## 2. Target Decomposition & Boundaries

### Target 1: `VocabShield` (Main App)
- **Role:** Primary user experience: Onboarding, Vocabulary management, Quizzing, Limits configuration, Dashboard analytics, Notification scheduling.
- **Frameworks:** SwiftUI, SwiftData, FamilyControls, DeviceActivity, ManagedSettings, UserNotifications, AVFoundation, Charts.
- **Entitlements:**
  - `com.apple.developer.family-controls` (Distribution & Development).
  - `com.apple.security.application-groups`: `group.com.vocabshield.app`.

### Target 2: `DeviceActivityMonitorExtension`
- **Role:** Background process managed by iOS `DeviceActivityCenter`. Executes threshold triggers when monitored apps exceed daily minute limits.
- **Frameworks:** DeviceActivity, ManagedSettings.
- **Entitlements:**
  - `com.apple.security.application-groups`: `group.com.vocabshield.app`.
- **Constraint:** Sandboxed, ephemeral execution window (under 10 seconds), cannot display UI directly.

### Target 3: `ShieldConfigurationExtension`
- **Role:** Customizes the visual presentation of the system Shield screen shown to the user when an app is restricted.
- **Frameworks:** ManagedSettingsUI, ManagedSettings.
- **Constraint:** Only provides data (`ShieldConfiguration`) back to the system; cannot host custom interactive SwiftUI text fields.

---

## 3. Data Flow & Communication Matrix

| Sender | Receiver | Mechanism | Payload / Purpose |
|---|---|---|---|
| Main App | DeviceActivityMonitor | App Group `UserDefaults` + `DeviceActivityCenter` | Rule configurations, application tokens, activity schedules |
| DeviceActivityMonitor | ManagedSettingsStore | ManagedSettings Framework | Mutate `shield.applications` to block apps at threshold |
| Main App | ManagedSettingsStore | ManagedSettings Framework | Clear `shield.applications` upon successful Quiz unlock or Emergency Exit |
| Main App | Notification Center | UserNotifications Framework | Scheduled passive flashcard reminders (07:30, 12:15, 22:30) |
| System | ShieldConfiguration Ext | `ShieldConfigurationDataSource` | Return localized colors, badge, title, subtitle for Shield UI |

---

## 4. Key Architectural Patterns

### 4.1 Feature-First Folder Structure
```
VocabShield/
├── App/
│   ├── VocabShieldApp.swift
│   └── AppEnvironment.swift
├── DesignSystem/
│   ├── Theme.swift
│   ├── Colors.swift
│   └── Components/
├── Features/
│   ├── Home/
│   ├── Vocabulary/
│   ├── Practice/
│   ├── Limits/
│   └── Settings/
├── Services/
│   ├── ScreenTime/
│   ├── SpacedRepetition/
│   ├── Notification/
│   ├── Quiz/
│   └── Audio/
├── Models/
│   ├── Domain/
│   └── Persistence/
└── Extensions/
```

### 4.2 Dependency Injection Container
Each Feature ViewModel receives protocols rather than concrete singletons to enable parallel testing and deterministic mocking in Swift Testing:
```swift
@MainActor
protocol ScreenTimeManaging: Sendable {
    var authorizationStatus: FamilyControls.AuthorizationStatus { get }
    func requestAuthorization() async throws
    func applyLimit(rule: AppLimitRule) async throws
    func removeShield(for token: ApplicationToken) async throws
    func triggerEmergencyExit() async throws
}
```

### 4.3 Swift Concurrency Safety
- All UI-bound state is annotated with `@MainActor`.
- Services performing background computations (SRS scheduling, file serialization) use structured concurrency (`async/await`, task groups).
- Cross-boundary data structures conform strictly to `Sendable`.

---

## 5. Unified Learning Engine Architecture (V53.0 Phase 1)

All study flows (Combined Learning Session, Standalone Review, Practice Quiz, and Screen Time Unlock Quiz) share a single unified pipeline centered under `VocabShield/Services/LearningEngine/`:

| Component | Responsibility |
|---|---|
| `AnswerEvaluator` | Normalizes UK/US variants, evaluates cloze & typing answers, classifies `.minorTypo`, `.wrongWordForm`, `.validAlternativeNotTarget`, and `.forgotten`. |
| `SRSScheduler` (`IntervalLadderScheduler`) | Conforms to `SpacedRepetitionScheduling` (enabling Phase 3 FSRS swap); separates Scheduled Review vs Extra Practice, enforces `eventKey` idempotency, multi-context `Mastered`, max-1 demotion per `sessionID`, typo/audio protection, and records per-skill evidence via `SkillTracker`. Delegated from `SRSEngine`. |
| `FSRSScheduler` & `FSRSExperimentComparator` | Second `SpacedRepetitionScheduling` implementation (FSRS v4.5 `Stability`/`Difficulty`/`Retrievability`, statelessly reconstructed from `ReviewRecord`) injectable via `SRSEngine(scheduler:)`, alongside corpus readiness comparator (`>= 20` scheduled recalls, `>= 5` words). `IntervalLadderScheduler` stays safe default per §15. |
| `SkillTracker` | Maintains 5 independent `SkillEvidenceRecord` entries (`recognition`, `activeRecall`, `listening`, `contextUsage`, `pronunciation`) in `VocabularyWord.skillProfileJSON`, keeping unpracticed skills `.unassessed` (`score == nil`), mapping each exercise strictly to its relevant skill(s), decoupling pronunciation from `Mastered`, and merging cloud sync JSON per skill. |
| `ContextSelector`, `CuratedExampleBank` & `ExtendedExampleBank` | Supplies multi-context paired examples offline (expanded with multi-sense & core IELTS/ForumFlash entries), deduplicates by FNV-1a `contextFingerprint`, validates single unambiguous cloze slots, raises context difficulty when `contextUsage >= 80`, and prevents repeats across intro → recall → retry → Screen Time Quiz. |
| `CollocationEngine` & `CollocationExtractor` | Parses clean English collocations from ForumFlash `pattern` metadata and builds `.collocationChoice` exercises updating `Context Usage` without inflating `New Word` gates. |
| `MultiSenseCoordinator` | Isolates progress across distinct senses (`bank` money vs river, `appointment` meeting vs role), propagates progress across same-sense peers across Collections without losing `topics`, and supplies disambiguated recall cues. |
| `ExerciseSelector` | Chooses adaptive review exercise modes (`listening` / `collocationChoice` / `contextUsage` / `activeRecall` / `recognition`) based on weakest skill and memory level without inflating `New Word` gates. |
| `WordSelector` | Selects due review/quiz words ordered by overdue timestamp (without an outer CEFR starvation barrier), recall trouble score, last-seen date, and collection round-robin; exposes `balanceNewWordBatch` to throttle consecutive conjunctions/linkers. |
| `SessionPlanner` | Builds Combined Session V2 queues (`3` new + up to `2` due old, Phase 1 intro+recog+due -> checkpoint gate -> Phase 2 fresh-context adaptive recall) and 3-step Smart Screen Time Quiz queues (zero `New Word`). |
| `ReviewBacklogManager` | Non-blocking due/overdue analyzer (`moderate` at `>= 10` due or `>= 5` overdue > 24h; `high` at `>= 20` due or `>= 10` overdue) surfaced by `HomeBacklogAdvisoryBannerView` in `HomeView`. |
| `LearningAnalytics` | Computes 7-day / 30-day retention (`nil` / `"Đang thu thập dữ liệu"` when `< 3` eligible samples), weak skill breakdown, high-lapse words, and repeated contexts inside `VocabularyStatisticsService.computeSnapshot`, surfaced in `SettingsLearningAnalyticsCardView`. |
| `VocabularyDataAuditor` | Inspects words and example banks for exact duplicates, near-duplicates (`Jaccard >= 0.85`), missing translations, short sentences (`< 5` words), and multi-target cloze collisions. |

`ThreeStageLearningSessionView`, `QuizView`, `WordDetailView`, and `QuickAudioReviewSheet` emit unified `eventKey`, `senseID`, `exampleID`, `contextFingerprint`, `timeTakenSeconds`, `pronunciationAccuracy`, and `errorType` telemetry through `SRSEngine.applyLearningAttempt`.
