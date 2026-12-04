# BÁO CÁO ĐIỀU TRA NGUYÊN NHÂN GỐC — SCREEN TIME & APP LIMITS (VOCABSHIELD V5.0)
**Tài liệu:** `docs/SCREEN_TIME_ROOT_CAUSE_AUDIT.md`  
**Ngày thực hiện:** 2026-11-15  
**Hệ thống:** Xcode 26.3, Swift 6.2.4, iOS 17.0+ Simulator & Physical iPhone 15 Pro Max  
**Người thực hiện:** Senior iOS Developer & Software Architect (/duan)

---

## 1. TỔNG QUAN VẤN ĐỀ
Người dùng báo cáo tính năng App Limits không hoạt động trong thực tế:
1. TikTok hoặc các ứng dụng bị giới hạn không xuất hiện Shield khi quá thời gian.
2. Việc thêm ứng dụng chỉ là thêm tên và icon text, không có `ApplicationToken` thật liên kết với iOS.
3. Không có cơ chế nhận diện khi người dùng mở ứng dụng và không có luồng bắt buộc làm bài kiểm tra khi đạt ngưỡng.
4. Logo ứng dụng từ `logo.pdf` chưa được cập nhật vào `Assets.xcassets`.
5. Màn hình chỉnh thời gian bị hạn chế ở 45 phút và có nguy cơ nhầm lẫn 1 phút thành 60 phút.

---

## 2. BẢNG PHÂN TÍCH 14 CÂU HỎI BẮT BUỘC (SECTION 7.2)

