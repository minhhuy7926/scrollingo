# SCROLLINGO IMPLEMENTATION PLAN (PLAN.md)
## Architecture & Version Roadmap
**Version:** 2.3.0  
**Current Phase:** Phase 0 + V62.0 — Codex × Antigravity Mic/STT Finalization, Acoustic Speech Scoring & Vietnamese-Familiar IPA

---

## Sprint 0: Environment, Skill Audit & Screen Time Feasibility (Baseline)
- [x] Environment Audit (Xcode 26.3, Swift 6.2.4, Code Signing Identities, Connected iPhone 15 Pro Max).
- [x] Skill Audit (Project & Global skills verified).
- [x] Screen Time API Feasibility Analysis & SDK Compiler Verification.
- [x] Technical Documentation (`docs/PRD.md`, `docs/ARCHITECTURE.md`, `docs/DATABASE_SCHEMA.md`, `docs/UI_UX_SPEC.md`, `docs/SCREEN_TIME_FEASIBILITY.md`, `docs/SPRINT_PLAN.md`, `docs/TEST_PLAN.md`, `docs/DECISIONS.md`, `docs/RELEASE_CHECKLIST.md`).
- [x] User Review & Gate Sign-off for Sprint 0 (Baseline complete; superseded by V53.0–V59.2 releases).

---

## Sprint 1: App Foundation & Design System
- Setup Xcode project with SwiftUI & SwiftData.
- Implement Design System tokens (`Theme.swift`, `Colors.swift` with Pink theme `#EC4899`).
- 5-Tab Navigation Shell (`Home`, `Vocabulary`, `Practice`, `Limits`, `Settings`).
- SwiftData container setup and initial seed data.

---

## Sprint 2: Vocabulary Management
- Vocabulary CRUD interfaces and persistence.
- Topics carousel, filtering, and tag management.
- Real-time search engine.
- Audio pronunciation playback using `AVSpeechSynthesizer`.

---

## Sprint 3: Quiz & Spaced Repetition (SRS)
- Quiz Engine: Vietnamese Meaning -> Type English Word.
- 4-Tier Progressive Hint system.
- SRS scheduling algorithm (Leitner 5-box intervals).
- Unit tests with Swift Testing (`SRSEngineTests`, `QuizEngineTests`).

---

## Sprint 4: Passive Learning Notifications
- `NotificationScheduler` using `UserNotifications`.
- Fixed daily schedule: 07:30 (Morning), 12:15 (Midday), 22:30 (Night).
- Format: `Word /IPA/ — Meaning`.
- Notification settings and deep linking.

---

## Sprint 5: Custom App Limits
- `ScreenTimeManager` wrapper around `AuthorizationCenter`.
- `FamilyActivityPicker` sheet presentation and `ApplicationToken` persistence.
- Per-app daily limit configuration (5 to 180 minutes).
- Monitoring registration with `DeviceActivityCenter`.

---

## Sprint 6: Shield, Vocabulary Unlock & Emergency Exit
- `DeviceActivityMonitorExtension` for threshold event handling.
- `ShieldConfigurationExtension` for customized pink shield UI.
- Vocabulary Unlock flow & `UnlockSession` management.
- Unconditional Emergency Exit and Snooze control.

---

## Sprint 7: Learning Dashboard & UI Polish
- Swift Charts integration for retention curves and daily counts.
- Dark mode audit and Dynamic Type scaling.
- VoiceOver labels and accessibility traits.

---

## Sprint 8: Advanced Features
- WidgetKit Home Screen / Lock Screen Widget (Word of the Day).
- Live Activities for study session tracking.
- Isolated AI Vocabulary Assistant service.

---

## Sprint 9: App Store & Release Readiness
- Privacy Manifest (`PrivacyInfo.xcprivacy`).
- StoreKit and Apple App Store review compliance check.
- Regression testing and TestFlight build preparation.

---

## Learning Engine V2 & Dynamic Context Learning (V53.0+)

