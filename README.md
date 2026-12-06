# Săn Deal Cà Phê

App Android/iOS (Flutter) gom deal hời, voucher của các chuỗi cà phê, trà sữa về một chỗ:
Highlands, Phúc Long, Cộng, Katinat, The Coffee House, Starbucks, Phê La, Trung Nguyên E-Coffee, Gong Cha,
TocoToco, Mixue, Bobapop, Passio. Quán khác thêm một dòng là xong.

"Deal hời" = **miễn phí đồ uống**, **mua 1 tặng 1**, hoặc **giảm từ 20k/35k/45k** (chỉnh trong app)
cho hoá đơn đạt điều kiện. Deal giảm % tính theo mức giảm tối đa.

## Cách hoạt động

```
GitHub Actions (vài lần/ngày)                        Điện thoại
┌───────────────────────────────┐                  ┌──────────────────────┐
│ scraper (Dart)                │  deals.json      │ app (Flutter)        │
│  • MoMo  /tin-tuc/khuyen-mai  │ ───────────────▶ │  • danh sách, lọc    │
│  • VPBank, Techcombank, ACB   │  GitHub Pages    │  • chi tiết, copy mã │
│  • VNPAY, SkyJoy              │                  │  • tự thêm deal      │
│ → đọc hiểu bằng deal_core     │  FCM push        │  • nhận thông báo    │
│ → deal hời mới → push         │ ───────────────▶ │  • lưu deal, nhắc HSD│
│                               │                  │  • đếm tiền tiết kiệm│
│                               │  deals.json      │  • widget màn hình   │
│                               │ ───────────────▶ │    chính (3 giờ/lần) │
│ ← Firestore: phiếu "hết mã",  │                  │  • báo hết mã, gửi   │
│   deal cộng đồng đã duyệt     │ ◀─────────────── │    deal (Firestore)  │
└───────────────────────────────┘                  └──────────────────────┘
```

**Trên điện thoại, không cần server:**

- **Lưu deal** (biểu tượng lưu ở màn chi tiết, tab *Đã lưu*). Deal đã lưu giữ nguyên bản chụp, nên vẫn xem được khi
  feed không còn deal đó. Bật *Nhắc deal đã lưu sắp hết hạn* trong Cài đặt (mặc định bật) thì app đặt thông báo cục bộ
  lúc 9 giờ sáng ngày trước HSD.
- **Tôi đã dùng**: ở màn chi tiết, app điền sẵn số tiền ước tính (`estimatedSaving`: số tiền giảm, mức giảm tối đa,
  hoặc giá ly thường của quán — `Brand.typicalPrice`), bạn sửa nếu cần. Tab *Tiết kiệm* cộng theo tháng và tạo ảnh
  tổng kết để chia sẻ.
- **Widget "Deal hôm nay"** (Android 3×2, iOS nhỏ/vừa): deal đầu tiên trong feed hợp với quán, ví/thẻ bạn chọn.
  App ghi bộ lọc vào vùng dữ liệu chung (`home_widget`, App Group `group.vn.sandeal.sandeal` trên iOS); widget tự tải
  `deals.json` mỗi 3 giờ (Android: WorkManager, iOS: WidgetKit timeline), bấm vào mở đúng deal (`sandeal://deal/<id>`).
  Thêm target widget iOS vào dự án Xcode bằng `ruby scripts/add_ios_widget.rb` (đã chạy, chỉ cần khi tạo lại dự án).

| Thư mục | Nội dung |
|---|---|
| `packages/deal_core` | Model `Deal`, danh sách quán (`Brands`), bộ đọc nội dung khuyến mãi tiếng Việt (`parsePromo`), luật "deal hời", tên topic push. Dùng chung cho scraper và app. |
| `scraper` | CLI Dart: lấy deal từ các nguồn, gộp với feed cũ, ghi `deals.json`, gửi push cho deal hời mới. |
| `app` | App Flutter (Android + iOS). |
| `site` | Trang web giới thiệu và chính sách quyền riêng tư, đăng lên GitHub Pages cùng `deals.json`. |
| `.github/workflows` | `scrape.yml` chạy scraper định kỳ và đăng `deals.json` + `site/` lên nhánh `gh-pages`; `test.yml` chạy test; `release.yml` phát hành theo tag. |

