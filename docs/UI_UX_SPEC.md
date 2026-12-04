# UI/UX DESIGN SPECIFICATION
## Scrollingo (VocabShield) — Design System & Typography
**Document Version:** 5.0.0 (V61.0 Sync)  
**Design Philosophy:** Clean iOS Native • `Montserrat Semibold (600)` + `Noto Sans (Regular 400 / Medium 500 / Semibold 600)` • Unified Clean `SF Symbols` (with Mèo Cam Brand Character) • Cobalt `#1D6BFF` Primary CTAs • High-Contrast Light & Dark Modes

---

## 1. Color System & Semantic Tokens (`Theme.Colors`)

### 1.1 Palette
| Role | Light Mode Hex | Dark Mode Hex | Usage |
|---|---|---|---|
| Primary Cobalt (`prepBlue`) | `#1D6BFF` (Depth `#1250C8`) | `#1D6BFF` (Tint `#172A4D`) | Primary CTA buttons, active links, tabs |
| Learning Green (`learningGreen`) | `#58CC02` (Depth `#46A302`) | `#58CC02` (Tint `#163314`) | Correct answers, progress bars, solid state |
| Brand Streak Orange (`streakOrange`) | `#FF9600` (Depth `#CC7800`) | `#FF9600` (Tint `#3A2711`) | Mèo Cam mascot, streak flame, warnings |
| Coral Error (`coralRed`) | `#FF4B4B` (Depth `#D33131`) | `#FF4B4B` (Tint `#3A151A`) | Wrong answer, emergency exit CTA |
| Background Canvas (`background`) | `#F4F7FB` (Crisp Alabaster) | `#111827` (Slate Dark) | Full screen view backgrounds |
| Surface / Cards (`surface`) | `#FFFFFF` | `#1E293B` | Cards, table cells, modal sheets |
| Card Border (`cardBorder`) | `#DDE5F0` | `#334155` | Subtle `1pt` card outline |
| Text Primary (`adaptivePrimaryText`) | `#0F172A` | `#F8FAFC` | Main headlines, body copy (`>= 7:1` contrast) |
| Text Secondary (`adaptiveSecondaryText`) | `#475569` | `#94A3B8` | Captions, IPA, subtitles (`>= 4.5:1` contrast) |
| Memory 4 Stages | Cyan `#0EA5E9` → Blue `#2563EB` → Green `#16A34A` → Purple `#8B5CF6` | Same | `Từ mới`, `Làm quen`, `Nhớ vững`, `Thành thạo` |

---

## 2. Typography, Iconography & Listening Controls (V61.0)

Scrollingo standardizes **100%** of app-designed UI on two static OFL families bundled locally in `VocabShield/Resources/Fonts/` and declared in `UIAppFonts` for both `VocabShield` and `ScrollingoWidgetExtension`:

- **Montserrat Semibold (`Montserrat-SemiBold`, weight 600):** Hero brand title (`Scrollingo` 32 pt), main screen titles (28 pt), section headings (20 pt), card/topic titles (18 pt), primary study words (32 pt), vocabulary list words (18 pt), prominent metrics (28 pt), and listening titles (24 pt).
- **Noto Sans (`NotoSans-Regular` 400 / `NotoSans-Medium` 500 / `NotoSans-SemiBold` 600):** All reading copy, explanations (17 pt Regular), IPA strings (18 pt Regular, 0 `.notdef` scalars), part-of-speech & Vietnamese meanings (14/18 pt Medium), target-word highlights & primary buttons (SemiBold), and monospaced playback clocks (`playbackClock` 14 pt Medium + `.monospacedDigit()`).
- **Clean SF Symbols (`ScrollingoIcons.swift` & `Theme.swift`):** Unified `SF Symbols` (`Image(systemName:)`) on tabs, memory stages, skill badges, and inline controls with flat `1pt` card borders and subtle shadows (thick 3D icon blocks and `tactileBorderBottom` lips removed); **Mèo Cam** remains the exclusive brand mascot on Intro / Home / Practice Hub / Session Completion (removed from individual listening question cards).
- **Unified Player & `Tốc độ: 1×` Menu (`AudioService` + `QuizComponents`):** SwiftUI `Menu` (`Tốc độ: 1×` default; `0,5× — Rất chậm` .. `2× — Rất nhanh`) preserves playhead position during real-time speed switches and never auto-plays when paused. `SeekableAudioPlayerControlCard` supports both compact mode (Play/Pause, Restart, Loop, Speed Menu) and full mode (smooth continuous scrubber, clock, `-5s`, `+5s`, Restart, Loop, Speed Menu).
- **4-Tab Bar & Direct Search:** `Trang chủ – Luyện tập – Giới hạn – Cài đặt`; Home Top Bar contains only Logo/Avatar, `"Scrollingo"`, and Streak pill while `"Tìm từ vựng, nghĩa hoặc Collection"` + `"Sắp xếp: ..."` sit inline above Collections & matching words.

---

## 3. Four-Tab Navigation Structure

1. **Trang chủ (`Tab.home`)**:
   - Top Bar: `Scrollingo` + Mèo Cam badge, Streak flame, Search, and Sort menu.
   - Hero Card: Primary daily session CTA + progress.
   - Unified Levels Card: 4 Vietnamese memory stages (`Từ mới`, `Làm quen`, `Nhớ vững`, `Thành thạo`) + CEFR `A1–C2` progress grid.
   - Collections Grid / List & `CollectionDetailView` (levels, search, filters, word cards, `+ Add Word`).

2. **Luyện tập (`Tab.practice` / `PracticeHubView`)**:
   - 5 Skill Rows (`Nghe & Phát âm`, `Tự nhớ chủ động`, `Sử dụng ngữ cảnh`, `Collocation`, `Ghi nhớ nhận diện`) using left 2.5D icon → title/description → chevron layout.
   - Quick Audio Review, Flashcards, New-Word 10-Section Familiarization, and 3-Stage Learning Sessions.

3. **Giới hạn (`Tab.limits`)**:
   - Screen Time Authorization Status Banner.
   - App List with active daily limits (`5–180 min`) & unlock bonus monitoring.
   - "Chọn ứng dụng" button (`FamilyActivityPicker`) & Emergency Exit / Snooze Card.

4. **Cài đặt (`Tab.settings`)**:
   - Account Profile, Avatar Editor (2.5D presets + custom crop), Cloud Sync, & Analytics Card.
   - Passive Learning Schedule (07:30, 12:15, 22:30 toggles & time pickers).
   - Audio & Speech Pronunciation settings (US/UK voice status & speed) and Onboarding Replay.

---

## 4. Key Interaction Flows

### 4.1 The Vocabulary Challenge (Unlock Flow)
1. User enters VocabShield when an app limit is hit.
2. Prompt banner: *"Unlock TikTok for 15 minutes by answering 1 vocabulary question."*
3. Card presents: Vietnamese Meaning (e.g., *"Xe ô tô"*).
4. User enters answer in clean text field with autofocus.
5. On Submit:
   - Correct: Champagne Gold / Emerald celebration cue, *"TikTok unlocked for 15 minutes! Enjoy responsibly."*
   - Incorrect: Shake animation, progressive hint unfolds (Letter mask -> IPA audio -> Reveal answer).

### 4.2 Passive Notification Experience
Lock Screen Card at 07:30:
```
+-------------------------------------------------------+
|  VocabShield                                   07:30  |
|  Morning Vocabulary                                   |
|  Car /kɑːr/                                           |
|  Xe ô tô                                              |
+-------------------------------------------------------+
```
Tapping the notification opens VocabShield directly to the detailed view of `Car`.