### Phase 1 (P0): Core Learning Quality & Dynamic Context Learning — DONE (2026-11-25)
- [x] **Unified Learning Engine (`VocabShield/Services/LearningEngine/`):** Tách module rõ ràng `AnswerEvaluator`, `SRSScheduler` (`IntervalLadderScheduler`), `ContextSelector` (`CuratedExampleBank`), `WordSelector`, `SessionPlanner`, `VocabularyDataAuditor` dùng chung cho Học mới, Học kết hợp, Ôn tập và Quiz mở khóa Screen Time.
- [x] **Nâng cấp 4 bậc ghi nhớ & SRS V2:** Phân biệt rạch ròi `Scheduled Review` vs `Extra Practice` (không tăng interval trước hạn); `Mastered` tách khỏi ngưỡng cứng 80% phát âm và yêu cầu >= 3 lượt Active Recall cách quãng trên >= 2 ngữ cảnh khác nhau; chặn hạ nhiều bậc trong cùng `sessionID`; lỗi đánh máy nhẹ 1 ký tự (`.minorTypo`), anh-anh/anh-mỹ, hoặc lỗi audio/STT không tụt hạng; idempotency bằng `eventKey`.
- [x] **Dynamic Context Learning & Data Cleanup:** Loại bỏ 7 câu trùng trong `SampleVocabularySeeder`, làm sạch 20 câu ví dụ ngắn/đa đích trong `Data/*.csv`, xoay vòng câu ví dụ giữa Flashcard → Active Recall → Retry (đổi câu mới hoặc chuyển `recallTyping`) → Screen Time Quiz, ẩn bản dịch trước `recallCloze` trừ khi bấm gợi ý, và hiện câu hoàn chỉnh + bản dịch sau khi nộp cả đúng lẫn sai.
- [x] **Combined Session V2 (3+2 due-only) & Smart Screen Time Quiz (3 câu):** Mặc định 3 từ mới + tối đa 2 từ cũ thực sự đến hạn; Quiz mở khóa 3 bước (Recognition/Listening → Active Recall → Context Usage), không chứa `New Word`.
- [x] **Kiểm thử & Build:** Release build pass (`0` project warnings); `140 tests / 15 suites` pass trên Simulator (`LearningEngineV2Phase1Tests` 23/23 cases).

### Phase 2 (P1): Adaptive Learning — Multi-Skill Profile, Backlog Management & Learning Analytics — DONE (2026-11-25)
- [x] **Multi-Skill Memory Profile (`SkillTracker`):** Kích hoạt mô hình 5 kỹ năng (`recognition`, `activeRecall`, `listening`, `contextUsage`, `pronunciation`) trên `VocabularyWord.skillProfileJSON` và `VocabularyWord.skillProfile`; phân tách cập nhật theo đúng loại bài tập, giữ trạng thái `"Chưa đánh giá"` (`score == nil`) cho kỹ năng chưa có dữ liệu, tách điểm phát âm khỏi điều kiện `Mastered`, và gộp hồ sơ đa thiết bị trong `ScrollingoCloudSyncService.mergePayloads`.
- [x] **Adaptive Exercise Selection & Cân bằng từ mới (`ExerciseSelector`, `WordSelector`, `SessionPlanner`, `QuizEngine`):** Ưu tiên dạng bài tập phù hợp điểm kỹ năng yếu hơn khi ôn tập đến hạn và trong Smart Screen Time Quiz, ưu tiên câu ví dụ khó hơn ở `ContextSelector` khi `Context Usage >= 80`, và cân bằng batch từ mới để tránh dồn quá nhiều từ nối hoặc từ trùng nghĩa dài.
- [x] **Review Backlog Management & Learning Analytics (`ReviewBacklogManager`, `LearningAnalytics`, `DatabaseService`):** Thêm cảnh báo backlog nhẹ nhàng không khóa học mới (`moderate >= 10 due || >= 5 quá hạn`, `high >= 20 due || >= 10 quá hạn`) trên `HomeView`; tính 7-day / 30-day retention, thống kê kỹ năng yếu, từ hay quên và ngữ cảnh lặp trên `VocabularyLibrarySnapshot` với hiển thị trung thực `"Đang thu thập dữ liệu"` khi `< 3` mẫu đủ điều kiện (`SettingsLearningAnalyticsCardView`).
- [x] **Minimalist UI & Kiểm thử:** Cập nhật `WordDetailView` (5 kỹ năng + ngữ cảnh khác nhau), `QuickAudioReviewSheet` (tách phát âm khỏi ngưỡng `Mastered`), `HomeView` (`HomeBacklogAdvisoryBannerView` + chú thích `Mastered`), `SettingsView` (`SettingsLearningAnalyticsCardView`). Release build pass (`0` project warnings); `144 tests / 16 suites` pass trên Simulator (`LearningEngineV2Phase2Tests` `P2-T01..P2-T08`, `V50.0 T3` layout 375pt/393pt giữ nguyên `0` drift).

