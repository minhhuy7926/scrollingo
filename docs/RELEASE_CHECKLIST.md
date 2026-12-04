# RELEASE & APP STORE READINESS CHECKLIST
## Scrollingo (VocabShield) — TestFlight & App Store Compliance
**Document Version:** 4.0.0 (V61.0 Sync)  
**Status:** SIMULATOR VERIFIED + PHYSICAL DEVICE `huyhihi` DEBUG MIC PIPELINE VERIFIED (Screen Time `FamilyActivityPicker` & Archive/TestFlight remain not run per scope)

---

## 1. Apple App Store Guidelines Audit

- [x] **Guideline 2.5.1 (Software Requirements):** Apps must only use public APIs. (Scrollingo strictly uses public `FamilyControls`, `DeviceActivity`, `ManagedSettings`, `ManagedSettingsUI`, `UserNotifications`, `SwiftData`, `WidgetKit`, `ActivityKit`). [PASSED]
- [x] **Guideline 5.1.1 (Data Collection & Storage):** Explicit user consent for Screen Time. Clear in-app explanation that Screen Time is only used for personal habit tracking. Zero 3rd party advertising SDKs. [PASSED]
- [x] **Guideline 5.4 (Family Controls & Screen Time):** Apps utilizing FamilyControls explicitly document their functionality. Individual mode is used respectfully without disabling core device communication (Phone, Messages, Emergency SOS). [PASSED]
- [x] **Privacy Manifest (`PrivacyInfo.xcprivacy`):** [PASSED]
  - Included required reason APIs:
    - `NSPrivacyAccessedAPICategoryUserDefaults` (Reason `CA92.1`)
    - `NSPrivacyAccessedAPICategoryFileTimestamp` (Reason `C617.1`)
  - Declared `NSPrivacyTracking = false`.
  - Declared zero tracking domains (`NSPrivacyTrackingDomains = []`).

---

## 2. Entitlements & Provisioning Verification

- [x] **Main Target (`VocabShield`):**
  - `com.apple.developer.family-controls`: Configured for Screen Time authorization.
  - Swift 6 Concurrency checks: Zero project data race warnings.
- [x] **Monitor Extension Architecture (`DeviceActivityMonitorService`):**
  - Event threshold triggers & daily reset handling implemented and tested.
- [x] **Shield UI Extension Architecture (`ShieldConfigurationService`):**
  - Custom Shield content with Mèo Cam Scrollingo brand emblem, primary unlock CTA, and secondary emergency exit button (`11/11` XCTests pass).
- [x] **Widget & Live Activity Extension (`ScrollingoWidgetExtension`):**
  - `Montserrat-SemiBold` + `NotoSans-{Regular,Medium,SemiBold}` fonts bundled, Small/Medium/Accessory widgets + Dynamic Island unlock timer (iOS 16.2+) + `ScrollingoQuickReviewControlWidget` gated strictly to `@available(iOSApplicationExtension 18.0, iOS 18.0, *)` while preserving `IPHONEOS_DEPLOYMENT_TARGET = 17.0`.

---

## 3. Pre-Release Verification Matrix

| Verification Item | Target Environment | Pass Criteria | Status |
|---|---|---|---|
| Release Build (`CODE_SIGNING_ALLOWED=NO`, 5 targets) | Xcode (iOS Simulator SDK) | 0 Errors, 0 Project Warnings | **SIMULATOR VERIFIED** |
| Swift Testing Suite (`VocabShieldTests`) | iOS Simulator (`iPhone 17 Pro`) | All Unit & Layout Tests Pass (100%) | **PASSED (179/179 tests in 20 suites)** |
| Shield XCTest Suite (`ShieldConfigurationTests`) | iOS Simulator (`iPhone 17 Pro`) | All Shield Tests Pass (100%) | **PASSED (11/11 tests)** |
| Typography & SF Symbols Coverage (`T01..T13`, `V61`) | iOS Simulator & Static AST Audit | 100% `Montserrat-SemiBold` + `NotoSans` (`400/500/600`), 0 `.rounded`, 0 raw system `.font(...)`, SF Symbols UI | **PASSED** |
| Physical Device Build & Mic Hardware Tap (`huyhihi`) | Hardware iPhone (`00008130-000A34C10E32001C`) | Debug install + `AVAudioSessionCategoryPlayAndRecord` + `AVAudioEngine` `48kHz` `28800 frames` WAV (`119296 B`) | **DEVICE HARDWARE MIC VERIFIED** (FamilyControls picker / Archive not run) |
| Privacy Manifest | `PrivacyInfo.xcprivacy` | Apple Mandatory Schema Validation | **PASSED** |
