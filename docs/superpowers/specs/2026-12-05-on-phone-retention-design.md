# Giữ chân trên máy: lưu deal, tiết kiệm, widget

Ngày: 05/12/2026. Thuộc giai đoạn 2 của `docs/ROADMAP.md`, mục 1–3 (nhóm không cần server).

## Vì sao

Người dùng chỉ quay lại app khi có lý do, kể cả những hôm không có push. Ba tính năng này tạo lý do đó mà không cần backend:

- **Lưu deal + nhắc trước hạn**: deal thấy hôm nay, dùng tuần sau, không quên.
- **"Tôi đã dùng" + bộ đếm tiết kiệm**: thấy app đáng giữ ("Tháng này bạn tiết kiệm 185.000đ"), và ảnh tổng kết tháng là thứ người ta muốn khoe.
- **Widget**: deal tốt nhất hôm nay hiện mỗi lần mở khoá máy, không cần mở app.

Chúng cũng giúp qua Apple 4.2 ("chức năng tối thiểu"): app làm việc thay người dùng, không chỉ hiện link.

## Mục tiêu

1. Lưu / bỏ lưu một deal từ màn chi tiết; danh sách "Đã lưu" giữ được cả khi deal đã rơi khỏi feed.
2. Thông báo trên máy lúc 9:00 ngày trước ngày hết hạn của mỗi deal đã lưu có ngày hết hạn.
3. Bấm "Tôi đã dùng" → nhập số tiền tiết kiệm (điền sẵn, sửa được) → cộng vào tổng tháng.
4. Màn "Tiết kiệm": tổng tháng, số lần dùng, danh sách, xem tháng trước, chia sẻ ảnh tổng kết.
5. Widget Android và iOS (cỡ nhỏ và vừa) hiện deal tốt nhất bạn dùng được, tự cập nhật vài giờ một lần kể cả khi không mở app.

## Không làm (lần này)

- Đồng bộ giữa các máy, tài khoản, sao lưu lên mạng.
- Xác minh số tiền tiết kiệm (người dùng tự khai).
- Widget màn hình khoá, Live Activities, cấu hình riêng cho từng widget (chọn quán cho widget).
- Nhắc cho deal chưa lưu, nhắc nhiều lần cho cùng một deal.

## Phản mục tiêu (làm thế này là hỏng, dù chạy đúng)

- Thông báo làm phiền: mỗi deal đã lưu tối đa **một** lần nhắc, tắt được trong Cài đặt.
- Con số tiết kiệm phồng lên trông như sự thật: luôn ghi "ước tính", người dùng thấy và sửa số trước khi lưu.
- Widget hiện deal người dùng không dùng được (sai quán, sai ví/thẻ, đã hết hạn).
- Làm chậm lúc mở app hoặc làm hỏng luồng hiện có (push, thêm deal tay, lọc).

## Ràng buộc

- Không backend, không tài khoản. Mọi dữ liệu nằm trên máy (SharedPreferences như hiện tại).
- Không gửi số tiền hay danh sách deal của người dùng lên analytics; chỉ sự kiện `deal_save`, `deal_used` với `brand`, `deal_type`, `deal_source` (giống `deal_open`).
- iOS: widget cần **App Group** `group.vn.sandeal.sandeal` cho Runner và extension. Chạy được trên simulator ngay; trên máy thật cần tài khoản Apple Developer (chưa có). Mục tiêu iOS 15 giữ nguyên; widget dùng WidgetKit (iOS 14+).
- Android: không xin quyền báo thức chính xác (`SCHEDULE_EXACT_ALARM`); nhắc lệch vài phút là chấp nhận được.
- Nguồn feed duy nhất là `deals.json` trên GitHub Pages (`dealsUrl`).

## Các cách đã cân nhắc

**Lưu deal.** (a) Chỉ lưu id, tra trong feed: mất deal khi scraper xoá khỏi feed sau khi hết hạn. (b) **Chép nguyên deal** vào máy như "deal tự thêm". → Chọn (b).

**Số tiền tiết kiệm** (bạn chọn). (a) **Hỏi số tiền, điền sẵn**: deal nào cũng tính được, số sát thật. (b) Chỉ đếm deal có số tiền: một chạm, nhưng bỏ qua mua 1 tặng 1, loại phổ biến nhất. → Chọn (a).