### Phase 3 (P2): Advanced Learning — Extended Example Bank, Collocation Learning, Multi-Sense, 5,000-Word Optimization & FSRS — DONE (2026-11-25)
- [x] **Mở rộng ngân hàng ví dụ (`ExtendedExampleBank` & `ContextSelector`):** Bổ sung kho câu đa ngữ cảnh ngoại tuyến (>= 6 từ/câu, 100% đơn trị cloze) cho các từ đa nghĩa (`bank`, `book`, `appointment`, `design`, `bill`, `share`, `address`, `yield`, `shift`) và các từ IELTS/ForumFlash trọng điểm (`mitigate`, `urbanisation`, `public health`, `renewable energy`, ...), đạt `0` câu trùng/ngắn/đa đích qua `VocabularyDataAuditor`.
- [x] **Collocation Learning & Làm giàu kho 5.000 từ (`CollocationEngine`, `ForumFlashImporter`, `WordDetailView`):** Trích xuất collocation tiếng Anh sạch từ `pattern` (tách khỏi nhãn ngữ pháp tiếng Việt và placeholder `+ N`, `+ sth`) cho `> 3.500` mục từ ForumFlash mà vẫn giữ `cefrLevel == nil` và `5.000` bản ghi; thêm dạng bài `.collocationChoice` cập nhật riêng kỹ năng `Context Usage` và không tự nâng `New Word → Familiar`.
- [x] **Multi-Sense Vocabulary & Tối ưu 5.000 từ (`MultiSenseCoordinator`, `SampleVocabularySeeder`, `QuizEngine`):** Cô lập tiến độ từng nghĩa riêng (`bank` ngân hàng vs `bank` bờ sông, `appointment` cuộc hẹn vs bổ nhiệm); đồng bộ cùng một nghĩa giữa nhiều Collection không làm mất `topics`; lọc distractor cùng loại/hình thái loại bỏ homograph ở quy mô 5.000 từ; hiển thị trạng thái nhớ từng nghĩa trong `WordDetailView`.
- [x] **FSRS Scheduler & So sánh định lượng (`FSRSScheduler`, `FSRSExperimentComparator`, `SRSEngine`):** Triển khai `FSRSScheduler` (FSRS v4.5 Stability/Difficulty/Retrievability) tuân thủ `SpacedRepetitionScheduling` và giữ đầy đủ hàng rào Learning Engine V2; giữ `IntervalLadderScheduler` làm mặc định an toàn theo §15 kèm `FSRSExperimentComparator` đo mức sẵn sàng (`>= 20` lượt Active Recall trên `>= 5` từ). Release build pass (`0` project warnings); `151 tests / 17 suites` pass trên Simulator (`LearningEngineV2Phase3Tests` `P3-T01..P3-T07`).

---

## V56.0: Hoàn thiện Học từ mới — Từ loại đầy đủ, Phiên âm Anh–Mỹ (US) / Anh–Anh (UK) đã xác minh, Audio khớp biến thể & Kiểm định 3 tầng — DONE (2026-11-25)
- [x] **Từ loại tiếng Việt đầy đủ & Đặc điểm ngữ pháp xác minh (`LexicalMetadataResolver`, `VocabularyWord`):** Ánh xạ toàn bộ 9+ loại từ (`Danh từ`, `Động từ`, `Tính từ`, `Trạng từ`, `Đại từ`, `Giới từ`, `Liên từ`, `Từ hạn định`, `Thán từ`, `Mạo từ`, `Số từ`, `Tiểu từ`) và cấu trúc cụm từ (`Cụm danh từ`, `Cụm động từ`, `Thành ngữ`), chỉ trích xuất đặc điểm ngữ pháp từ dữ liệu xác minh (`usagePattern` / `grammarPattern`), phát hiện từ loại gộp lẫn sai, và hiển thị `"Chưa có từ loại đã xác minh"` khi thiếu.
- [x] **Phiên âm nguyên bản & Khử lỗi heteronym / phrase concatenation (`IPAFormatter.preserveSourceIPA`, `VerifiedIPALexicon`, `ForumFlashImporter`, `SampleVocabularySeeder`):** Bổ sung ~45 cặp heteronym chuẩn Oxford/Cambridge theo `(word|pos)` và sửa 29 từ đơn ghép lặp trọng âm kép; tách bạch `Phrase Citation` nối từng từ (`2.767` mục) khỏi phiên âm cụm từ đã xác minh; phân biệt biến thể chia dạng xuất hiện trong câu ví dụ; hiển thị trung thực `"Chưa có phiên âm Anh–Mỹ (US) đã xác minh"` / `"Chưa có phiên âm Anh–Anh (UK) đã xác minh"`.
- [x] **Audio khớp biến thể US / UK (`AudioService.resolveStrictVoice`, `speakStrictVariant`):** Tách nghiêm ngặt `en-US` vs `en-GB` không giả lập chéo, gắn `AVSpeechSynthesisIPANotationAttribute` cho từ đơn có IPA xác minh, và trả thông báo không khả dụng rõ ràng khi thiếu giọng đọc tương ứng.
- [x] **Màn hình Học từ mới 10 phần & Chống lộ đáp án (`NewWordFamiliarizationView`, `QuizView`, `ThreeStageLearningSessionView`, `QuizComponents`, `WordDetailView`, `ExerciseSelector`):** Sắp xếp chuẩn 10 mục cột dọc đơn, nhóm riêng nghĩa/cách dùng khác đã xác minh, bỏ `speakingPassed = true` khi chỉ xem làm quen, ẩn từ loại/IPA/target trong Recall & Listening (cả VoiceOver) và loại trừ mục `Lỗi chặn sử dụng` khỏi bài nghe/phát âm thích ứng.
- [x] **Kiểm thử & Ảnh chụp Simulator:** Release build (`CODE_SIGNING_ALLOWED=NO`, 5 targets) pass `0` project warnings; Simulator `iPhone 17 Pro` pass **161/161 tests across 18 suites** (`NewWordLexicalIPAAudioTests` `T01..T10` + audit toàn kho `5.080` mục từ). Đã chụp UI Light & Dark Mode trên Simulator.

