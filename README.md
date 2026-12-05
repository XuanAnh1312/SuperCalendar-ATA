<div align="center">

<img src="design/logo.jpg" alt="SuperCalendar logo" width="120"
     style="border-radius: 30px;">

# SuperCalendar

**Lịch trình của bạn bắt đầu từ màn hình khóa — không cần mở app.**

A Flutter productivity app that puts your schedule and to-dos where you look first.

Flutter · Dart · Kotlin (Android Native) · SQLite

</div>

---

## Vấn đề mà chúng tôi thấy

Chúng tôi quan sát một vòng những người dùng năng suất phổ biến nhất—sinh viên, nhân viên văn phòng, người tự làm việc độc lập—và thấy một chuỗi bất tiện lặp đi lặp lại:

> **Bạn muốn biết "hôm nay còn gì?"—mà nó phải tốn 4 lần chạm.**

- **Google Calendar** giỏi lưu lịch, nhưng mỗi lần xem là: mở khóa → tìm icon → mở app → chờ tải → nhìn. Mỗi ngày lặp lại chục lần. Notification của nó chỉ báo, không cho *làm* gì.
- **Notion** mạnh về ghi chú và hệ thống, nhưng không phải app native; thao tác nhỏ nào cũng phải vào app, đợi workspace load, rồi mới tick được một task.
- **Các app to-do** như Todoist, TickTick giải quyết danh sách việc, nhưng lịch và ghi chú lại nằm ở app khác. Dữ liệu phân tán, người dùng phải tự "ghép" lại trong đầu.
- Và không ứng dụng nào trong số đó cho phép **tick một to-do hoặc thêm việc mới ngay trên màn hình khóa**—nơi mọi người nhìn điện thoại nhiều nhất trong ngày.

Insight rút ra:

> Con người không cần một app nhiều tính năng. Con người cần **thông tin đúng nơi mình nhìn, và thao tác càng ít bước càng tốt.**

Đó là lý do SuperCalendar tồn tại.

---

## Giải pháp

SuperCalendar gộp bốn nhu cầu—lịch, to-do, ghi chú, nhắc nhở—vào một ứng dụng native, với một nguyên tắc xuyên suốt:

<div align="center">

**PLAN → DO → PERSONALIZE → SEE IT FIRST**

</div>

| | Google Calendar | Notion | SuperCalendar |
|---|:---:|:---:|:---:|
| Xem lịch trên màn hình khóa | ✗ | ✗ | ✓ |
| Tick to-do / thêm việc trên màn hình khóa | ✗ | ✗ | ✓ |
| Sửa quick note từ khay thông báo | ✗ | ✗ | ✓ |
| Lịch + To-do + Ghi chú chung một database | ✗ | ✗ | ✓ |
| Hoạt động hoàn toàn offline | ✓ | ✗ | ✓ |

---

## Điểm nhấn: Lock Screen

Đây là tính năng đặc trưng, cũng là phần khó kỹ thuật nhất của dự án.

Android không cho phép ứng dụng bên thứ ba đặt widget tùy ý lên màn hình khóa. SuperCalendar giải quyết bằng cách kết hợp hai cơ chế native:

1. **Ongoing notification** — một notification ghim, hiển thị ngay trên màn hình khóa, chứa hai khối:
   - **Schedule**: lịch trình sắp tới, chỉ xem (privacy: không bộc lộ chi tiết nếu bạn bật *Hide details*).
   - **To-do**: tick hoàn thành, hoặc **+ Add Task** nhanh mà không cần mở app.
2. **Activity `showWhenLocked`** — khi bạn chạm vào sự kiện, một Activity được phép hiển thị trên màn hình khóa. Nội dung nhạy cảm vẫn được bảo vệ: việc mở khóa dựa hoàn toàn vào cơ chế PIN/vân tay của Android, app không bao giờ thu thập mật khẩu.

<div align="center">
  <img src="design/Lock screen.png" width="270" alt="Lock Screen" />
  <img src="design/Home dashboard.png" width="270" alt="Home dashboard" />
  <img src="design/Calendar month view.png" width="270" alt="Calendar" />
</div>

