# Scrollingo — Ứng dụng iOS Học từ vựng Tiếng Anh & Kiểm soát Thời gian

Ứng dụng iOS 17+ hoạt động **offline-first**, kết hợp hệ thống học từ vựng lặp lại ngắt quãng (**SRS**) theo ngữ cảnh với **Apple Screen Time API** để giới hạn các ứng dụng gây xao nhãng và mở khóa thông minh bằng bài kiểm tra từ vựng.

---

## Giao diện ứng dụng

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/01_home_light.png" width="240" alt="Trang chủ (Light)"/><br/><sub><b>Trang chủ (Light)</b></sub></td>
    <td align="center"><img src="docs/screenshots/02_home_dark.png" width="240" alt="Trang chủ (Dark Mode)"/><br/><sub><b>Trang chủ (Dark Mode)</b></sub></td>
    <td align="center"><img src="docs/screenshots/03_new_word_ipa.png" width="240" alt="Học từ mới & IPA quen mắt"/><br/><sub><b>Học từ mới &amp; IPA quen mắt</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/04_word_detail_speaking.png" width="240" alt="Chi tiết từ & Luyện phát âm"/><br/><sub><b>Chi tiết từ &amp; Luyện phát âm</b></sub></td>
    <td align="center"><img src="docs/screenshots/05_practice_hub.png" width="240" alt="Trung tâm Luyện tập"/><br/><sub><b>Trung tâm Luyện tập</b></sub></td>
    <td align="center"><img src="docs/screenshots/06_screen_time_limits.png" width="240" alt="Giới hạn Screen Time"/><br/><sub><b>Giới hạn Screen Time</b></sub></td>
  </tr>
</table>

---

## Tính năng nổi bật

- **Hệ thống học từ vựng thích ứng (SRS & CEFR A1–C2):**
  - Kho **5.000+ từ vựng** chia theo chủ đề và cấp độ CEFR `A1–C2`.
  - Tách biệt giai đoạn làm quen từ mới và **Active Recall** theo ngữ cảnh; phân tầng **4 bậc ghi nhớ** (`Từ mới → Làm quen → Nhớ vững → Thành thạo`).
  - Tìm kiếm offline hỗ trợ tiếng Việt có/không dấu (`đ -> d`), cụm từ, từ loại, cấp độ CEFR và bộ từ.
- **Kiểm soát Thời gian & Mở khóa qua Screen Time API:**
  - Tích hợp `FamilyControls`, `DeviceActivity` và `ManagedSettings` để thiết lập giới hạn ứng dụng theo khung thời gian.
  - Hiển thị màn hình chặn (Shield UI) và mở khóa phần thưởng thông qua hoàn thành bài kiểm tra từ vựng.
- **Luyện nghe & Chấm điểm phát âm IPA:**
  - Trình phát âm thanh tua mượt liên tục **6 tốc độ** (`0,5×` – `2×`), hỗ trợ `-5s` / `+5s` và lặp lại.
  - Pipeline thu âm `AVAudioEngine` kết hợp `Speech` và phân tích âm học PCM (`VoiceAcousticMetrics`), chấm phát âm theo từng âm vị IPA (N-best, so sánh trực tiếp giọng mẫu và giọng người dùng).
  - Chuẩn hóa phiên âm IPA (Anh–Mỹ / Anh–Anh) sang dạng quen mắt kèm hướng dẫn đọc theo âm tiết và mẹo khẩu hình cho người Việt.
- **Tiện ích hệ sinh thái iOS & Bảo mật:**
  - Hỗ trợ **Widget màn hình chính**, **Live Activities**, **App Intents** (*Ôn nhanh 3 từ đến hạn*), **Control Widget (iOS 18+)**, giao diện Sáng/Tối và thông báo ôn tập bị động (không tự nâng bậc SRS).
  - Lưu trữ offline bằng **SwiftData**, hỗ trợ đồng bộ đám mây qua **Firebase** (bảo mật thông tin đăng nhập bằng **Keychain** & **PBKDF2-HMAC-SHA256**).

---

## Kiến trúc & Targets (`VocabShield.xcodeproj`)

| Target | Vai trò |
|---|---|
| `VocabShield` | Ứng dụng chính (SwiftUI, SwiftData, Learning Engine, Audio/Speech, Firebase) |
| `DeviceActivityMonitorExtension` | Theo dõi ngưỡng sử dụng Screen Time nền |
| `ShieldConfigurationExtension` | Tùy biến giao diện màn hình chặn Screen Time |
| `ShieldActionExtension` | Xử lý tương tác trên màn hình chặn và điều hướng mở khóa |
| `ScrollingoWidgetExtension` | Widget từ vựng trong ngày, Live Activities & Control Widget (iOS 18+) |
| `VocabShieldTests` | Bộ kiểm thử tự động (`181` Swift Testing + `11` XCTest) |

---

## Công nghệ sử dụng

- **Ngôn ngữ & UI:** Swift, SwiftUI (`iOS 17.0+`), Custom Typography (`Montserrat` + `Noto Sans`)
- **Lưu trữ & Đồng bộ:** SwiftData (offline-first), Firebase (Auth / Firestore), Keychain, PBKDF2-HMAC-SHA256
- **Âm thanh & Giọng nói:** `AVFoundation` (`AVAudioEngine`, `AVAudioPlayer`, `AVSpeechSynthesizer`), `Speech` (`SFSpeechRecognizer`)
- **Hệ thống iOS:** `FamilyControls`, `DeviceActivity`, `ManagedSettings`, `ManagedSettingsUI`, `WidgetKit`, `ActivityKit`, `AppIntents`, `UserNotifications`
- **Kiểm thử:** Swift Testing & XCTest

---

## Kiểm thử & Xác minh

- **Kiểm thử tự động (iOS Simulator `iPhone 17 Pro`):** `192/192` test pass (`181` Swift Testing trên 20 suites + `11` XCTest trong `ShieldConfigurationTests`).
- **Build:** Release build sạch `0` lỗi trên toàn bộ 5 app/extension targets.
- **Thiết bị thật (`iPhone 15 Pro Max`):** Đã xác minh pipeline thu âm phần cứng `AVAudioEngine` ở tần số `48.000 Hz` (`AVAudioSessionCategoryPlayAndRecord` / `AVAudioSessionModeMeasurement`).

---

## Hướng dẫn chạy dự án

1. **Yêu cầu môi trường:** macOS với Xcode (hỗ trợ **iOS 17+ SDK**).
2. **Mở dự án:** Mở `VocabShield.xcodeproj` và chọn scheme `VocabShield`.
3. **Chạy trên Simulator / Thiết bị thật:**
   - Chế độ học từ vựng offline, luyện nghe và kiểm thử unit test hoạt động trực tiếp trên Simulator.
   - Tính năng **Screen Time Shield** (`FamilyControls`) và thu âm giọng nói trực tiếp cần chạy trên thiết bị iPhone thật (có chứng chỉ Apple Developer cấp quyền Family Controls).
   - Nếu muốn bật đồng bộ Firebase trên bản build của bạn, thêm tệp cấu hình riêng vào:
     `VocabShield/Assets.xcassets/FirebaseGoogleServiceInfo.dataset/GoogleService-Info.plist` *(đã được `.gitignore` loại trừ khỏi Git)*.