| STT | Câu hỏi kiểm tra bắt buộc | Thực trạng quan sát | Nguyên nhân gốc & Đánh giá rủi ro |
|---|---|---|---|
| **1** | **FamilyControls authorization đã approved chưa?** | `notDetermined` trên Simulator; trên thiết bị thật cần được cấp quyền thủ công qua `AuthorizationCenter.shared.requestAuthorization(for: .individual)`. | Khi chưa được cấp quyền (`.approved`), mọi lệnh gọi `DeviceActivityCenter.startMonitoring` đều ném lỗi `UsageTrackingErrorDomain Code=2` ("This application has not been authorized for Family Controls"). |
| **2** | **ApplicationToken có thực sự được lưu không?** | **CHƯA ĐƯỢC LƯU**. Trong code cũ (`LimitsView.swift:537-555`), "Thêm ứng dụng" chỉ thêm các rule preset tạo bằng chuỗi String `"TikTok"`, `applicationTokenData` rỗng (`Data()`). | Không có `ApplicationToken`, iOS không biết ứng dụng nào cần đo lường thời gian và không thể gán Shield. |
| **3** | **startMonitoring có được gọi không?** | Đã được gọi trong code (`ScreenTimeManager.startMonitoring`), nhưng gọi với `DeviceActivityEvent(threshold:)` **KHÔNG truyền tham số `applications:`**! | Khi không truyền `applications: Set<ApplicationToken>`, `DeviceActivity` theo dõi toàn bộ thiết bị chứ không phải ứng dụng cụ thể. |
| **4** | **startMonitoring có trả lỗi không?** | Trên Simulator trả lỗi `UsageTrackingErrorDomain Code=2` do chưa có Family Controls authorization. | Cần bọc xử lý lỗi rõ ràng, phân biệt môi trường Simulator (không có Apple FamilyControls Agent) và thiết bị thật. |
| **5** | **Activity và Event Name có đúng không?** | Đúng: `com.vocabshield.monitoring` và `com.vocabshield.limitReached`. | Tên định danh hợp lệ, cần đảm bảo tính đồng nhất giữa Main App và Extension. |
| **6** | **DeviceActivityMonitor Extension có chạy không?** | **CHƯA CÓ EXTENSION TARGET TRONG PROJECT**. File `DeviceActivityMonitorService.swift` chỉ nằm trong target Main App! | Trong kiến trúc iOS, `DeviceActivityMonitor` bắt buộc phải là một App Extension độc lập (`com.apple.deviceactivity-monitor`). Main App không nhận được callback khi ở chế độ nền/bị đóng. |
| **7** | **App Group có được cấu hình ở đúng target không?** | File `VocabShield.entitlements` chưa tồn tại trong repo trước Sprint này; target chưa cấu hình `CODE_SIGN_ENTITLEMENTS`. | Đã bổ sung `VocabShield.entitlements` với `group.com.vocabshield.app` và `com.apple.developer.family-controls`. Cần Extension chia sẻ chung App Group. |
| **8** | **Extension có đọc được rule không?** | Do chưa có Extension target riêng biệt, việc chia sẻ dữ liệu qua App Group chưa được kích hoạt. | Cần tạo storage chia sẻ (UserDefaults theo App Group hoặc SwiftData ModelContainer chia sẻ) để Extension đọc được active tokens. |
| **9** | **Event callback có được gọi không?** | Main App không bao giờ nhận được `eventDidReachThreshold` từ hệ điều hành vì Apple chỉ gọi phương thức này trên tiến trình Extension. | Đây là lý do cốt lõi giải thích vì sao TikTok quá thời gian mà không có Shield xuất hiện. |
| **10** | **ManagedSettingsStore có áp dụng Shield đúng token không?** | Code cũ trong `DeviceActivityMonitorService.swift:25` gọi `store.shield.applicationCategories = .all()`, khóa bừa bãi toàn bộ hệ thống thay vì khóa `store.shield.applications = targetTokens`. | Sửa thành `store.shield.applications = Set<ApplicationToken>`. |
| **11** | **Có store khác đang xóa Shield không?** | `UnlockSessionManager` gọi `store.shield.applications = nil` khi mở khóa. Nếu không đồng bộ trạng thái, có thể dỡ shield ngoài ý muốn. | Cần quản lý vòng đời `UnlockSession` tập trung. |
| **12** | **Có callback cũ ghi đè trạng thái mới không?** | Có nguy cơ nếu schedule cũ của DeviceActivity chưa được hủy trước khi đăng ký schedule mới. | Cần `activityCenter.stopMonitoring([activityName])` trước khi re-arm. |
| **13** | **Có vấn đề entitlement hoặc signing không?** | **CÓ**. Entitlement `com.apple.developer.family-controls` đòi hỏi Provisioning Profile có capability Family Controls từ Apple Developer Portal. Trên tài khoản miễn phí (Personal Team), Apple không cấp quyền FamilyControls cho thiết bị thật. | Đã cấu hình entitlements đúng chuẩn. Với tài khoản Developer chính thức, cần bật capability trên developer.apple.com. |
| **14** | **Có sai sót khi cập nhật monitoring sau Quiz không?** | Chưa có cơ chế re-arm ngưỡng với `ApplicationToken` cụ thể sau khi hoàn thành Quiz. | Cần thiết lập `startRewardMonitoring` truyền đúng `applications: tokens` và threshold thưởng. |

---

## 3. KIẾN TRÚC MỤC TIÊU 4 THÀNH PHẦN (VOCABSHIELD V5.0)

