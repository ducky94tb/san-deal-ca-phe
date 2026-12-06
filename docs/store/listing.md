# Nội dung trang store

Dán vào Play Console (*Grow → Store presence → Main store listing*) và App Store Connect (*App Information*,
*Version → Promotional Text / Description / Keywords*). Giới hạn ký tự đã kiểm tra bằng `scripts/check_listing.py`.

Nguyên tắc: không dùng tên thương hiệu (Highlands, Phúc Long, MoMo…) trong **tên app, phụ đề, từ khoá**;
trong mô tả chỉ nhắc ở dạng liệt kê nguồn, kèm câu "không liên kết".

## Chung

| Mục | Giá trị |
|---|---|
| Tên app (Play title ≤ 30, App Store name ≤ 30) | `Săn Deal: Cà phê, trà sữa hời` |
| Play – Mô tả ngắn (≤ 80) | `Gom deal đồ uống từ ví, ngân hàng. Chỉ báo deal hời bạn dùng được.` |
| App Store – Phụ đề (≤ 30) | `Deal đồ uống từ ví và thẻ` |
| App Store – Từ khoá (≤ 100, phẩy không cách) | `voucher,mã giảm giá,khuyến mãi,ưu đãi,cà phê,trà sữa,mua 1 tặng 1,coupon,deal,ví điện tử,ngân hàng` |
| App Store – Promotional text (≤ 170) | `Mua 1 tặng 1, miễn phí đồ uống, giảm từ 20k: Săn Deal báo ngay khi có deal hời bạn dùng được với ví và thẻ của mình.` |
| Danh mục | Play: *Ăn uống* (Food & Drink). App Store: *Food & Drink*, phụ *Shopping*. |
| Website / Marketing URL | `https://ducky94tb.github.io/san-deal-ca-phe/` |
| Support URL | `https://ducky94tb.github.io/san-deal-ca-phe/support.html` |
| Privacy policy URL | `https://ducky94tb.github.io/san-deal-ca-phe/privacy.html` |
| Email liên hệ | Bắt buộc ở Play, hiển thị công khai: nên tạo một hộp thư riêng cho app thay vì dùng email cá nhân |
| Giá | Miễn phí, không mua trong app, không quảng cáo |
| Phân phối | Việt Nam (tránh nghĩa vụ "trader" của EU khi phát hành toàn cầu) |

## Mô tả đầy đủ (Play ≤ 4000, App Store ≤ 4000)

```
Săn Deal gom ưu đãi cà phê, trà sữa về một chỗ, để bạn không phải lùng từng ví điện tử, app ngân hàng hay fanpage.

CHỈ DEAL BẠN DÙNG ĐƯỢC
Chọn ví, thẻ bạn đang có. Deal cần ví hay thẻ khác sẽ được ẩn đi, và bạn chỉ nhận thông báo cho deal mình thật sự dùng được.

BÁO NGAY KHI HỜI
Mua 1 tặng 1, miễn phí đồ uống, giảm từ 20k (tuỳ chỉnh 20k / 35k / 45k). Deal giảm % được tính theo mức giảm tối đa.

ĐỌC SẴN THỂ LỆ
Mỗi deal ghi rõ loại ưu đãi, mức giảm, đơn tối thiểu, mã, hạn dùng và ví/thẻ áp dụng. Sao chép mã một chạm, mở trang gốc để xem thể lệ đầy đủ.

LƯU DEAL, NHẮC TRƯỚC HẠN
Lưu deal muốn dùng, app nhắc bạn lúc 9 giờ sáng ngày trước khi hết hạn.

ĐẾM TIỀN TIẾT KIỆM
Bấm "Tôi đã dùng" sau mỗi lần dùng deal, xem tháng này bạn tiết kiệm được bao nhiêu và chia sẻ ảnh tổng kết.

WIDGET MÀN HÌNH CHÍNH
Thêm widget "Deal hôm nay" để thấy deal tốt nhất bạn dùng được ngay khi mở điện thoại.

BÁO HẾT MÃ, CHIA SẺ DEAL
Bấm "Hết mã rồi" khi mã không còn dùng được, deal sẽ xuống cuối cho người khác đỡ mất công. Thấy deal hay ở nơi khác? Gửi cho mọi người, deal được kiểm tra trước khi đăng.

TỰ THÊM DEAL
Thấy deal trong app của quán hay ứng dụng giao đồ ăn? Dán nội dung vào Săn Deal, app tự đọc loại deal, số tiền, mã và hạn dùng.

CẬP NHẬT LIÊN TỤC
Danh sách được làm mới nhiều lần mỗi ngày từ các trang khuyến mãi công khai.

KHÔNG TÀI KHOẢN, KHÔNG QUẢNG CÁO
Không cần đăng ký. Cài đặt, deal đã lưu và số tiền tiết kiệm chỉ nằm trên điện thoại.

Lưu ý: Săn Deal là ứng dụng độc lập, tổng hợp các ưu đãi được đăng công khai; không bán voucher và không liên kết với các thương hiệu, ví điện tử hay ngân hàng được nhắc đến. Tên và nhãn hiệu thuộc về chủ sở hữu. Thể lệ có thể thay đổi, hãy kiểm tra ở trang gốc trước khi dùng.
```