---

## V57.0: Hệ thống Typography chuẩn hóa — Montserrat Semibold (600) & Noto Sans (400 / 500 / 600) — DONE (2026-11-26)
- [x] **Đóng gói Font Local & Giấy phép OFL (`VocabShield/Resources/Fonts/`, `Info.plist`, `ScrollingoWidgetExtension/Info.plist`):** Đóng gói 4 tệp tĩnh `Montserrat-SemiBold.ttf`, `NotoSans-Regular.ttf`, `NotoSans-Medium.ttf`, `NotoSans-SemiBold.ttf` kèm `Montserrat-OFL.txt` và `NotoSans-OFL.txt`; khai báo `UIAppFonts` và gắn target membership cho cả `VocabShield` và `ScrollingoWidgetExtension`.
- [x] **Design System Typography 30+3 vai trò & Dynamic Type (`AppTypography.swift`, `Theme.swift`, `VocabShieldApp.swift`):** Triển khai `ScrollingoFontFace`, `TypographyRole` (30 vai trò chính + 3 vai trò con nội dòng ở §2–§5), đăng ký runtime `CTFontManagerRegisterFontsForURL`, `SynchronizedTranscriptHighlighter` (`0` thay đổi font/weight/size/ngắt dòng), `playbackClock` chữ số cố định `.monospacedDigit()`, và thay thế chỉ thị font hệ thống cũ trên các thành phần tự thiết kế (trong khi giữ nguyên hộp thoại hệ thống iOS, Shield Extension và `SF Symbols`).
- [x] **Chuẩn hóa Màn hình Học từ mới, Trình phát tua được & Đồng bộ toàn app (`NewWordFamiliarizationView`, `QuizComponents`, `AudioService`, `ThreeStageLearningSessionView`, `QuickAudioReviewSheet`, `QuizView`, `HomeView`, `CollectionDetailView`, `WordDetailView`, `LimitsView`, `SettingsView`, `AccountAuthSheets`, `AddWordSheet`, `EditWordSheet`, `FirstTimeOnboardingSheet`, `OnboardingAndTour`, `WordOfTheDayWidgetView`, `ScrollingoWidgetBundle`):** Cố định thứ tự đọc `Từ vựng → IPA → Từ loại → Nghĩa → Cách dùng → Ví dụ → Bản dịch`, hỗ trợ `ViewThatFits`, tốc độ nghe `1.0x Chuẩn` / `0.75x Chậm`, trình phát tua được `SeekableAudioPlayerControlCard` ẩn transcript trước khi nộp bài, và viết hoa chữ cái đầu câu tiếng Việt cho nhãn UI.
- [x] **Kiểm thử & Ảnh chụp (`TypographySystemTests.swift` `T01..T10`):** Release build (`CODE_SIGNING_ALLOWED=NO`, 5 targets) `** BUILD SUCCEEDED **` với `0` warnings; Simulator `iPhone 17 Pro` pass **171/171 tests across 19 suites** (`0` failures, `0` warnings). Đã chụp UI Light & Dark Mode trên Simulator.

---