Mọi thao tác trên Lock Screen ghi thẳng vào **một database duy nhất** với app chính. Tick một to-do trên màn hình khóa, mở app lên là thấy gạch ngang ở Home, To-do List và Calendar. Không sync, không chờ đợi.

Ngoài ra, bạn còn có thể **sửa Quick Note ngay trong khay thông báo** bằng RemoteInput—gõ vài chữ, nhấn Save, xong. Sửa ở đâu, nội dung xuất hiện ở tất cả các nơi (Home widget, Lock Screen).

---

## Tính năng

### 📅 Lịch & Kế hoạch (Plan)
- Month View / Week View, số tuần ISO, tuần bắt đầu Thứ Hai hoặc Chủ Nhật
- Sự kiện với nhắc trước, lặp theo RRULE, guests, địa điểm
- **Goal** tuần/tháng ("12 workouts/tháng") với tiến độ và trạng thái Completed/Missed
- **Habit** (Rule tách bạch với Occurrence): Done/Skip từng ngày, streak
- Tích hợp đọc lịch hệ thống Android (chỉ đọc, có biểu tượng nguồn)

### ✅ To-do (Do)
- Quick Add: gõ → Enter → task nằm đầu danh sách, ô nhập vẫn focus
- Bộ lọc All/Today/Upcoming, kéo thả sắp xếp, subtask, tag, lặp Weekdays
- Notification có nút **Done / Snooze** thao tác trực tiếp

### 📝 Ghi chú
- Notes với ghim, màu
- **Quick Note** (500 ký tự) dùng chung một nguồn dữ liệu: sửa được từ Home, Lock Screen, khay thông báo

### 🎨 Cá nhân hóa (Personalize)
- Theme pastel, Light/Dark/System, màu nhấn
- **Edit Your Screen**: kéo thả, resize, ẩn/hiện widget; chỉnh cả Home lẫn Lock Screen
- 3 Widget Template miễn phí; VIP mở khoá **Template Studio** (tự thiết kế template của riêng bạn)
- VIP & Mock Payment: luồng mua giả lập để kiểm chứng business logic

---

## Kiến trúc & Công nghệ

```
Flutter Application
├── UI / Business Logic / State
└── Local Data Access — DocumentStore (SQLite)
      └── một nguồn dữ liệu duy nhất cho App, Lock Screen, Notification

Android Native (Kotlin)
├── System Calendar — đọc lịch thiết bị
├── Notification + RemoteInput — Lock Screen actions
└── BootReceiver — đặt lại reminder sau khi khởi động máy
```

- **Flutter / Dart** cho toàn bộ app
- **Kotlin** chỉ khi cần chạm vào Android OS (Lock Screen, notification, boot)
- **SQLite** cục bộ, transaction—an toàn khi app bị buộc dừng giữa chừng
- Kiến trúc feature-first: `features/<tên>/data · domain · presentation`
- Không cần backend, không cần tài khoản, không cần mạng

---

## Chạy thử

Yêu cầu: Flutter SDK (Dart `^3.13.4`), Android 8.0+ (API 26+)

```bash
flutter pub get     # cài dependencies
flutter run         # chạy trên thiết bị / emulator
flutter analyze     # lint
flutter build apk --release
```

Lần đầu mở app sẽ có Onboarding; bạn có thể bật **dữ liệu mẫu** để xem ngay Lock Screen, Calendar, Habit hoạt động thế nào.

---

## Lộ trình

| Giai đoạn | Nội dung |
|---|---|
| ✅ Prototype v1.0 | Calendar, To-do, Notes, Lock Screen, Notification, Theme, VIP giả lập |
| 🔜 Tiếp theo | iOS, Cloud Sync, tài khoản thật |
| 🌱 Tương lai | **Template Marketplace**: VIP tự tạo, đăng bán template; thanh toán thật |

---

## Đóng góp & Giấy phép

Đây là đồ án Prototype phục vụ học tập/nghiên cứu. Mọi góp ý về UX, đặc biệt trải nghiệm Lock Screen trên các dòng máy khác nhau (Samsung, Xiaomi, Pixel...), đều rất quý.

---

<div align="center">

**SuperCalendar** — *See it first. Do it faster.*

</div>
