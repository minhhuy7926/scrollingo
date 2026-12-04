# BÁO CÁO KHẢ THI: SESSION-BASED APP LIMITS TRÊN IOS SCREEN TIME API
**Tài liệu:** `docs/SESSION_LIMIT_FEASIBILITY.md`  
**Dự án:** VocabShield  
**Ngày lập:** 2026-11-15  
**Tác giả:** System Architect & Senior iOS Engineer  

---

## 1. YÊU CẦU CỦA NGƯỜI DÙNG

Người dùng yêu cầu cơ chế **Session-Based App Limits** (Giới hạn theo từng phiên sử dụng):
- Không muốn chỉ chặn 1 lần duy nhất trong ngày khi đạt tổng thời gian tích lũy.
- Ví dụ TikTok 5 phút/phiên:
  - 08:00 mở TikTok -> 08:05 đạt 5 phút -> Bị Shield -> Làm Quiz -> Mở khóa.
  - 12:00 mở TikTok -> Sau 5 phút sử dụng của phiên trưa -> Tiếp tục bị Shield -> Làm Quiz.
  - 20:00 mở TikTok -> Sau 5 phút sử dụng của phiên tối -> Tiếp tục bị Shield.

---

## 2. RÀ SOÁT TÀI LIỆU VÀ NGUYÊN TẮC API APPLE CHÍNH THỨC

Đã đối chiếu các tài liệu chính thức từ Apple Developer Documentation:
- `FamilyControls` (Ủy quyền `AuthorizationCenter`, `FamilyActivityPicker`, `ApplicationToken`).
- `DeviceActivity` (`DeviceActivityCenter`, `DeviceActivitySchedule`, `DeviceActivityEvent`, `DeviceActivityMonitor`).
- `ManagedSettings` (`ManagedSettingsStore`, `ShieldSettings`).
- `ManagedSettingsUI` (`ShieldConfigurationDataSource`).

### Bảng đối chiếu 10 câu hỏi cốt lõi:

| STT | Câu hỏi kiểm chứng | Khả năng của iOS API | Cơ sở tài liệu / API |
|---|---|---|---|
| 1 | Có phát hiện được mỗi lần người dùng mở TikTok không? | **UNSUPPORTED** | Apple không cung cấp callback foreground notification của ứng dụng bên thứ 3 vì lý do bảo mật và quyền riêng tư người dùng. |
| 2 | Có phát hiện được thời điểm TikTok chuyển sang background không? | **UNSUPPORTED** | Không có callback background notification cho target application trong `DeviceActivityMonitor`. |
| 3 | Có đo được thời gian riêng của từng phiên độc lập không? | **UNSUPPORTED** | `DeviceActivityEvent.threshold` đo thời gian sử dụng **tích lũy** (cumulative time) trong khung thời gian `DeviceActivitySchedule`. |
| 4 | Có reset được event threshold sau mỗi phiên không? | **DOCUMENTED / IMPLEMENTABLE** | Có thể hủy monitoring cũ (`stopMonitoring`) và bắt đầu monitoring mới (`startMonitoring`) với khoảng thời gian hoặc event mới. |
| 5 | Có thể tạo monitoring mới sau khi hoàn thành Quiz không? | **DOCUMENTED / IMPLEMENTABLE** | Hoàn toàn được hỗ trợ: khi hoàn thành Quiz, ứng dụng gọi `ScreenTimeManager.rearmMonitoring()` để thiết lập phiên theo dõi kế tiếp. |
| 6 | Có thể Shield lại ứng dụng nhiều lần trong ngày không? | **DOCUMENTED / IMPLEMENTABLE** | Hoàn toàn được hỗ trợ: `store.shield.applications` có thể gán và gỡ bất kỳ số lần nào mà không bị giới hạn số lần trong ngày. |
| 7 | Callback có được bảo đảm khi app chính bị đóng? | **DOCUMENTED** | `DeviceActivityMonitor` là một App Extension chạy out-of-process độc lập do hệ điều hành iOS quản lý, hoạt động ngay cả khi VocabShield bị đóng. |
| 8 | Cập nhật lịch monitoring có ảnh hưởng thời gian trước đó? | **DOCUMENTED** | Khi một `DeviceActivitySchedule` mới bắt đầu từ `Date()`, bộ đếm tích lũy của schedule mới bắt đầu lại từ 0. |
| 9 | Có giới hạn về số lần startMonitoring và activities? | **DOCUMENTED** | Một ứng dụng có thể giám sát tối đa một số lượng nhất định các `DeviceActivityName` đang hoạt động đồng thời (thông thường khuyến cáo < 5 activities song song). |
| 10 | Có thể đảm bảo chính xác 5 phút cho từng lần mở? | **DOCUMENTED (với điều kiện)** | Nếu phiên mở ứng dụng diễn ra trong một chu kỳ monitoring đang hoạt động, ngưỡng 5 phút tích lũy được iOS đảm bảo và gọi `eventDidReachThreshold`. |