## V58.0: Sắp xếp lại toàn bộ bố cục giao diện & Thiết kế lại khu vực Level / Bậc ghi nhớ — DONE (2026-11-26)
- [x] **Helper tiếng Việt cho Level (`VocabularyWord.swift`, `CollectionLevelPartitioner.swift`):** Bổ sung `WordMemoryLevel.fullVietnameseTitle` (`Từ mới`, `Làm quen`, `Nhớ vững`, `Thành thạo`) và `CollectionStudyLevel.badgeCEFRCode` / `partBadgeText` (`Phần 1`, `Phần 2`...) tách rời mã cấp và phần để không còn nhồi chữ vào vòng tròn nhỏ.
- [x] **Sắp xếp lại `HomeView.swift` & Hợp nhất thẻ Level (`HomeTopHeaderBarView`, `HomeHeroBannerCardView`, `HomeLevelsOverviewCardView`):** Tinh gọn thanh trên (`Scrollingo` + streak + tìm kiếm + sắp xếp), đưa nút CTA học chính vào thẳng thẻ Hero để giảm tầng chồng ở đầu trang, hợp nhất 4 bậc ghi nhớ (thanh tỷ lệ đa màu + lưới 2×2 thoáng rộng) và Lộ trình CEFR `A1–C2` (lưới 3×2 badge + tên tiếng Việt + thanh tiến độ, giữ không dùng `ScrollView(.horizontal)` để bảo toàn `V50.0 T3`).
- [x] **Thiết kế lại `CollectionDetailView.swift` (`CollectionDetailHeaderView`, `CollectionLevelSelectorBarView`, `CollectionLevelChipView`, `CollectionMemoryLevelsStripView`, `CollectionReferenceWordCardView`):** Thay chip tròn 40pt bằng thẻ chặng ngang (`badgeCEFRCode` + `Phần N` + `subtitle` + thanh tiến độ `learned/total`), gom Tìm kiếm + thanh chip lọc tiếng Việt liền kề danh sách từ.
- [x] **Hoàn thiện `ThreeStageLearningSessionView.swift`, `NewWordFamiliarizationView.swift`, `WordDetailView.swift`, `QuickAudioReviewSheet.swift` (`PracticeHubView`), `LimitsView.swift`, `SettingsView.swift`:** Thay nhãn tiếng Anh thô (`"New Word"`) trên giao diện tổng kết và chi tiết từ bằng badge tiếng Việt đầy đủ, chuyển danh sách kỹ năng `PracticeHubView` sang bố cục icon trái → tiêu đề/mô tả → chevron phải chuẩn iOS, đồng bộ `AppTypography` trên Donut Chart & thẻ Hồ sơ/Giới hạn.
- [x] **Kiểm thử & Ảnh chụp Simulator:** Release build (`CODE_SIGNING_ALLOWED=NO`, 5 targets) `** BUILD SUCCEEDED **` (`0` warnings); Simulator `iPhone 17 Pro` pass **171/171 tests across 19 suites** + **11/11 XCTest** (`V50.0 T3` 375pt/393pt zero overflow, `TypographySystemTests` `T01..T10`). Đã chụp 6 ảnh nghiệm thu (`v58_*.png`, `1206x2622 px`).

---

## V59.0: Chuyển hệ thống chữ sang Be Vietnam Pro & Bộ Icon Vector 2.5D phong cách Duolingo — DONE (2026-11-26)
- [x] **Đóng gói Font `Be Vietnam Pro` OFL & Giữ `NotoSans-Medium` cho IPA/Clock (`VocabShield/Resources/Fonts/`, `Info.plist`, `ScrollingoWidgetExtension/Info.plist`, `project.pbxproj`):** Bundle 4 tệp tĩnh `BeVietnamPro-Medium.ttf` (500), `BeVietnamPro-SemiBold.ttf` (600), `BeVietnamPro-Bold.ttf` (700), `BeVietnamPro-ExtraBold.ttf` (800) kèm `BeVietnamPro-OFL.txt`; giữ lại `NotoSans-Medium.ttf` (500, `weightTrait=0.200`) + `NotoSans-OFL.txt` duy nhất cho `.ipaText` và `.playbackClock` do `Be Vietnam Pro` thiếu 22 ký tự IPA và thiếu chữ số bảng `tnum`; gỡ bỏ 4 tệp font cũ (`Montserrat-SemiBold.ttf`, `Montserrat-OFL.txt`, `NotoSans-Regular.ttf`, `NotoSans-SemiBold.ttf`).
- [x] **Cập nhật Design System `AppTypography.swift` (loại bỏ nét mảnh 400):** Chuyển 30 vai trò chính + 3 vai trò con sang `BeVietnamPro-{ExtraBold,Bold,SemiBold,Medium}` (`500..800`) và `NotoSans-Medium` cho `.ipaText` / `.playbackClock`.
- [x] **Xây dựng bộ Icon Vector 2.5D gốc (`ScrollingoIcons.swift`):** Triển khai `ScrollingoTactileBlock`, `ScrollingoTabIcon` (thay icon tab dưới), `ScrollingoMemoryStageIcon` (4 bậc Từ mới → Thành thạo), `ScrollingoPracticeSkillBadge` (5 kỹ năng Luyện tập), `ScrollingoFlameIcon`, `ScrollingoTargetIcon`, `ScrollingoSpeakerIcon`, và `ScrollingoVectorGlyph` (60+ mã icon 2 lớp + gờ đáy 3D lấy cảm hứng hình khối Duolingo, vẽ vector mới hoàn toàn cho Scrollingo).
- [x] **Đồng bộ toàn app & Widget (`Theme.swift`, `MainTabView`, `HomeView`, `CollectionDetailView`, `NewWordFamiliarizationView`, `QuizComponents`, `ThreeStageLearningSessionView`, `QuickAudioReviewSheet`, `WordDetailView`, `SettingsView`, `EditAppLimitSheet`, `AvatarComponents`, `WordOfTheDayWidgetView`, `ScrollingoWidgetBundle`):** Áp dụng `ScrollingoIcons` và `Be Vietnam Pro` trên toàn bộ màn hình chính, tab bar, badge kỹ năng, cài đặt, giới hạn và widget.
- [x] **Kiểm thử & Nghiệm thu Simulator (`TypographySystemTests.swift`):** `plutil -lint` `OK`, Release build (`CODE_SIGNING_ALLOWED=NO`) `** BUILD SUCCEEDED **` (`0` errors, `0` warnings), Simulator `iPhone 17 Pro` pass **171/171 Swift Testing tests (19 suites)** + **11/11 XCTests**, chụp 6 ảnh nghiệm thu `v59_*.png` (`1206x2622 px`).