**Widget cập nhật thế nào** (tôi chọn, bạn đồng ý).
(a) App ghi sẵn deal tốt nhất mỗi lần tải feed: đơn giản nhưng cũ dần đúng lúc người dùng không mở app.
(b) **Widget tự tải `deals.json`** vài giờ một lần, lọc theo quán + ví/thẻ app đã lưu, lấy deal đầu tiên còn hạn. Scraper sắp sẵn feed theo đúng thứ tự app dùng và ghi sẵn dòng tiêu đề, nên phần native chỉ lọc + lấy deal đầu.
(c) Chạy Dart ngầm (workmanager): được trên Android, iOS chạy ngầm thất thường.
→ Chọn (b), cộng thêm (a) như dự phòng: app vẫn ghi deal tốt nhất mỗi lần tải feed, để widget có nội dung ngay cả trước lần tự tải đầu tiên hoặc khi mất mạng.

## Thiết kế

### Dữ liệu (deal_core)

- `Brand` thêm `typicalPrice` (VND, giá một ly phổ biến, để điền sẵn). Giá do tôi ước, sửa dễ trong `brands.dart`:
  Highlands 45k, Phúc Long 55k, Cộng 45k, Katinat 50k, The Coffee House 50k, Starbucks 90k, Phê La 55k,
  Trung Nguyên E-Coffee 45k, Gong Cha 55k, ToCoToCo 40k, Mixue 25k, Bobapop 40k, Passio 40k.
- Hàm `estimatedSaving(Deal)` → `int?`:
  `amountOff` → số tiền giảm; `percentOff` → `maxDiscount`, không có trần thì `typicalPrice × percent / 100`;
  `bogo`, `freeItem` → `typicalPrice`; `freeship`, `other` → `null` (ô để trống, người dùng tự nhập).
- `Deal.toJson` ghi thêm trường `headline` (= `dealHeadline(d)`), `fromJson` bỏ qua. Để widget native không phải viết lại cách đặt tiêu đề.
- Scraper: deal trong `deals.json` được **sắp theo `compareDeals`** (ngưỡng mặc định 20k) trước khi ghi.

### Trạng thái app (`state.dart`)

- `saved.v1`: danh sách `{deal: <Deal json>, savedAt}`. `isSaved(id)`, `toggleSaved(deal)`. Khi lưu lại một deal đã có trong feed, bản chép được làm mới mỗi lần tải feed (giữ thông tin mới nhất).
- `used.v1`: danh sách `UsedDeal {id (ngẫu nhiên), dealId, brandId, title, amountVnd, usedAt}`. Một deal dùng được nhiều lần (mua 1 tặng 1 mỗi ngày): mỗi lần bấm là một mục. `addUsed`, `removeUsed`.
- `savingsFor(year, month)` → tổng và danh sách mục của tháng (theo giờ máy).
- `byId` tìm cả trong deal đã lưu (để thông báo nhắc mở được deal đã rơi khỏi feed).
- `Settings` thêm `remindSaved` (mặc định bật).

### Nhắc trước hạn

- Gói `flutter_local_notifications` + `timezone` + `flutter_timezone`. Bọc trong `ReminderService` có bản giả cho test.
- Giờ nhắc: 9:00 giờ máy, ngày `validTo − 1`. Nếu thời điểm đó đã qua lúc lưu → không nhắc.
- Mã thông báo = băm ổn định của `dealId` (31 bit). Bỏ lưu → huỷ nhắc.
- Mỗi lần mở app: huỷ hết nhắc của app rồi đặt lại từ danh sách đã lưu (đúng sau khi đổi múi giờ, khởi động lại máy, đổi cài đặt). Android cần receiver khởi động lại máy của plugin.
- Nội dung: "Mai hết hạn: Mua 1 tặng 1 – Highlands", bấm vào mở màn chi tiết deal (cùng đường mở deal như push).
- Quyền: Android 13+ / iOS hỏi quyền thông báo lần đầu lưu deal nếu chưa có (người tắt push ở màn chào vẫn có thể muốn nhắc).
- Kênh Android riêng "Nhắc deal đã lưu" (không dùng kênh "Deal hời").

### Giao diện

