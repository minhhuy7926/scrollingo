# SCROLLINGO SPECIFICATION (SPEC.md)
## Project Specification v1.0.0
**Project Name:** Scrollingo (tên kỹ thuật cũ: VocabShield)
**Tagline:** Turn Screen Time into Learning Time  
**Platform:** iOS 17.0+ (SwiftUI, SwiftData, Screen Time Frameworks)

---

## 1. Problem Statement & Scope

Modern smartphone users spend hours in entertainment and social media applications while struggling to find consistent time to build an active English vocabulary habit. Most screen time management apps either harshly block applications (inducing frustration and uninstalls) or lack educational value.

VocabShield transforms screen time friction into deliberate micro-learning sessions:
1. When a user-defined daily entertainment threshold is met, the system shields the app.
2. The user unlocks an additional session (e.g. 15 minutes) by completing a quick, focused vocabulary recall challenge.
3. Daily passive learning notifications (07:30 Morning, 12:15 Midday, 22:30 Night) reinforce words directly on the lock screen.

---

## 2. Core Personas
- **Primary:** English learners studying for standardized tests (IELTS, TOEIC) who spend excessive time on TikTok, Instagram, YouTube.
- **Secondary:** Professionals desiring bite-sized daily vocabulary expansion without needing 30-minute uninterrupted study sessions.

---

## 3. Product Modules

### 3.1 Vocabulary Management
- Data model: Word, part of speech, IPA, Vietnamese meaning, English definition, example sentences, audio pronunciation, topics, tags.
- Default topics: 10 structured topics (Daily Life, Work, Technology, Education, Health, Travel, Communication, Business, Architecture, IELTS/TOEIC).
- User custom topics, live search, and filtering.

### 3.2 Custom App Limits & Screen Time
- Individual limit per chosen app (5 to 180 minutes/day).
- App selection through `FamilyActivityPicker` returning `ApplicationToken`.
- Daily monitoring schedule via `DeviceActivityCenter`.
- Safe Emergency Exit and Snooze control (5 minutes, max 2/day).

### 3.3 Vocabulary Shield & Unlock
- Shield appearance customized via `ShieldConfigurationDataSource` with friendly motivational messaging.
- Primary button triggers deep link into VocabShield Unlock Challenge.
- Unlock challenge: Meaning → Type Word with 4-tier progressive hints.
- Temporary unlock sessions tracked with expiration timestamps to prevent immediate re-shielding.

### 3.4 Passive Learning Notifications
- 3 fixed milestone alerts: 07:30 (Morning), 12:15 (Midday), 22:30 (Night).
- Format: `[Word] /IPA/ — [Meaning]`.
- Customizable schedule and topic preferences.
- Purely passive: does NOT alter SRS intervals unless tested.

### 3.5 Spaced Repetition System (SRS)
- 5-stage Leitner/SuperMemo model (Level 0: New, Level 1: 1 day, Level 2: 3 days, Level 3: 7 days, Level 4: 14 days, Level 5: 30 days/Mastered).
- Penalty resets on failure; delayed escalation when hints are used.

### 3.6 Learning Dashboard & Analytics
- Track streak, words reviewed, mastery distribution, and quiz accuracy using Swift Charts.

---

## 4. Non-Goals for MVP
- No user accounts, registration, or remote cloud servers required.
- No remote parental control / lockdown of someone else's device.
- No commercial third-party tracking or advertising SDKs.

---

## 5. Learning Engine V2 & Dynamic Context Learning (V53.0)
- **Triết lý:** *Learn less, remember more* — một nguồn sự thật duy nhất qua `UnifiedLearningEngine` cho Học mới, Học kết hợp, Ôn tập và Quiz mở khóa Screen Time.
- **Hệ 4 bậc ghi nhớ:** `New Word → Familiar → Solid → Mastered`.
  - Flashcard, nghe audio hoặc Multiple Choice không tự đẩy `New Word → Familiar`; bắt buộc hoàn thành `Active Recall` độc lập ngay lần đầu.
  - `Solid → Mastered` yêu cầu nhiều lượt `Active Recall` cách quãng hợp lệ (`1 → 3 → 7 → 14 → 30` ngày) trên tối thiểu 2 ngữ cảnh khác nhau (`distinctRecallContextHashes >= 2`), tách khỏi điều kiện cứng 80% phát âm.