---

## V59.1: Hoàn thiện 100% độ phủ Icon Vector 2.5D & Quét sạch `.font(.system(...))` sang `Be Vietnam Pro` — DONE (2026-11-26)
- [x] **Mở rộng `ScrollingoIcons.swift` phủ 100% symbol Bộ từ / Kỹ năng / Thao tác UI (`ScrollingoVectorGlyph`, `ScrollingoInlineIcon`):** Bổ sung đủ vector 2 lớp phong cách hình khối Duolingo cho toàn bộ **111** mã biểu tượng còn thiếu (`DatabaseService` default topics, 25 collection `ForumFlashImporter`, `CollectionSheets.iconOptions`, `VocabularySkillKind`, `LearningStageType`, `ScrollingoAvatarPreset`, nút phát/tua/sắp xếp/cài đặt/giới hạn/onboarding), gỡ nhánh fallback `Image(systemName:)` trong `ScrollingoVectorGlyph` và `TactileIconBadge`.
- [x] **Thay thế toàn bộ `Image(systemName:)` tự thiết kế & dọn sạch `.font(.system(...))` / ALL-CAPS (`Theme`, `OnboardingAndTour`, `AvatarComponents`, `MainTabView`, `FirstTimeOnboardingSheet`, `HomeView`, `CollectionDetailView`, `CollectionSheets`, `NewWordFamiliarizationView`, `ThreeStageLearningSessionView`, `QuickAudioReviewSheet`, `QuizComponents`, `QuizView`, `WordDetailView`, `AddWordSheet`, `EditWordSheet`, `VocabularyIllustrationService`, `LimitsView`, `EditAppLimitSheet`, `SettingsView`, `AccountAuthSheets`, `WordOfTheDayWidgetView`, `ScrollingoWidgetBundle`):** Giữ nguyên `Menu { ... }` hệ thống, accessory lock-screen / Dynamic Island compact-minimal widget và CoreGraphics/Emoji theo ranh giới iOS; giữ `NotoSans-Medium` cho `.ipaText`, `.playbackClock`, phoneme chips trong `QuizComponents` và đồng hồ đếm ngược Live Activity; chuyển toàn bộ tiêu đề mục ALL-CAPS trong `WordDetailView` sang viết hoa đầu câu tiếng Việt.
- [x] **Kiểm thử & Ảnh chụp Simulator (`TypographySystemTests.swift` `T11`):** Bổ sung `T11` xác nhận 100% biểu tượng hỗ trợ `ScrollingoVectorGlyph` và `0` `design: .rounded` trong UI tự thiết kế; `plutil -lint` `OK`, Release build (`CODE_SIGNING_ALLOWED=NO`) `** BUILD SUCCEEDED **`, Simulator `iPhone 17 Pro` pass **172/172 Swift Testing tests (19 suites, 35.911s)** + **11/11 XCTests**, chụp 4 ảnh nghiệm thu `v59_1_*.png` (`1206x2622 px`).

---

## V59.2: Hoàn tất 100% `Be Vietnam Pro`, Preset Avatar / Sticker Vector 2.5D & Đồng bộ Tài liệu Dự án — DONE (2026-11-26)
- [x] **Quét sạch 53 lời gọi font SF Pro thô (`.font(.caption/.subheadline/.footnote/.system)`):** Thay thế hoàn toàn sang `BeVietnamPro-{Medium,SemiBold,Bold}` qua `AppTypography` trên 10 tệp UI (`AvatarComponents`, `FirstTimeOnboardingSheet`, `NewWordFamiliarizationView`, `QuizComponents`, `QuizView`, `ThreeStageLearningSessionView`, `AccountAuthSheets`, `SettingsView`, `WordDetailView`, `VocabularyIllustrationService`) và chuyển Dynamic Island icon về `.imageScale(.small).fontWeight(.bold)` (`ScrollingoWidgetBundle`), đồng thời bỏ `.italic()` tiếng Việt ở `WordDetailView`.
- [x] **Preset Avatar Vector 2.5D & 20 Symbol Minh họa (`AvatarStorageService`, `ScrollingoIcons`, `VocabularyIllustrationService`):** Thay thế `UIImage(systemName:)` trong `AvatarStorageService.renderPresetAvatarImage` bằng `drawChunkyPresetEmblem` vẽ tay CoreGraphics 2.5D có gờ đáy 3D & vệt sáng; nâng cấp `renderCuteStickerImage` lên khung thẻ nổi 2.5D bo mềm; bổ sung đủ 20 symbol minh họa/fallback vào `ScrollingoVectorGlyph`.
- [x] **Kiểm định `T12` & Đồng bộ Tài liệu (`TypographySystemTests`, `docs/UI_UX_SPEC.md`, `docs/RELEASE_CHECKLIST.md`, `PLAN.md`, `PROGRESS.md`, `HANDOFF-2026-11-26.md`):** Thêm kiểm định tự động `T12` đảm bảo `0` font SF Pro thô & `0` `UIImage(systemName:)` ở Preset Avatar; đồng bộ spec bảng màu Cobalt/Green/Orange, bố cục 4 tab và ma trận kiểm chứng mới nhất.

