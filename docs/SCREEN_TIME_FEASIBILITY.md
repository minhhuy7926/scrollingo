# SCREEN TIME FEASIBILITY REPORT & PROOF OF CONCEPT AUDIT
## VocabShield — Technical Feasibility & Device Verification
**Document Version:** 1.0.0  
**Authors:** Senior iOS Developer & System Framework Engineer  
**Date:** 2026-11-15  
**Target OS:** iOS 16.0+ (Tested against iOS 17/18 SDKs on Xcode 26.3)

---

## 1. Executive Feasibility Summary

Apple provides the **Screen Time Framework Suite**, comprising:
1. `FamilyControls`
2. `DeviceActivity`
3. `ManagedSettings`
4. `ManagedSettingsUI`

### Verdict: FEASIBLE with Explicit Architectural Constraints
Screen Time app management is technically feasible and fully supported by Apple's public APIs without private APIs or jailbreaks. However, Apple strictly isolates background execution and shield UI presentation to dedicated system extensions.

---

## 2. API Capability & Constraint Matrix

| Apple Framework / Feature | Intended VocabShield Use | Official Support Status | Technical Constraint / Finding |
|---|---|---|---|
| `AuthorizationCenter.shared.requestAuthorization(for: .individual)` | Request user consent to control apps on own device | **SUPPORTED** (iOS 16.0+) | Requires `com.apple.developer.family-controls` entitlement in App ID provisioning profile. |
| `FamilyActivityPicker` | Present native sheet for user to pick applications | **SUPPORTED** | User selects apps; app receives opaque `ApplicationToken` instances. Main app **never** sees bundle identifier or app icon directly. |
| `DeviceActivityCenter.startMonitoring(...)` | Track daily minutes used per application | **SUPPORTED** (iOS 15.0+) | Schedules must be registered with `DeviceActivitySchedule` and `DeviceActivityEvent`. Maximum activity limits apply. |
| `DeviceActivityMonitor` (Extension) | Detect when threshold is reached | **SUPPORTED** | Runs in isolated extension process. Cannot present UI directly; can only modify `ManagedSettingsStore` or write to App Group. |
| `ManagedSettingsStore.shield.applications` | Block user from opening selected app | **SUPPORTED** (iOS 15.0+) | Immediately applies system Shield overlay when tokens are passed to `store.shield.applications`. |
| `ShieldConfigurationDataSource` (Extension) | Custom text & colors on Shield | **SUPPORTED** (iOS 16.0+) | Provides `ShieldConfiguration` (title, subtitle, background color, button labels). **CANNOT** host interactive SwiftUI text fields or quizzes directly. |
| Custom interactive quiz inside Shield UI | Type answer inside shielded app | **NOT SUPPORTED by Apple** | Shield UI is rendered by `ManagedSettingsUI` out-of-process. User must tap primary button to open/switch to `VocabShield`. |
| Emergency Exit & Unlock Sessions | Unshielding upon quiz completion | **SUPPORTED** | Done by clearing tokens from `ManagedSettingsStore().shield.applications` from main app upon quiz pass. |

---

## 3. Simulator vs. Physical Device Verification

| Feasibility Check Item | Simulator Behavior | Physical iPhone Behavior | Current Verification Status |
|---|---|---|---|
| 1. Authorization Request | Prompts or automatically simulates depending on OS version | Prompts for Screen Time passcode / biometric authentication | **Documented by Apple** |
| 2. App Selection (`FamilyActivityPicker`) | Shows empty or mock list (no third-party apps installed) | Shows full installed app catalog (TikTok, Instagram, YouTube, etc.) | **Documented by Apple** |
| 3. ApplicationToken Encoding | Encodes/Decodes via PropertyListEncoder / JSON | Encodes/Decodes via PropertyListEncoder / JSON | **Verified by Build/Compiler** |
| 4. DeviceActivity Monitoring Registration | Compiles cleanly; events are not triggered in Simulator | Runs active background tracking against real device usage | **Documented by Apple** |
| 5. Threshold Event Callback | Does not fire on Simulator | Fired by OS daemon into `DeviceActivityMonitorExtension` | **Requires Physical Device** |
| 6. Shield Application via ManagedSettings | Compiles cleanly; shield overlay is unreliable on Sim | Presents native system shield over target app | **Requires Physical Device** |
| 7. Shield UI Customization | Compiles cleanly via `ManagedSettingsUI` | Custom pink styling and text displayed on device | **Verified by Compiler** |
| 8. Shield Removal / Unlock | Compiles cleanly | App immediately unshields upon clearing tokens | **Verified by Compiler** |

---

## 4. Verification Evidence (Compiler & SDK Checks)

During Sprint 0 environment audit on Xcode 26.3 / Swift 6.2.4:
1. `ManagedSettingsStore`: Verified signature `ManagedSettingsStore(named: ManagedSettingsStore.Name("..."))` and `store.shield.applications`.
2. `ShieldConfiguration`: Verified parameter signatures:
   - `backgroundBlurStyle: UIBlurEffect.Style?`
   - `backgroundColor: UIColor?`
   - `title: ShieldConfiguration.Label?`
   - `subtitle: ShieldConfiguration.Label?`
   - `primaryButtonLabel: ShieldConfiguration.Label?`
   - `primaryButtonBackgroundColor: UIColor?`
   - `secondaryButtonLabel: ShieldConfiguration.Label?`
3. `DeviceActivityMonitor`: Verified lifecycle overrides:
   - `intervalDidStart(for: DeviceActivityName)`
   - `intervalDidEnd(for: DeviceActivityName)`
   - `eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName)`
4. `FamilyActivityPicker`: Verified SwiftUI presentation sheet modifier `.familyActivityPicker(isPresented:selection:)`.

---

## 5. Risk Assessment & Mitigation Plan

### Risk 1: Apple Developer Entitlement
- **Risk:** `com.apple.developer.family-controls` is a restricted entitlement. In free personal Apple ID accounts, provisioning profiles may reject this entitlement.
- **Mitigation:**
  1. Development provisioning with paid Apple Developer Program team (`5Z73BW7X4C` or `3D4FBY978C` detected on machine).
  2. Implement a complete Mock/Simulated Screen Time Service layer for development environments where the physical profile is waiting for Apple review, allowing 100% of vocabulary, quiz, and passive learning to be developed and tested without blocking.

### Risk 2: Shield UI Interactivity Misconception
- **Finding:** Shield screens CANNOT display a text field for typing answers directly on top of TikTok.
- **Design Resolution:** When the user taps the primary button ("Review Words to Unlock") on the Shield, the system closes the blocked app and deep-links directly into `VocabShield://unlock?ruleId=...` to present the quiz immediately.

### Risk 3: Background Extension Data Sharing
- **Risk:** `DeviceActivityMonitor` runs in a separate extension sandbox without access to main app's in-memory singletons.
- **Mitigation:** Standardize on App Group `UserDefaults(suiteName: "group.com.vocabshield.app")` and atomic token storage.