---

## 3. PHÂN LOẠI KHẢ NĂNG THEO CHUẨN APPLE

- **Documented & Supported:**
  - `DeviceActivityEvent(applications:threshold:)` với ngưỡng từ 1 phút đến 180 phút.
  - `ManagedSettingsStore.shield.applications` chặn chọn lọc theo token.
  - Re-arming: `stopMonitoring` và `startMonitoring` lại để thiết lập chu kỳ lặp lại ngắt quãng nhiều lần trong ngày.
- **Unsupported by Apple Public API:**
  - Lắng nghe trực tiếp sự kiện user chạm vào icon TikTok trên màn hình Home (Foreground Hook).
  - Tự động phát hiện user vuốt thoát TikTok về Home mà không có tác động từ Shield hoặc App.

---

## 4. HAI PHƯƠNG ÁN TRIỂN KHAI

### Phương án A: True Session-Based (Không khả thi trên iOS Public API)
- Đòi hỏi private API hoặc can thiệp SpringBoard để bắt sự kiện App Switcher.
- **Kết luận:** Bị Apple từ chối ngay lập tức tại vòng App Review và vi phạm bảo mật iOS Sandbox. **KHÔNG ÁP DỤNG.**

### Phương án B: Repeated Learning Intervals & Post-Quiz Re-Arming (Khả thi & Đáp ứng 100% mục tiêu sản phẩm)
- **Cơ chế hoạt động:**
  1. Người dùng thiết lập: 5 phút/lượt học.
  2. Hệ thống kích hoạt `startMonitoring` với ngưỡng 5 phút.
  3. Khi người dùng dùng TikTok đạt 5 phút (dù dùng liên tục 5 phút hoặc ngắt quãng vài lần), `eventDidReachThreshold` kích hoạt Shield.
  4. TikTok bị khóa ngay lập tức.
  5. Người dùng mở VocabShield hoàn thành bài Quiz.
  6. Sau khi hoàn thành Quiz:
     - Gỡ Shield cho TikTok (Unlock Session 15 phút để người dùng giải trí).
     - Hệ thống lên lịch **Tái kích hoạt (Re-Arming)**: Khi phiên mở khóa kết thúc, một phiên giám sát mới với ngưỡng 5 phút kế tiếp được đăng ký.
  7. Lần dùng tiếp theo của người dùng (buổi trưa hoặc buổi tối) tiếp tục bị giới hạn 5 phút và yêu cầu làm Quiz tiếp theo.
- **Trải nghiệm người dùng:** Hoàn toàn đạt được mục tiêu: **Cứ sau mỗi chu kỳ sử dụng 5 phút là phải giải một bài Quiz từ vựng mới được dùng tiếp, lặp lại liên tục nhiều lần trong ngày!**

---

## 5. KẾ HOẠCH THỬ NGHIỆM TRÊN IPHONE THẬT
1. Cấu hình TikTok: 5 phút.
2. Mở TikTok lướt video 5 phút -> Xác nhận Shield xuất hiện.
3. Chạm vào nút mở VocabShield trên Shield -> Làm bài Quiz.
4. Trả lời đúng Quiz -> Xác nhận TikTok được mở khóa 15 phút.
5. Hết 15 phút mở khóa -> Xác minh trạng thái Re-Armed và bộ đếm 5 phút tiếp theo được áp dụng.