**Nguồn tự động** chỉ dùng trang công khai, tôn trọng `robots.txt`, mỗi lần chạy vài request, nghỉ 1,5s giữa các request:

- **MoMo**: trang danh mục khuyến mãi (8 bài mới nhất) + trang chi tiết bài có tên quán. Không dùng trang tìm kiếm (bị chặn trong robots.txt).
  Bài cũ hơn nhưng còn hạn: thêm link vào `scraper/seeds.txt` để lần chạy nào cũng đọc.
- **VPBank**: sitemap → trang `/uu-dai/...` có tên quán trong URL, cập nhật trong 1 năm.
- **Techcombank**: sitemap → trang `/khach-hang-ca-nhan/uu-dai/...` có tên quán trong URL; mô tả, hạn và ảnh lấy từ
  dữ liệu nhúng sẵn trong trang (`data-cf`).
- **ACB**: sitemap → trang `/uu-dai-the/...` có tên quán trong URL; nội dung từ dữ liệu Next.js nhúng trong trang.
- **VNPAY**: sitemap → tin khuyến mãi 4 tháng gần nhất có tên quán hoặc từ "cà phê/trà sữa/đồ uống" trong URL.
- **SkyJoy**: RSS tìm kiếm của WordPress theo tên quán.

Nguồn ít thay đổi không đọc mỗi lần chạy: ngân hàng và VNPAY 6 giờ/lần, SkyJoy 3 giờ/lần (`minInterval`, thời điểm đọc
cuối lưu trong `deals.json` → `sourcesCheckedAt`). `--refresh` đọc lại tất cả.

**Đã thử, chưa dùng**: ZaloPay, ShopeePay (ưu đãi nằm trong app, web hầu như không có bài theo quán),
VIB và Sacombank (chứng chỉ HTTPS thiếu chứng chỉ trung gian), TPBank (chặn request), HDBank, Shinhan, MB (không có trang
ưu đãi theo quán), Vietcombank (quá ít bài).

**Không lấy tự động** (cần đăng nhập hoặc chặn bot): app Highlands, ShopeeFood, GrabFood, website Highlands, PDF Techcombank.
Thấy deal ở đó thì bấm **Thêm deal** trong app, dán nội dung, bấm **Tự điền** — app tự đọc loại deal, số tiền, mã, HSD.

## Chạy thử trên máy

```bash
# Test
(cd packages/deal_core && dart test)
(cd scraper && dart test)
(cd app && flutter test)

# Lấy deal thật về file
cd scraper && dart run bin/scrape.dart --out ../public/deals.json

# Chạy app (đọc feed thật trên GitHub Pages)
cd app && flutter run
```

## Đưa lên chạy thật

### 1. Scraper trên GitHub

1. Tạo repo GitHub, push code này lên.
2. Tab **Actions** → bật workflows → chạy **Scrape deals** bằng tay một lần (`Run workflow`).
   Lần đầu chỉ tạo feed, không gửi push.
3. **Settings → Pages** → Source: *Deploy from a branch*, branch `gh-pages`, thư mục `/ (root)`.
   Feed nằm ở `https://<user>.github.io/<repo>/deals.json`.

Lưu ý: lịch chạy của GitHub không đảm bảo đúng giờ. `scrape.yml` xin 30 phút/lần, nhưng repo ít hoạt động thực tế
chỉ được chạy vài giờ một lần. GitHub cũng tắt lịch chạy của repo không có commit nào trong 60 ngày — vào Actions bật lại khi cần.

### 2. Trỏ app vào feed

App mặc định đọc `https://ducky94tb.github.io/san-deal-ca-phe/deals.json` (`app/lib/config.dart`).
Fork sang repo khác thì đổi giá trị đó, hoặc truyền khi build:

```bash
flutter run --dart-define=DEALS_URL=https://<user>.github.io/<repo>/deals.json
```