## Ảnh

| Loại | Kích thước | Ghi chú |
|---|---|---|
| Icon Play | 512×512 PNG | `app/assets/icon/icon.png` thu nhỏ |
| Feature graphic (Play, bắt buộc) | 1024×500 | `docs/store/feature-graphic.png` (`scripts/make_icon.py` vẽ) |
| Ảnh chụp Play | 1080×1920 | `docs/store/screenshots/play/` (6 ảnh) |
| Ảnh chụp App Store | iPhone 6.9" 1320×2868 | `docs/store/screenshots/appstore/` (5 ảnh) |

Ảnh có chú thích được dựng bằng `python3 scripts/make_screenshots.py` từ ảnh chụp thô trong
`docs/store/screenshots/raw/`: Android emulator 1080×2400 (`a_*.png`, thanh trạng thái demo 9:41) và simulator
iPhone 16 Pro Max (`i_*.png`, `xcrun simctl status_bar … override --time 9:41`). Ảnh thô Android dài hơn 2:1 nên
không nộp thẳng lên Play được. Ảnh widget thô đã cắt chỉ còn widget.

Chụp lại khi feed có nhiều deal hơn (lúc chụp 06/12/2026 chỉ có 5 deal). Không dựng deal giả cho thương hiệu thật,
không để ảnh banner hay logo của nguồn lọt vào ảnh. Thứ tự và chú thích:

1. Danh sách deal — "Deal đồ uống hời, gom một chỗ"
2. Lọc theo ví/thẻ (Cài đặt) — "Chỉ hiện deal bạn dùng được"
3. Chi tiết deal + mã — "Sao chép mã, xem hạn một chạm"
4. Deal đã lưu — "Lưu deal, nhắc trước khi hết hạn"
5. Tab Tiết kiệm (chỉ Play) — "Tháng này bạn tiết kiệm bao nhiêu?"
6. Widget trên màn hình chính — "Deal hời ngay trên màn hình chính"

## Google Play – Data safety

| Câu hỏi | Trả lời |
|---|---|
| Thu thập hoặc chia sẻ dữ liệu người dùng? | **Có** (thu thập), **không chia sẻ** (Firebase là bên xử lý thay bạn) |
| Mã hoá khi truyền | Có |
| Người dùng yêu cầu xoá dữ liệu được không? | **Có**: dữ liệu trên máy xoá khi gỡ app; phiếu báo và deal đã gửi xoá theo yêu cầu, link `https://ducky94tb.github.io/san-deal-ca-phe/support.html#xoa-du-lieu` |
| Tạo tài khoản trong app? | **Không** (đăng nhập ẩn danh của Firebase không phải tài khoản người dùng tạo), nên không cần URL xoá tài khoản |
| **Device or other IDs** | Thu thập · Không bắt buộc · Mục đích: *App functionality* (thông báo), *Analytics* |
| **App activity → App interactions** | Thu thập · Không bắt buộc · *Analytics*, *App functionality* (phiếu "còn dùng/hết mã") |
| **App activity → Other user-generated content** | Thu thập · Không bắt buộc · *App functionality* (deal người dùng gửi) |
| **Personal info → User IDs** | Thu thập · Không bắt buộc · *App functionality* (mã người dùng ẩn danh của Firebase) |
| **App info and performance → Crash logs, Diagnostics** | Thu thập · Không bắt buộc · *App functionality*, *Analytics* |
| Vị trí, thông tin cá nhân, tài chính, danh bạ, ảnh… | Không |