```mermaid
graph TD
    subgraph MainApp ["Main App (com.vocabshield.app)"]
        FCAuth["FamilyControls AuthorizationCenter"]
        FAPicker["FamilyActivityPicker (Chọn TikTok thật)"]
        TokenStore["Lưu ApplicationToken vào SwiftData & App Group"]
        ActivityCenter["DeviceActivityCenter.startMonitoring"]
        QuizEngine["Quiz & Vocabulary Challenge (3 câu hỏi)"]
        UnlockMgr["UnlockSessionManager (Thưởng 40 phút)"]
        DiagView["Màn hình Chẩn đoán giới hạn"]
    end

    subgraph AppGroup ["Shared App Group: group.com.vocabshield.app"]
        SharedTokens["Target ApplicationTokens Data"]
        SharedConfig["Limit & Reward Durations"]
        SharedLogs["Diagnostic Event Log"]
    end

    subgraph ExtMonitor ["Extension: DeviceActivityMonitor"]
        ThresholdCallback["eventDidReachThreshold()"]
        ShieldApply["ManagedSettingsStore.shield.applications = tokens"]
        NotifyUser["UNUserNotificationCenter (Nhắc học từ vựng)"]
    end

    subgraph ExtShield ["Extension: ShieldConfiguration"]
        ShieldUI["Giao diện Shield VocabShield (Midnight Indigo & Gold)"]
        ShieldText["Thông báo: Hoàn thành 3 câu hỏi để mở khóa TikTok"]
    end

    subgraph ExtAction ["Extension: ShieldAction"]
        ActionHandler["handle(action: .primaryButtonPressed) -> .close"]
    end

    FAPicker -->|Nhận token| TokenStore
    TokenStore -->|Ghi token| SharedTokens
    TokenStore -->|Đăng ký sự kiện| ActivityCenter
    ActivityCenter -->|iOS kích hoạt callback| ThresholdCallback
    SharedTokens -->|Đọc token| ThresholdCallback
    ThresholdCallback -->|Kích hoạt khiên| ShieldApply
    ThresholdCallback -->|Gửi thông báo| NotifyUser
    ShieldApply -->|Hiển thị giao diện| ShieldUI
    ShieldUI -->|Bấm nút trên Shield| ActionHandler
    ActionHandler -->|Mở ứng dụng chính| QuizEngine
    QuizEngine -->|Vượt qua 3 câu| UnlockMgr
    UnlockMgr -->|Dỡ khiên 40 phút| ShieldApply
```

---

## 4. KẾ HOẠCH HÀNH ĐỘNG KHẮC PHỤC

1. **Khắc phục Real App Selection (P0):**
   - Loại bỏ hoàn toàn sheet tạo ứng dụng bằng text/preset giả.
   - Nút "Thêm ứng dụng" gọi trực tiếp `FamilyActivityPicker` chính thức của Apple.
   - Khi chọn ứng dụng, lấy `ApplicationToken`, lưu vào `AppLimitRule` và App Group.
   - Hiển thị ứng dụng trong danh sách bằng `Label(applicationToken)` chính thức từ SDK.

2. **Khắc phục Time Picker (P0):**
   - Hỗ trợ stepper phút (1...240), stepper giây (0...59), và presets: `1m, 5m, 15m, 30m, 45m, 60m`.
   - Lưu chuẩn `limitDurationSeconds`. Presets 1m = 60s, 5m = 300s, 60m = 3600s. Không bao giờ biến 1m thành 60m.

3. **Cập nhật App Icon từ `logo.pdf` trang 6 (P1):**
   - Đã trích xuất biểu tượng Mầm vàng, lá mầm mềm mại, 4 ngôi sao lấp lánh trên nền xanh chàm đậm `#1D1B49`.
   - Kích thước chuẩn 1024x1024, không bo góc sẵn, không trong suốt.
   - Đã cấu hình `Assets.xcassets` và `PBXResourcesBuildPhase` trong `project.pbxproj`.

4. **Xây dựng Màn hình Chẩn đoán giới hạn ứng dụng (Diagnostics) (P1):**
   - Tab Cài đặt / Chẩn đoán hiển thị chi tiết: Authorization Status, App Group Status, Token Count, Active Rules, Monitoring Activity, Last Start, Last Threshold, Last Error.
   - Có nút copy báo cáo chẩn đoán an toàn (loại bỏ thông tin nhạy cảm).

5. **Xây dựng các Extension và Shared App Group (P0):**
   - Tạo code nguồn cho `DeviceActivityMonitorExtension`, `ShieldConfigurationExtension`, `ShieldActionExtension`.
   - Kết nối dữ liệu qua App Group `group.com.vocabshield.app`.