- **Thanh điều hướng dưới** (`NavigationBar`): **Deal** | **Đã lưu** | **Tiết kiệm**. Nút "Thêm deal" chỉ ở tab Deal; nút Cài đặt giữ trên AppBar tab Deal.
- **Màn chi tiết**: nút lưu (biểu tượng bookmark) trên AppBar; nút "Tôi đã dùng" dưới nút "Xem thể lệ"; nếu đã dùng: "Đã dùng 2 lần".
- **Thẻ deal**: biểu tượng bookmark nhỏ khi deal đã lưu.
- **Hộp "Tôi đã dùng"**: ô số tiền (VND, điền sẵn theo `estimatedSaving`, ghi chú "ước tính, sửa nếu khác"), nút Lưu. Sau khi lưu: SnackBar "Đã cộng 45.000đ" + Hoàn tác.
- **Tab Đã lưu**: deal còn hạn trước (hết hạn sớm nhất lên đầu), deal hết hạn xuống cuối, mờ. Trống: "Bấm biểu tượng lưu trên deal để giữ lại và được nhắc trước hạn."
- **Tab Tiết kiệm**: chọn tháng (‹ Tháng 12/2026 ›), số lớn "185.000đ", "7 lần dùng deal", danh sách mục (vuốt để xoá), nút "Chia sẻ". Ảnh chia sẻ: thẻ vẽ bằng Flutter, chụp bằng `RepaintBoundary` → PNG → `share_plus`, kèm chữ "Tháng 12 mình tiết kiệm 185.000đ nhờ Săn Deal" + `siteUrl`.
- **Cài đặt**: công tắc "Nhắc deal đã lưu sắp hết hạn".

### Widget

- Gói `home_widget` để app ghi dữ liệu dùng chung và yêu cầu vẽ lại widget.
- App ghi (mỗi lần đổi cài đặt và mỗi lần tải feed): `feedUrl`, `brands`, `payments`, `onlyUsable`, và `fallback` (deal tốt nhất app vừa tính, cùng dạng với lựa chọn native).
- **Chọn deal (native, giống hệt bản Dart tham chiếu `pickWidgetDeal`)**: duyệt deal theo thứ tự trong feed, lấy deal đầu tiên mà: quán nằm trong `brands`; (`onlyUsable` tắt, hoặc deal không đòi ví/thẻ, hoặc có ví/thẻ trùng `payments`); còn hạn (`validTo` ≥ hôm nay, hoặc không có `validTo` và `publishedAt` / `firstSeenAt` trong 60 ngày, như `statusOf`); đã bắt đầu (`validFrom` ≤ hôm nay hoặc trống). Deal tự thêm không lên widget.
- **Android**: `AppWidgetProvider` (Kotlin) + layout XML. `WorkManager` chạy mỗi 3 giờ khi có mạng: tải feed, chọn, lưu, vẽ lại. Lỗi mạng → giữ nội dung cũ.
- **iOS**: Widget Extension `DealWidget` (Swift, WidgetKit), cỡ small + medium. `TimelineProvider` tải feed bằng `URLSession`, chọn, trả entry với `.after(now + 3h)`. Lỗi → dùng `fallback`.
- **Nội dung**: dải màu quán, tên quán, tiêu đề lớn (`headline`), tên deal 2 dòng (cỡ vừa), "HSD 31/12". Không có deal: "Chưa có deal hợp với bạn". Bấm → mở app tới deal (`sandeal://deal/<id>`) hoặc danh sách nếu không có.
- Thêm App Group vào Runner và extension; target extension tạo trong `Runner.xcodeproj` (bằng Xcode hoặc gem `xcodeproj`), ký tự động như Runner.

### Kiểm thử

- deal_core: `estimatedSaving` cho mọi loại deal, `typicalPrice` có cho mọi quán, `headline` trong JSON, `pickWidgetDeal`.
- scraper: feed ghi ra đã sắp xếp.
- app: lưu/bỏ lưu bền qua khởi động lại, deal đã lưu còn khi rơi khỏi feed, đặt/huỷ nhắc qua `ReminderService` giả (giờ đúng, bỏ qua khi đã qua), tổng tháng, hộp "Tôi đã dùng" điền sẵn, thanh điều hướng.
- Native: chạy thật trên iOS simulator và Android emulator: thêm widget, thấy deal đúng bộ lọc, bấm mở đúng deal, nhắc hiện đúng (đặt giờ máy).

## Để người làm tự quyết

- Tên file, cách chia widget/screen trong `lib/`.
- Biểu tượng, màu, khoảng cách (theo giao diện Material 3 hiện có).
- Cách tạo target iOS (Xcode hay script), miễn là build CI (`flutter build ios --no-codesign`) vẫn chạy.
- Thứ tự làm: 1 → 2 → 3, mỗi phần commit riêng được.

## Các quyết định tôi tự đưa ra (bạn kiểm tra)

- Giá một ly tham khảo từng quán (danh sách trên).
- Giờ nhắc 9:00, chỉ một lần, ngày trước hạn.
- Thanh điều hướng 3 tab thay cho màn một danh sách hiện tại.
- Widget cập nhật mỗi 3 giờ; dùng ngưỡng "hời" mặc định 20k khi sắp xếp, không theo ngưỡng riêng của từng người.
- Deal tự thêm không lên widget (người dùng tự biết rồi), nhưng lưu và "Tôi đã dùng" được.