Mục *Advertising ID*: **Không** (manifest đã gỡ quyền `AD_ID`). *Ads*: không có quảng cáo.
*Target audience*: 18+ (hoặc 13+), không nhắm trẻ em.

*Content rating* (IARC), danh mục *Utility, Productivity, Communication, or Other*: trả lời "không" cho bạo lực,
tình dục, ngôn từ, chất cấm, cờ bạc. Câu *"Người dùng có thể tương tác hoặc chia sẻ nội dung với nhau?"*: **Có**
(deal người dùng gửi được đăng cho mọi người sau khi duyệt). *Chia sẻ vị trí*: Không. *Mua hàng số*: Không.

## Phiên bản đầu – "Có gì mới" (Play ≤ 500, App Store What's New)

```
Phiên bản đầu tiên của Săn Deal: deal cà phê, trà sữa từ ví và thẻ của bạn, báo ngay khi có deal hời, lưu deal và nhắc trước hạn, đếm tiền tiết kiệm, widget màn hình chính, báo hết mã và gửi deal cho mọi người.
```

## App Store – App Privacy

*Data used to track you*: **None**. *Data linked to you*: **None**. *Data not linked to you*:

- **Identifiers → User ID**: App Functionality (mã ẩn danh của Firebase Authentication)
- **Identifiers → Device ID**: App Functionality, Analytics
- **User Content → Other User Content**: App Functionality (deal người dùng gửi)
- **Usage Data → Product Interaction**: Analytics
- **Diagnostics → Crash Data, Performance Data**: App Functionality

Export compliance: Info.plist đã khai `ITSAppUsesNonExemptEncryption = NO` (chỉ dùng HTTPS).

*Age rating* (App Store Connect → App Information): trả lời "None" cho bạo lực, tình dục, ngôn từ, chất cấm, cờ bạc,
nội dung y tế; *Unrestricted Web Access*: No (link chỉ mở trang gốc trong trình duyệt ngoài);
*User-Generated Content*: **Yes** (deal người dùng gửi, được duyệt trước khi đăng); *Messaging and Chat*: No;
*Advertising*: No.

## Ghi chú cho người duyệt App Store (App Review Information → Notes)

```
Săn Deal is a free, independent aggregator of drink promotions that are published publicly by e-wallets,
banks and loyalty programmes in Vietnam. It does not sell vouchers, take payments or require an account.

How to review:
1. On first launch, pick shops and payment methods (any), allow notifications.
2. The list shows current promotions; tap one to see the code, validity and a link to the original page.
3. "Thêm deal" lets users paste a promotion text they found elsewhere; the app parses it on device.
4. In a deal, the bookmark icon saves it (tab "Đã lưu") and schedules a local reminder the day before it ends;
   "Tôi đã dùng" records an estimated saving, totalled per month in tab "Tiết kiệm" with a shareable image.
5. Home-screen widget "Deal hôm nay" (small and medium) shows the best current deal; tapping it opens that deal.
6. In a deal, "Còn dùng được" / "Hết mã rồi" sends an anonymous report; deals many users report as gone move to the
   bottom. A deal the user added themselves can be sent with "Gửi cho mọi người": submissions are reviewed by the
   developer before they appear for anyone else (no user content is published without review).
   Published deals carry no author name or profile, and users cannot message each other. Anyone can report a wrong
   or objectionable deal through the support URL; reported deals are removed within 24 hours.

Each deal shows only a short summary and links to the original public page for the full terms.
The app states in onboarding and in Settings → Giới thiệu that it is not affiliated with the brands mentioned.
Brand owners can request removal through the support URL.
```