- **Scheduled Review vs Extra Practice:** Ôn trước hạn không tăng interval, không nâng bậc và không đẩy lịch `nextReviewAt` ra xa hơn; `correctWithHint` / `correctAfterReveal` gắn `needsExtraReview`; sai nhiều lần trong cùng `sessionID` chỉ hạ tối đa 1 bậc; lỗi đánh máy 1 ký tự (`.minorTypo`) và lỗi micro/audio không hạ bậc.
- **Dynamic Context Learning:** `ContextSelector` + `CuratedExampleBank` ngăn lặp câu giữa Flashcard làm quen → Active Recall → Retry (đổi câu mới hoặc fallback `recallTyping`) → Screen Time Quiz; `recallCloze` chỉ ghép vào câu có đúng 1 chỗ trống, ẩn dịch nghĩa trước khi nộp bài (trừ khi bật gợi ý) và hiển thị câu hoàn chỉnh kèm bản dịch sau khi nộp cả khi đúng lẫn sai.
- **Combined Session & Smart Screen Time Quiz:** Combined Session V2 mặc định 3 từ mới + tối đa 2 từ cũ thực sự đến hạn (`nextReviewAt <= now`); Smart Screen Time Quiz chuẩn 3 câu (`Recognition/Listening → Active Recall → Context Usage`), lọc tuyệt đối `New Word`, tự co giãn khi chỉ có 1–2 từ đã học.
- **V54.0 Adaptive Learning (Phase 2 / P1):**
  - **5-Skill Memory Profile (`SkillTracker`):** Theo dõi độc lập `recognition`, `activeRecall`, `listening`, `contextUsage`, `pronunciation` trên `VocabularyWord.skillProfileJSON`; mặc định `"Chưa đánh giá"` (`score == nil`) nếu chưa có dữ liệu; chỉ cộng/trừ đúng kỹ năng tương ứng với bài tập; tách phát âm khỏi điều kiện `Mastered`; hỗ trợ union merge theo từng kỹ năng trong `ScrollingoCloudSyncService.mergePayloads`.
  - **Adaptive Selection (`ExerciseSelector` & `WordSelector.balanceNewWordBatch`):** Chọn dạng bài ôn theo điểm kỹ năng yếu hơn; nâng độ khó ví dụ trong `ContextSelector` khi `contextUsage >= 80`; cân bằng lô từ mới (tránh quá 1 liên từ/từ nối hoặc trùng nghĩa dài trong `QuizEngine`).
  - **Review Backlog & Honest Analytics (`ReviewBacklogManager` & `LearningAnalytics`):** Banner gợi ý ôn tồn đọng không chặn học mới (`HomeBacklogAdvisoryBannerView`); tỷ lệ giữ trí nhớ 7/30 ngày và tóm tắt kỹ năng hiển thị trung thực `"Đang thu thập dữ liệu"` khi `< 3` mẫu đánh giá hợp lệ (`SettingsLearningAnalyticsCardView`).
- **V55.0 Advanced Learning & FSRS Experimentation (Phase 3 / P2):**
  - **Extended Example Bank (`ExtendedExampleBank`):** Mở rộng ngân hàng ví dụ đa ngữ cảnh + phân tách nghĩa rõ ràng cho các từ đa nghĩa phổ biến (`bank`, `book`, `appointment`, `design`, `bill`, `share`, `address`, `yield`, `shift`) và các cụm IELTS/ForumFlash trọng điểm.
  - **Collocation Learning (`CollocationEngine` & `CollocationExtractor`):** Trích xuất collocation sạch từ `pattern` ForumFlash ngay khi import (`collocationsRaw`) và sinh dạng bài `.collocationChoice` ghép cụm tự nhiên, chỉ ghi nhận vào kỹ năng `Context Usage`.
  - **Multi-Sense & 5,000-Word Distractor Engine (`MultiSenseCoordinator` & `QuizEngine.selectSmartDistractorTerms`):** Phân tách tiến độ giữa các nghĩa khác nhau của cùng mặt chữ, đồng nhất tiến độ cùng một nghĩa giữa nhiều Collection, và loại homograph khỏi phương án nhiễu.
  - **Pluggable FSRS (`FSRSScheduler` & `FSRSExperimentComparator`):** Sẵn sàng tiêm qua `SRSEngine(scheduler: FSRSScheduler())` với đường cong FSRS v4.5 (`Stability` / `Difficulty` / `Retrievability`) và giữ `IntervalLadderScheduler` làm mặc định an toàn theo §15.
