# Lộ trình: lên Play Store / App Store và kéo người dùng

Cập nhật: 12/2026. Trạng thái hiện tại: feed tự động (MoMo, VPBank, SkyJoy → GitHub Pages), app Flutter có
lọc theo quán + ví/thẻ, thêm deal bằng cách dán, push FCM trên Android. Chưa có: khoá release, icon riêng,
push iOS (APNs), trang chính sách quyền riêng tư, analytics/crash report.

**Định vị:** *"Trước khi gọi đồ uống, mở Săn Deal: biết ngay hôm nay ví/thẻ nào của bạn rẻ nhất."*
Người dùng không cần tự lùng MoMo, app ngân hàng, fanpage nữa: deal hời tự đến, chỉ những deal họ dùng được.

**Vòng lặp chính:** push deal hời → mở app → copy mã / mở nguồn → dùng → lưu / chia sẻ cho bạn bè → bạn bè cài app.
Mọi tính năng bên dưới đều phải làm vòng này nhanh hơn hoặc rộng hơn.

---

## Giai đoạn 0 — Sẵn sàng lên store (tuần 1–3)

Đường găng là **14 ngày test kín của Google Play**: tài khoản Play *cá nhân* tạo sau 13/11/2023 phải có
**≥ 12 người test tham gia liên tục 14 ngày** trước khi được xin phát hành chính thức. Làm việc này ngay ngày đầu,
mọi việc khác chạy song song.

### Tài khoản và khoá (bạn làm)

- [ ] **Tạo khoá release** — `~/.sandeal/` hiện chưa có, repo chỉ có secret `FCM_SERVICE_ACCOUNT`.
      Chạy lại `bash scripts/setup-release-signing.sh .sandeal "San Deal" ducky94tb/san-deal-ca-phe` và sao lưu thư mục.
- [ ] **Google Play Console** (25 USD, tài khoản cá nhân, xác minh danh tính).
      Khi tạo app chọn **dùng khoá ký của mình** (*Use your own app signing key*, xuất `release.jks` bằng PEPK)
      để APK trên GitHub và bản Play là **cùng một chữ ký**: người dùng chuyển qua lại không phải gỡ app.
- [ ] **Apple Developer Program** (99 USD/năm). Tạo App ID `vn.sandeal.sandeal` bật Push, **APNs Auth Key** → tải lên Firebase.
- [ ] **Mời 12+ người test** (bạn bè, đồng nghiệp, nhóm Facebook) vào Google Group → track *Closed testing*.
      Nhờ họ mở app vài lần trong 14 ngày; Google xét cả việc người test có dùng thật không.

### Trong app (code)

- [x] **Icon + tên** riêng, không dùng logo/tên Highlands, Phúc Long… (Play "Impersonation", Apple 5.2).
      Tên gợi ý: "Săn Deal – Voucher cà phê, trà sữa".
- [x] **Màn chào lần đầu**: chọn quán theo dõi + ví/thẻ đang có + bật thông báo. Không có bước này,
      push không nhắm đúng người và người dùng mới không hiểu app làm gì.
- [x] **Firebase Crashlytics + Analytics** tối thiểu (không thu thông tin cá nhân). Đo: mở app, copy mã, mở nguồn, bật push.
      Mặc định tắt, người dùng bật ở màn chào. **Bạn làm**: Firebase Console → liên kết Google Analytics, mở trang Crashlytics một lần.
- [x] **Push iOS**: `aps-environment` = `production` cho bản Release (`RunnerRelease.entitlements`). Còn: thử trên máy thật qua TestFlight.
- [x] iOS: chỉ hỗ trợ iPhone ở bản đầu (đỡ phải làm ảnh chụp iPad), khai báo `ITSAppUsesNonExemptEncryption = NO`.
- [x] Android: target API 36 (Flutter 3.47 đã mặc định 36 — Google bắt buộc từ 31/8/2026).
- [x] Màn **Giới thiệu**: "Ứng dụng tổng hợp ưu đãi công khai, không liên kết với các thương hiệu", link chính sách, nút góp ý.

### Hạ tầng phát hành

- [x] **Trang chính sách quyền riêng tư** (`site/privacy.html`) trên GitHub Pages (bắt buộc cả hai store). Nội dung thật: app không có tài khoản,
      lưu cài đặt trên máy, gửi token FCM + topic cho Firebase, Crashlytics/Analytics nếu bật.