---

## V60.0: Tua âm thanh mượt liên tục (Sample-Accurate Scrubbing) & Bộ 6 tốc độ `0.5x – 2.0x` — DONE (2026-11-26)
- [x] **Engine tua mượt liên tục theo mili-giây (`AudioService.swift`):** Thêm `AudioPlaybackSpeed` (6 mức `0.5x`, `0.75x`, `1.0x`, `1.25x`, `1.5x`, `2.0x`), `AudioTimelineModel` `60fps` tách biệt tránh re-render toàn màn hình, tổng hợp PCM WAV (`RenderedSpeechClip` + `AVAudioPlayer` `enableRate = true` + cache LRU), tua chính xác `0.001s` không giật về ranh giới từ, `toggleSeekablePlayPause` / `pauseActivePlayback` / `resumeActivePlayback` giữ nguyên vị trí khi Tạm dừng, và đổi tốc độ trực tiếp ngay cả khi đang phát.
- [x] **Trình phát & Thanh 6 tốc độ UI/UX mượt (`QuizComponents.swift`):** Thiết kế `SmoothAudioScrubberView` (kéo/chạm `60-120fps`, nảy track & thumb có nhãn thời gian nổi `%.1fs`), nút `-3s` / `+3s`, và `PlaybackSpeedSelectorBar` (thanh 6 nút ngang tự xuống lưới `3×2` khi Accessibility).
- [x] **Đồng bộ toàn bộ màn hình học & Kiểm định `T13` (`QuickAudioReviewSheet`, `ThreeStageLearningSessionView`, `NewWordFamiliarizationView`, `TypographySystemTests`):** Lưu thống nhất `AudioPlaybackSpeed.preferredSpeedStorageKey`, giữ nguyên thứ tự đọc `Từ vựng → IPA → Từ loại → Nghĩa → Cách dùng → Ví dụ → Bản dịch`, bổ sung test `T13` xác minh tua trong cùng một từ dài không nhảy về đầu từ, Pause giữ vị trí và `375pt` zero overflow ở `.accessibility3`.


---