`--dart-define=DEALS_URL=` (rỗng) để dùng dữ liệu mẫu trong `app/assets`.

### 3. Thông báo đẩy (Firebase Cloud Messaging)

Đã có: project Firebase [`san-deal-ca-phe`](https://console.firebase.google.com/project/san-deal-ca-phe/overview),
app Android và iOS (`vn.sandeal.sandeal`) đã đăng ký, cấu hình nằm trong `app/lib/firebase_options.dart`.
Đổi bundle id thì đăng ký lại app và tạo lại file này (`flutterfire configure`).

Còn phải làm (cần tài khoản của bạn):

1. **Khoá cho scraper gửi push** —
   [Service accounts](https://console.firebase.google.com/project/san-deal-ca-phe/settings/serviceaccounts/adminsdk)
   → **Generate new private key** → tải file JSON về, rồi:
   ```bash
   gh secret set FCM_SERVICE_ACCOUNT --repo ducky94tb/san-deal-ca-phe < ~/Downloads/<tên-file>.json
   ```
   Xong thì xoá file JSON đã tải. Không commit file này.
2. **iOS**: tạo **APNs Auth Key** (Apple Developer → Certificates, IDs & Profiles → Keys, tick Apple Push Notifications service),
   tải lên Firebase → Project settings → Cloud Messaging → Apple app configuration.
   Trong Xcode bật capability **Push Notifications** cho App ID; target Runner đã có `Runner.entitlements` (`aps-environment`).
   Khi phát hành App Store đổi `aps-environment` thành `production`. Android không cần bước này.

**Thống kê và báo lỗi**: Firebase Console → *Project settings → Integrations* → liên kết **Google Analytics**
(đặt thời gian giữ dữ liệu ≤ 14 tháng cho khớp chính sách); mở trang **Crashlytics** một lần để bật.

**Gửi thử**: GitHub → Actions → **Scrape deals** → Run workflow → tick *push_test*. Điện thoại đang theo dõi quán và có ví/thẻ
phù hợp sẽ nhận thông báo "[Thử] …" cho deal hời đứng đầu feed.

App tự đăng ký topic theo cài đặt: `hot_<quán>` và `pay_<ví/thẻ bạn có>`. Scraper gửi mỗi deal hời mới tới
"`hot_<quán>` **và** một trong các ví/thẻ deal yêu cầu", nên bạn chỉ nhận deal mình dùng được.
Push dùng ngưỡng mặc định 20k; ngưỡng trong app chỉ ảnh hưởng danh sách.

### 4. Báo "hết mã" và deal người dùng gửi (Firestore)

App chỉ **ghi** vào Firestore (đăng nhập ẩn danh, REST, `app/lib/community.dart`), không đọc gì về.
Scraper đọc bằng service account ở mỗi lần chạy và đưa vào `deals.json`:

- `reports/<uid>_<deal>`: mỗi người một phiếu "còn dùng được"/"hết mã" cho mỗi deal. Scraper đếm phiếu 14 ngày gần nhất
  (`reportsOk`, `reportsGone`). Deal có từ 3 phiếu "hết mã" và nhiều hơn số phiếu "còn dùng" thì xuống cuối danh sách,
  có nhãn "Báo hết mã", widget bỏ qua.
- `submissions/*`: deal người dùng tự thêm rồi bấm **Gửi cho mọi người**, trạng thái `pending`.
  **Duyệt**: Firebase Console → Firestore → `submissions` → mở document → đổi `status` thành `approved`
  (hoặc `rejected`). Lần chạy scraper sau, deal vào feed với nguồn "Cộng đồng" (deal hời thì gửi push).
  Đổi lại khỏi `approved` thì deal bị gỡ khỏi feed.

Luật ghi nằm ở `firestore.rules`, có test chạy trên emulator (CI chạy luôn):

```bash
firebase emulators:exec --only firestore --project demo-sandeal "cd app && flutter test test/firestore_rules_test.dart"
```

Còn phải làm (cần tài khoản của bạn):

1. **Tạo database**: [Firestore](https://console.firebase.google.com/project/san-deal-ca-phe/firestore)
   → *Create database* → vị trí `asia-southeast1` (Singapore) → *production mode*.
2. **Đưa luật lên**: `firebase login` rồi `firebase deploy --only firestore:rules --project san-deal-ca-phe`
   (hoặc dán nội dung `firestore.rules` vào tab *Rules*).
3. **Bật đăng nhập ẩn danh**: Authentication → *Sign-in method* → **Anonymous** → Enable.
4. **Quyền đọc cho scraper**: scraper dùng lại secret `FCM_SERVICE_ACCOUNT`. Nếu log của *Scrape deals* báo
   `community: could not read … 403`, vào [IAM](https://console.cloud.google.com/iam-admin/iam?project=san-deal-ca-phe)
   cấp cho service account đó vai trò **Cloud Datastore User**.
5. **App Check** (chống ghi giả từ ngoài app): App Check → đăng ký app Android với **Play Integrity**
   (cần SHA-256 của khoá ký trên Play Console) và iOS với **App Attest**. Để ở chế độ *Unenforced* cho tới khi bản
   trên store ra mắt — bản APK cài tay không qua được Play Integrity. Bản debug dùng *debug provider*: lấy mã debug
   trong log lần chạy đầu và thêm ở *Manage debug tokens*.

## Phát hành

Kế hoạch lên Play Store / App Store và phát triển người dùng: [`docs/ROADMAP.md`](docs/ROADMAP.md).

Bundle id / applicationId: `vn.sandeal.sandeal` — đổi thành id của bạn trước khi phát hành
(`app/android/app/build.gradle.kts`, Xcode → Runner → Signing & Capabilities).

### Release trên GitHub (APK cài trực tiếp)

Đẩy tag `vX.Y.Z` → workflow `release.yml` chạy test, build APK + AAB ký bằng **khoá release**, kiểm tra chữ ký,
rồi tạo GitHub Release kèm `SanDeal-vX.Y.Z.apk` (AAB nằm trong *Artifacts* của lần chạy, dùng cho Google Play). Lời nhắn của tag là ghi chú phát hành.
`versionCode` = MAJOR·10000 + MINOR·100 + PATCH nên tag sau luôn cài đè được tag trước.

**Một lần duy nhất — tạo khoá release và đưa lên GitHub Secrets:**

```bash
bash scripts/setup-release-signing.sh .sandeal "San Deal" ducky94tb/san-deal-ca-phe
```

Script tạo `~/.sandeal/release.jks` + `keystore.properties` (ngoài repo, quyền 600) và đặt 4 secret
`RELEASE_KEYSTORE_BASE64`, `RELEASE_KEYSTORE_PASSWORD`, `RELEASE_KEY_ALIAS`, `RELEASE_KEY_PASSWORD` qua stdin.
**Sao lưu thư mục `~/.sandeal/`**: mất khoá thì mọi người đã cài phải gỡ app rồi cài lại, không cập nhật được nữa.
Không bao giờ tạo lại khoá. Build release trên máy bạn cũng tự dùng khoá này.

**Mỗi lần phát hành:**

```bash
git tag -a v1.0.1 -m "- Ghi chú thay đổi"
git push origin v1.0.1
```

APK ký bằng debug key (build trên máy chưa có khoá) không cài đè được bản release: gỡ app một lần rồi cài bản từ GitHub.

### Google Play (25 USD một lần)

Nội dung trang store, khai báo Data safety, ảnh: [`docs/store/listing.md`](docs/store/listing.md).

1. Tạo tài khoản Play Console (cá nhân), xác minh danh tính. Tạo app `Săn Deal: Cà phê, trà sữa hời`, miễn phí.
2. **App signing**: chọn *Use a different key* → *Export and upload a key from Java keystore*, làm theo hướng dẫn PEPK
   với `~/.sandeal/release.jks`. Nhờ vậy bản Play và APK trên GitHub cùng chữ ký, người dùng chuyển qua lại không phải gỡ app.
3. Đẩy tag `vX.Y.Z` → tải `app-release.aab` trong mục *Artifacts* của lần chạy **Release** → tải lên track
   **Closed testing** bằng tay (lần đầu bắt buộc làm tay).
4. Mời **≥ 12 người test** (Google Group hoặc danh sách email), giữ họ trong track **14 ngày liền**,
   rồi *Apply for production* trong Dashboard.
5. Tự động cho các bản sau: Play Console → *Users and permissions* → mời một service account Google Cloud với quyền *Release*,
   rồi `gh secret set PLAY_SERVICE_ACCOUNT --repo ducky94tb/san-deal-ca-phe < file.json`.
   Từ đó mỗi tag tự lên track `PLAY_TRACK` trong `release.yml` (mặc định `alpha` = closed testing).

### App Store (Apple Developer 99 USD/năm)

1. Đăng ký Apple Developer Program. Trong Xcode → Runner → *Signing & Capabilities* chọn Team của bạn
   (thay `DEVELOPMENT_TEAM` cũ), bật **Push Notifications**.
2. Tạo **APNs Auth Key** (*Certificates, IDs & Profiles → Keys*) → tải lên Firebase → *Project settings → Cloud Messaging*.
3. App Store Connect → *New App*, bundle id `vn.sandeal.sandeal`, điền theo `docs/store/listing.md`,
   phân phối chỉ Việt Nam.
4. Build và tải lên:
   ```bash
   cd app
   flutter build ipa --release --build-name 1.0.0 --build-number 10000
   # mở build/ios/archive/Runner.xcarchive bằng Xcode → Distribute App → App Store Connect
   ```
   Bản Release dùng `Runner/RunnerRelease.entitlements` (`aps-environment` = `production`).
5. Thử qua **TestFlight** trên máy thật (push chỉ chạy trên máy thật), rồi *Submit for Review*.

App chỉ hỗ trợ iPhone, màn dọc (đỡ phải làm ảnh chụp iPad).

### Lưu ý khi đưa lên store

- Không dùng logo / tên thương hiệu Highlands, Phúc Long... làm icon hay tên app. App tự giới thiệu là ứng dụng tổng hợp ưu đãi
  của bên thứ ba, không liên kết với các thương hiệu (Apple guideline 5.2, Google Play "Impersonation").
- Màn chi tiết đã có dòng nhắc kiểm tra thể lệ ở trang gốc và nút mở trang gốc.
- Icon do `scripts/make_icon.py` vẽ (ly cà phê + thẻ giảm giá, không logo hãng). Sửa hình xong:
  `python3 scripts/make_icon.py app/assets/icon docs/store/feature-graphic.png && (cd app && dart run flutter_launcher_icons)`.
- Thống kê và báo lỗi (Firebase Analytics, Crashlytics) **mặc định tắt**, chỉ bật khi người dùng đồng ý ở màn chào hoặc
  *Cài đặt → Giới thiệu*. Không thu Advertising ID.

## Mở rộng

**Thêm quán**: thêm một `Brand` vào `Brands.all` trong `packages/deal_core/lib/src/brands.dart`
(id chỉ chữ thường và số, tên, từ khoá không dấu khớp nguyên từ, màu). Tên dễ trùng từ thường khi bỏ dấu ("Phê La" ↔ "cà phê lạnh")
thì dùng `names` (khớp đúng chữ hoa, có dấu). Scraper, bộ lọc, thông báo tự nhận; người dùng cũ tự theo dõi quán mới.
Thêm test vào `packages/deal_core/test/brands_test.dart`.

**Thêm nguồn**: viết một lớp `PromoSource` trong `scraper/lib/src/sources/` (xem `skyjoy.dart` là ví dụ ngắn nhất),
dùng `buildDeals(...)` để đọc nội dung, thêm vào danh sách trong `scraper/bin/scrape.dart`, thêm test với file mẫu trong
`scraper/test/fixtures/`. Kiểm tra `robots.txt` của trang trước.

**Sửa cách đọc deal**: `packages/deal_core/lib/src/parser.dart`. Gặp câu chữ mới đọc sai → thêm vào
`packages/deal_core/test/parser_test.dart` trước rồi sửa.