- [ ] **Data safety** (Play) và **App Privacy** (Apple): câu trả lời soạn sẵn trong `docs/store/listing.md`, bạn điền: *Device or other IDs* cho thông báo, *Crash/Usage data*.
- [x] Workflow release: thêm `flutter build appbundle` và tự đẩy lên track *internal* của Play
      (service account Play Console + action upload). iOS bản đầu archive bằng Xcode, sau tự động bằng fastlane.
- [x] **Store listing** tiếng Việt (`docs/store/listing.md`, feature graphic); còn ảnh chụp: 4–6 ảnh chụp có chú thích ("Chỉ báo deal bạn dùng được", "Mua 1 tặng 1 hôm nay"…),
      mô tả nêu ví/thẻ hỗ trợ. Từ khoá: *voucher, mã giảm giá, khuyến mãi, cà phê, trà sữa, mua 1 tặng 1*.
      **Không** nhét tên thương hiệu vào ô keywords của App Store.

### Rủi ro xét duyệt và cách giảm

| Rủi ro | Giảm thiểu |
|---|---|
| Apple 4.2 "chức năng tối thiểu" (chỉ là danh sách link) | Lọc theo ví/thẻ, push nhắm đúng, lưu deal, nhắc hết hạn, widget — app làm việc thay người dùng, không chỉ hiển thị web. |
| Apple 5.2.2 / Play IP: hiển thị nội dung bên thứ ba | Chỉ tóm tắt (loại deal, mức giảm, mã, HSD) + nút mở trang gốc; không chép nguyên bài, không dùng ảnh/logo của họ. |
| Bị gỡ khi thương hiệu khiếu nại | Mô tả "không liên kết"; có email liên hệ; gỡ nhanh khi được yêu cầu. |
| Pháp lý Việt Nam: Luật Thương mại điện tử + Nghị định 248/2026 (hiệu lực 1/7/2026) | Tổng hợp thông tin miễn phí, không giao dịch: rủi ro thấp. **Trước khi** nhận tiền từ quán, affiliate, hay cho quán tự đăng khuyến mãi: kiểm tra nghĩa vụ đăng ký/thông báo với Bộ Công Thương (online.gov.vn). |

**Xong giai đoạn 0 khi:** bản Android ở Production, bản iOS ở App Store, push chạy trên cả hai, crash-free > 99%.

---

## Giai đoạn 1 — Ra mắt: đủ nhiều deal và dễ lan truyền (tuần 4–8)

Người dùng ở lại khi **lần nào mở cũng có deal mới cho mình**. Highlands + 2 quán là quá ít để giữ chân.

1. ✅ **Thêm quán**: Katinat, The Coffee House, Starbucks, Phê La, Trung Nguyên E-Coffee,
   Gong Cha, TocoToco, Mixue, Bobapop, Passio (thay Ông Bầu: "ông bầu" là từ thông dụng, nhận nhầm nhiều).
2. ✅ **Thêm nguồn**: Techcombank, ACB, VNPAY. ZaloPay/ShopeePay gần như không đăng ưu đãi theo quán trên web;
   VIB, Sacombank, TPBank không đọc được (xem README). Ưu đãi trong app ví vẫn cần người dùng tự dán, hoặc làm tính năng
   "người dùng gửi deal" (giai đoạn 2) sớm hơn.
3. **Màn "Hôm nay"**: một thẻ lớn "deal tốt nhất bạn dùng được hôm nay" theo ví/thẻ đã chọn, dưới là danh sách.
4. **Chia sẻ deal**: ảnh thẻ deal + link → mở thẳng deal trong app (App Links / Universal Links, file `.well-known` trên Pages).
   Chưa cài app thì link mở trang web của deal (mục 5) có nút tải app. Đây là kênh lan truyền miễn phí qua Zalo/Messenger.
5. **Trang web deal cho SEO**: scraper sinh thêm trang HTML tĩnh cho mỗi quán và mỗi deal ("Mã giảm giá Highlands tháng 12")
   cùng lúc với `deals.json`. Người tìm trên Google → trang web → cài app. Nên mua tên miền riêng (vd. `sandeal.vn`) để
   link đẹp và không phụ thuộc `github.io`.
6. **Theo dõi nguồn hỏng**: nguồn nào trả 0 deal 24 giờ liền → workflow báo lỗi (issue GitHub / email) để sửa trong ngày.