## V61.0: Sửa triệt để Micro & So sánh 2 giọng, Thiết kế lại Luyện nghe & Menu Tốc độ, Tìm kiếm & Sắp xếp trực tiếp, Đồng bộ Montserrat + Noto Sans + SF Symbols, Bảo vệ Notification SRS & Control Widget iOS 18 — DONE (2026-11-26)
- [x] **P0 Khắc phục triệt để Micro & Nghe/So sánh 2 giọng (`AudioService.swift`, `QuizComponents.swift`, `VocabShieldApp.swift`):** Tách `PronunciationRecordingState` (7 trạng thái), tái tạo `AVAudioEngine` sau khi kích hoạt `.playAndRecord`, retry ổn định route `90ms`, bắt native hardware format (`format: nil`) + `WAVTapCapture` + `AVAudioConverter` sang mono PCM cho `SFSpeechRecognizer`, ghi file WAV tạm (`scrollingo_user_voice_preview.wav`) kèm nút `Nghe giọng bạn` / `Nghe giọng mẫu` / `So sánh 2 giọng` độc quyền, log chuẩn đoán `os.Logger` (không log giọng/transcript), và UX `Mở Cài đặt` / `Thử lại`. Xác minh phần cứng thực tế trên iPhone `huyhihi` (`48000 Hz`, `28800 frames`, `119296 bytes` WAV, `succeeded: true`).
- [x] **P0 Menu tốc độ & Trình phát thống nhất + Tối giản Màn Luyện nghe (`AudioService.swift`, `QuizComponents.swift`, `ThreeStageLearningSessionView.swift`, `NewWordFamiliarizationView.swift`, `QuickAudioReviewSheet.swift`):** Chuyển 6 tốc độ thành SwiftUI `Menu` (`Tốc độ: 1×` mặc định; `0,5× .. 2×`), đổi tốc độ lúc Pause không tự phát, bổ sung `-5s` / `+5s`, phát lại từ đầu, `Lặp lại`, chế độ thu gọn cho từ ngắn; gỡ linh vật Mèo Cam khỏi từng câu hỏi luyện nghe cá nhân; giữ nút `Kiểm tra đáp án` ở đáy và ẩn IPA/transcript trước khi nộp.
- [x] **P1 Tìm kiếm & Sắp xếp tích hợp (`VocabularySearchNormalizer.swift`, `HomeView.swift`, `CollectionDetailView.swift`):** Gỡ nút kính lúp & sắp xếp rời trên Header; tích hợp tìm kiếm offline (tiếng Việt có/không dấu `đ -> d`, cụm từ, từ loại, CEFR, Collection) và menu `Sắp xếp: ...` có nhãn không ghi đè `sortOrder` thủ công.
- [x] **P1 Đồng bộ Design System (`AppTypography.swift`, `ScrollingoIcons.swift`, `Theme.swift`, `Info.plist`):** Khôi phục cặp font `Montserrat Semibold` (600) + `Noto Sans` (`400/500/600`), dùng `SF Symbols` sạch cho UI (giữ Mèo Cam), bỏ khối/viền bóng 3D dày và chuẩn hóa CTA chính sang Cobalt `#1D6BFF`.
- [x] **P0 Bảo vệ Notification SRS & P1 App Intents (iOS 17+) + Control Widget (iOS 18+) (`NotificationScheduler.swift`, `NotificationDelegate.swift`, `ScrollingoAppShortcuts.swift`, `ScrollingoWidgetBundle.swift`):** Đăng ký `Ôn ngay`, `Nhắc lại tối nay`, `Luyện 30 giây` với `0` nâng bậc SRS/XP/`ReviewRecord`; bổ sung `QuickReviewDueWordsIntent` (`Ôn nhanh 3 từ đến hạn`, lọc chỉ từ đã học đến hạn, giữ `IPHONEOS_DEPLOYMENT_TARGET = 17.0`) và `ScrollingoQuickReviewControlWidget` dưới `@available(iOSApplicationExtension 18.0, iOS 18.0, *)`.
- [x] **Kiểm chứng (`V61MicListeningSearchNotificationTests`, `TypographySystemTests`):** Simulator Release Build `0` lỗi/`0` cảnh báo; Simulator Test Suite đạt **179/179 Swift Testing (20 suites) + 11/11 XCTests (`190/190` passed)**; xác minh phần cứng micro trực tiếp trên iPhone `huyhihi`.

---

## V62.0 (Phase 0 — Codex Local × Antigravity): Khử Race Micro/STT, Phân tích Âm học & Chấm điểm Phát âm N-Best, và IPA Quen mắt Người Việt — DONE (2026-11-26)
- [x] **Codex Local Track 2A (`AudioService.swift`, `QuizComponents.swift`):** Gắn `sessionToken` pre-`await`, `cancelRecordingImmediately()`, `stopRecordingAndFinalizeSpeech` (`600ms`, `.processingSpeech`) chờ `isFinal` cho từ ngắn, `.spokenAudio` + `0.04s` `preUtteranceDelay` cho từ lẻ, `SFSpeechAudioBufferRecognitionRequest` (`addsPunctuation = false`, `.dictation`, `contextualStrings`), `VoiceAcousticMetrics` từ PCM thực trong `WAVTapCapture`, chấm điểm `PronunciationAssessmentEngine.assess` với 26 nhóm đồng âm hai chiều, N-best, cảnh báo âm lượng nhỏ & âm cuối mờ; khóa nút nghe mẫu khi đang thu âm và tách helper `nonisolated` cho Swift 6.
- [x] **Antigravity Track 2B (`VocabularyWord.swift`, `LexicalMetadataResolver.swift`, `NewWordFamiliarizationView.swift`, `WordDetailView.swift`):** Chuẩn hóa `IPAFormatter.vietnameseFamiliarIPA` sang Broad IPA Oxford/SGK Tiếng Anh Việt Nam (`·`), sửa `fixMidWordOnsetStress` & `splitIPASyllablesForGuide`, thêm `vietnameseReadingGuide` (`Đọc quen mắt: ...`) và `vietnameseKeySoundTips` trên Học từ mới & Chi tiết từ (giữ nguyên `preserveSourceIPA`, không rò rỉ đáp án quiz, `AppTypography` đầy đủ).
- [x] **Cross-Review & Kiểm chứng (`V61MicListeningSearchNotificationTests.swift` `M01`/`M02`/`P01`):** Codex read-only cross-review 7 file; Simulator Release Build `** BUILD SUCCEEDED **`; Simulator Test Suite đạt **181/181 Swift Testing (20 suites) + 11/11 XCTests (`192/192` passed)**; chụp `v62_familiar_ipa_light.png` & `v62_speaking_assessment_light.png`; xác minh phần cứng micro trên iPhone `huyhihi` (`48000 Hz`, `28800 frames`, `119296 bytes`, `succeeded: true`).