**Kênh kéo người dùng giai đoạn này** (không tốn tiền):
- Bài ra mắt trên Voz, Tinhte, Threads, Reddit r/VietNam; nhóm Facebook săn sale, review đồ uống, sinh viên.
- **"Deal đồ uống tuần này"** mỗi thứ Hai: script sinh ảnh tổng hợp từ feed → đăng Facebook Page, Threads, TikTok (ảnh trượt).
  Nội dung lặp lại đều đặn, chi phí gần 0 vì dữ liệu có sẵn.
- Xin bạn bè đã test đánh giá 5 sao + nhận xét thật trong tuần đầu.

---

## Giai đoạn 2 — Giữ chân: cộng đồng và thói quen (tuần 8–16)

1. ✅ **Lưu deal + nhắc trước hạn** (thông báo cục bộ 9 giờ sáng ngày trước HSD). Không cần server.
2. ✅ **Widget màn hình chính** (Android + iOS): deal tốt nhất hôm nay. Nhắc người dùng mỗi lần mở điện thoại.
3. ✅ **"Tôi đã dùng" + bộ đếm tiết kiệm**: "Tháng này bạn tiết kiệm 185.000đ". Ảnh tổng kết tháng để chia sẻ.
4. ✅ **Báo "còn dùng được / hết mã"** ngay trên deal → deal tự xuống hạng khi nhiều người báo hết.
5. ✅ **Người dùng gửi deal cho mọi người**: mở rộng tính năng "Thêm deal" hiện có thành gửi lên chung, qua hàng duyệt.
   Đây là thứ tạo hiệu ứng mạng: càng đông người, càng nhiều deal app không tự cào được (app Highlands, ShopeeFood, GrabFood).
   Cần backend nhỏ: Firestore + đăng nhập ẩn danh + App Check, gói miễn phí đủ cho vài nghìn người.
   Nếu sau này có đăng nhập Google/Facebook thì iOS bắt buộc có **Sign in with Apple**, và phải có nút xoá tài khoản.
6. **Deal gần tôi** (tuỳ chọn): danh sách cửa hàng + vị trí, chỉ xin quyền vị trí khi người dùng bấm.

---

## Giai đoạn 3 — Mở rộng và nguồn thu (tháng 4 trở đi)

- **Ngành mới**: đồ ăn nhanh, bánh mì, xem phim — cùng bộ đọc deal, chỉ thêm `Brand`.
- **Affiliate có ghi rõ**: khi deal yêu cầu ví/thẻ người dùng chưa có, gợi ý "Mở thẻ/ví để dùng deal này" bằng link
  affiliate (AccessTrade, Ecomobi…). Đúng ngữ cảnh, không làm phiền.
- **Quán nhỏ đăng deal có trả phí**, gắn nhãn "Tài trợ". Cần hoàn tất nghĩa vụ pháp lý ở giai đoạn 0 trước.
- Không đặt quảng cáo banner/toàn màn hình: làm hỏng trải nghiệm "mở ra là thấy deal".

---

## Chỉ số theo dõi

| Chỉ số | Mục tiêu 3 tháng đầu (gợi ý) |
|---|---|
| Lượt cài | 1.000 |
| Tỉ lệ bật thông báo | ≥ 60% |
| Giữ chân ngày 7 / ngày 30 | ≥ 25% / ≥ 12% |
| Người dùng tuần có copy mã hoặc mở nguồn | ≥ 40% người dùng tuần |
| Số quán có deal còn hạn | ≥ 8 |
| Crash-free users | ≥ 99,5% |

**Chỉ số chính (north star):** số lần *dùng deal* mỗi tuần (copy mã hoặc mở nguồn). Tăng chỉ số này thì mọi thứ khác tăng theo.

## Thứ tự làm tiếp theo

1. Tạo lại khoá release → đẩy `v1.0.0` lên GitHub (bản cho bạn bè cài thử ngay).
2. Mở tài khoản Play + mời 12 người test (đồng hồ 14 ngày bắt đầu).
3. Icon, màn chào, Crashlytics/Analytics, trang chính sách → build AAB lên closed testing.
4. Tài khoản Apple, APNs, TestFlight → nộp App Store.
5. Trong 14 ngày chờ: thêm quán + nguồn (giai đoạn 1, mục 1–2) để ngày ra mắt đã có nhiều deal.
