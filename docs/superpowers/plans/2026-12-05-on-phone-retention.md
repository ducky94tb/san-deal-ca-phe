# On-phone retention (saved deals, savings, widget) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Saved deals with a reminder the day before expiry, a "Tôi đã dùng" savings tracker with a monthly total and a share image, and Android + iOS home-screen widgets that show the best usable deal.

**Architecture:** Pure logic (saving estimate, widget pick) lives in `deal_core` so it is unit-tested once and mirrored natively. App state keeps saved deals and used entries in SharedPreferences next to the existing `manual.v1`. Reminders go through a `Reminders` interface (real: flutter_local_notifications; fake in tests). Widgets read config the app writes via `home_widget`, then fetch `deals.json` themselves every 3 hours.

**Tech Stack:** Flutter 3.47 / Dart 3.13, shared_preferences, flutter_local_notifications, timezone, flutter_timezone, home_widget, share_plus, path_provider; Kotlin AppWidget + WorkManager; Swift WidgetKit.

**Spec:** `docs/superpowers/specs/2026-12-05-on-phone-retention-design.md`

## Global Constraints

- No backend, no accounts; all data on the phone.
- Analytics: only `deal_save`, `deal_used` with `brand`, `deal_type`, `deal_source`. Never amounts or lists.
- One reminder per saved deal, at 09:00 local on `validTo − 1 day`; skipped if that moment has passed; toggle `remindSaved` (default on).
- Android: no `SCHEDULE_EXACT_ALARM`; use `AndroidScheduleMode.inexactAllowWhileIdle`. Reminder channel id `saved_reminders`, name "Nhắc deal đã lưu".
- iOS App Group: `group.vn.sandeal.sandeal`. iOS deployment target stays 15.0.
- Widget refresh every 3 hours; deep link `sandeal://deal/<id>`.
- Savings figures are labelled "ước tính" wherever entered.
- UI copy is Vietnamese; code and comments English.
- `flutter analyze`, `dart analyze` clean; all existing tests keep passing.

## Review Focus

1. Saved deal that has since left the feed (scraper dropped it): must still show in "Đã lưu", open from a reminder tap, and be markable as used.
2. Deal saved when its reminder time has already passed (ends today or tomorrow before 09:00): no reminder scheduled, no crash.
3. "Tôi đã dùng" on a deal with no estimate (`freeship`, `other`, unknown brand): empty field, Save disabled until a number ≥ 0 is entered; non-digits ignored.
4. Undo right after marking used, and deleting an entry in "Tiết kiệm": totals update immediately and persist.
5. Widget with no matching deal (all filtered out, offline first run): shows "Chưa có deal hợp với bạn", never a deal the user cannot use.

---

### Task 1: deal_core — typical price, saving estimate, headline, widget pick

**Files:**
- Modify: `packages/deal_core/lib/src/brands.dart` (Brand gets `typicalPrice`)
- Modify: `packages/deal_core/lib/src/deal.dart` (`toJson` writes `headline`)
- Create: `packages/deal_core/lib/src/savings.dart`, `packages/deal_core/lib/src/widget_pick.dart`; export both from `packages/deal_core/lib/deal_core.dart`
- Test: `packages/deal_core/test/savings_test.dart`, `packages/deal_core/test/widget_pick_test.dart`, `scraper/test/pipeline_test.dart`

**Interfaces:**
- Produces: `Brand.typicalPrice` (`int`, VND); `int? estimatedSaving(Deal d)`; `Deal? pickWidgetDeal(Iterable<Deal> deals, {required Set<String> brands, required Set<PaymentMethod> payments, required bool onlyUsable, required DateTime now})`; JSON key `headline` on every deal.

- [ ] **Step 1: Write failing tests** in `savings_test.dart`:
  - every `Brands.all` entry has `typicalPrice > 0`; values: highlands 45000, phuclong 55000, cong 45000, katinat 50000, tch 50000, starbucks 90000, phela 55000, trungnguyen 45000, gongcha 55000, tocotoco 40000, mixue 25000, bobapop 40000, passio 40000.
  - `estimatedSaving`: amountOff 25000 → 25000; percentOff 50 max 30000 → 30000; percentOff 20 no cap on starbucks → 18000; bogo highlands → 45000; freeItem phuclong → 55000; freeship → null; other → null; bogo with unknown brand id → null.
  - `Deal.toJson()['headline'] == dealHeadline(d)`; `Deal.fromJson` of that JSON round-trips equal fields (headline ignored).
- [ ] **Step 2:** `cd packages/deal_core && dart test` → FAIL (undefined `typicalPrice`, `estimatedSaving`).
- [ ] **Step 3:** Implement. Percent without cap rounds down to whole VND (`price * pct ~/ 100`).
- [ ] **Step 4: Write failing tests** in `widget_pick_test.dart` (`now` = 2026-12-05 10:00): returns the first deal in iteration order that passes; skips brand not in `brands`; skips deal needing `{vpbank}` when `payments={momo}` and `onlyUsable` true, keeps it when `onlyUsable` false; keeps deal with empty `payments`; skips `validTo` 2026-12-04, keeps `validTo` 2026-12-05; skips `validFrom` 2026-12-06; skips undated deal with `firstSeenAt` 61 days ago; skips `DealSource.manual`; empty input → null.
- [ ] **Step 5:** Implement `pickWidgetDeal` as a filter + first, using `statusOf(d, now) == DealStatus.active` and `usableWith`.
- [ ] **Step 6:** In `scraper/test/pipeline_test.dart` add `feed deals are sorted by compareDeals`: merge three deals (non-hot ending 12-20, bogo ending 12-31, amountOff 30000 ending 12-10) → order: amountOff 30000, bogo, non-hot. (Pipeline already sorts; this pins it for the widget.)
- [ ] **Step 7:** `dart test` in `packages/deal_core` and `scraper` → PASS; `dart analyze` clean.
- [ ] **Step 8: Commit** `deal_core: typical drink price, saving estimate, widget pick`.

### Task 2: App state — saved deals and the reminder setting

**Files:**
- Modify: `app/lib/state.dart`
- Test: `app/test/saved_test.dart`

**Interfaces:**
- Consumes: nothing new.
- Produces on `AppState`: `List<SavedDeal> saved`; `bool isSaved(String id)`; `Future<void> toggleSaved(Deal d)`; `Deal? byId(String id)` now also searches saved snapshots; `Settings.remindSaved` (bool, default true, JSON key `remindSaved`). `class SavedDeal { final Deal deal; final DateTime savedAt; toJson/fromJson }`. Pref key `saved.v1`. A `VoidCallback? onSavedChanged` hook is NOT used; Task 3 wires reminders by listening to state.

- [ ] **Step 1: Failing tests** (`SharedPreferences.setMockInitialValues`, fixed clock):
  - `toggleSaved` adds then removes; `isSaved` follows; survives a new `AppState` + `load()`.
  - saved deal still returned by `byId` and listed in `saved` after `refresh()` loads a feed without it (use the sample-asset path or a fake `http.Client` returning a feed JSON).
  - after `refresh()` with a newer version of a saved deal (different title), `saved.first.deal.title` is the new title; `savedAt` unchanged.
  - `Settings.fromJson({})` → `remindSaved == true`; round-trips `false`.
- [ ] **Step 2:** `cd app && flutter test test/saved_test.dart` → FAIL.
- [ ] **Step 3:** Implement. `saved` ordered by `savedAt` ascending in storage; refresh snapshots inside `refresh()` after the feed parses, then persist.
- [ ] **Step 4:** `flutter test` → PASS.
- [ ] **Step 5: Commit** `app: save deals on the phone`.

### Task 3: Reminders

**Files:**
- Create: `app/lib/reminders.dart`
- Modify: `app/lib/main.dart`, `app/lib/ui.dart` (AppScope carries `Reminders`), `app/pubspec.yaml`, `app/android/app/src/main/AndroidManifest.xml`, `app/ios/Runner/AppDelegate.swift` (plugin's iOS delegate line), `app/test/fakes.dart`
- Test: `app/test/reminders_test.dart`

**Interfaces:**
- Consumes: `AppState.saved`, `Settings.remindSaved`.
- Produces:
  - `abstract class Reminders { Future<void> init({required void Function(String dealId) onTap}); Future<bool> ensurePermission(); Future<void> cancelAll(); Future<void> schedule({required int id, required DateTime at, required String title, required String body, required String dealId}); }`
  - `class LocalReminders implements Reminders` (flutter_local_notifications + timezone).
  - `DateTime? reminderTime(Deal d, DateTime now)` → 09:00 local on the day before `validTo`, or null if no `validTo` or the time is not after `now`.
  - `int reminderId(String dealId)` → stable non-negative 31-bit hash (FNV-1a over UTF-16 code units, `& 0x7fffffff`). Not `String.hashCode` (not stable across runs).
  - `Future<void> syncReminders(Reminders r, AppState s)` → `cancelAll()`, then if `remindSaved` schedule every saved deal with a non-null `reminderTime`. Title "Mai hết hạn: <dealHeadline> – <brand name>", body `deal.title`.
  - `AppScope.remindersOf(context)`; `FakeReminders` in `fakes.dart` records scheduled calls.

- [ ] **Step 1: Failing tests:** `reminderTime` for validTo 2026-12-10, now 12-05 → 2026-12-09 09:00; now 12-09 09:30 → null; no validTo → null. `reminderId('momo:8851:highlands')` equals itself across calls and is in `[0, 2^31)`, differs for `'momo:8852:highlands'`. `syncReminders` with two saved (one dated, one undated) → `cancelAll` once, one schedule with expected time/title; with `remindSaved=false` → only `cancelAll`.
- [ ] **Step 2:** `flutter test test/reminders_test.dart` → FAIL.
- [ ] **Step 3:** Implement. `LocalReminders.init` sets `tz.local` from `FlutterTimezone.getLocalTimezone()`, creates the Android channel `saved_reminders`, payload = dealId; uses `zonedSchedule(..., androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle)`. Manifest: the plugin's `ScheduledNotificationReceiver` and `ScheduledNotificationBootReceiver` (with `RECEIVE_BOOT_COMPLETED`). `ensurePermission` asks via the platform implementation (Android 13+ / iOS).
- [ ] **Step 4:** Wire in `main.dart`: init after `state.load()` with `onTap` → existing `_openDeal`; call `syncReminders` at launch and whenever `saved` or `remindSaved` changes (listen on `AppState`, compare a cheap key: saved ids + validTo + flag). On first save call `ensurePermission()` (Task 5 triggers it from the UI).
- [ ] **Step 5:** `flutter test` → PASS; `flutter analyze` clean.
- [ ] **Step 6: Commit** `app: remind the day before a saved deal ends`.

### Task 4: App state — used deals and monthly savings

**Files:**
- Modify: `app/lib/state.dart`, `app/lib/telemetry.dart`
- Test: `app/test/savings_test.dart`

**Interfaces:**
- Produces: `class UsedDeal { final String id; final String dealId; final String brandId; final String title; final int amountVnd; final DateTime usedAt; toJson/fromJson }`; on `AppState`: `List<UsedDeal> used`; `Future<UsedDeal> addUsed(Deal d, int amountVnd)`; `Future<void> removeUsed(String id)`; `int timesUsed(String dealId)`; `({int total, List<UsedDeal> items}) savingsFor(int year, int month)` (items newest first). Pref key `used.v1`. `Telemetry.dealSaved(Deal)`, `Telemetry.dealUsed(Deal)` → events `deal_save`, `deal_used` with `_deal(d)` params.
- `UsedDeal.id`: `'${usedAt.microsecondsSinceEpoch}-${dealId}'`.

- [ ] **Step 1: Failing tests:** add two uses of one deal (45000, 30000) on 2026-12-05 and one on 2026-11-28 → `savingsFor(2026,12).total == 75000`, 2 items, newest first; `savingsFor(2026,11).total` correct; `timesUsed == 2`; `removeUsed` drops one and persists across reload; `addUsed` with 0 allowed.
- [ ] **Step 2:** → FAIL. **Step 3:** implement. **Step 4:** → PASS.
- [ ] **Step 5: Commit** `app: track used deals and monthly savings`.

### Task 5: UI — tabs, Đã lưu, save and "Tôi đã dùng" on the deal

**Files:**
- Create: `app/lib/screens/home_screen.dart` (NavigationBar shell), `app/lib/screens/saved_screen.dart`, `app/lib/widgets/used_dialog.dart`
- Modify: `app/lib/main.dart` (home → `HomeScreen`), `app/lib/screens/deals_screen.dart` (no longer root; keeps AppBar, FAB, settings), `app/lib/screens/deal_detail_screen.dart`, `app/lib/widgets/deal_card.dart`, `app/lib/screens/settings_screen.dart`
- Test: `app/test/saved_ui_test.dart`; update `app/test/app_test.dart` if it finds widgets by the old root.

**Interfaces:**
- Consumes: Task 2, 3, 4 APIs; `estimatedSaving`.
- Produces: `HomeScreen` with tabs "Deal" (Icons.local_cafe), "Đã lưu" (Icons.bookmark), "Tiết kiệm" (Icons.savings) — the third tab is a placeholder until Task 6; `Future<int?> showUsedDialog(BuildContext, Deal)` returns the confirmed amount.

Copy (exact):
- Detail AppBar action tooltip: "Lưu deal" / "Bỏ lưu".
- Detail button: "Tôi đã dùng"; caption below when used: "Đã dùng N lần".
- Dialog title "Bạn tiết kiệm được bao nhiêu?", field label "Số tiền (ước tính, sửa nếu khác)", suffix "đ", buttons "Huỷ" / "Lưu".
- SnackBar after save: "Đã cộng <formatVnd(amount)>" with action "Hoàn tác".
- SnackBar on first save of a dated deal: "Đã lưu. Sẽ nhắc bạn 1 ngày trước hạn." (undated: "Đã lưu.")
- Saved empty state: "Bấm biểu tượng lưu trên deal để giữ lại và được nhắc trước hạn."
- Settings switch: "Nhắc deal đã lưu sắp hết hạn".

- [ ] **Step 1: Failing widget tests:** tapping bookmark on detail saves and shows the SnackBar; "Đã lưu" tab lists it; tapping "Tôi đã dùng" on a bogo Highlands deal opens the dialog prefilled "45.000"; Lưu → SnackBar "Đã cộng 45.000đ", `timesUsed == 1`; Hoàn tác → 0. Dialog on a `DealType.other` deal: field empty, Lưu disabled; typing "12a000" yields 12000. Saved tab: expired deal listed after active one. FAB "Thêm deal" absent on "Đã lưu" tab.
- [ ] **Step 2:** → FAIL. **Step 3:** implement (field uses digits-only formatter with thousands dots; parse by stripping dots). Saving calls `telemetry.dealSaved`, and `reminders.ensurePermission()` the first time. **Step 4:** → PASS; analyze clean.
- [ ] **Step 5: Commit** `app: tabs, saved deals list, mark a deal used`.

### Task 6: Tiết kiệm tab and share image

**Files:**
- Create: `app/lib/screens/savings_screen.dart`, `app/lib/widgets/savings_card.dart`
- Modify: `app/lib/screens/home_screen.dart`, `app/pubspec.yaml` (share_plus, path_provider)
- Test: `app/test/savings_ui_test.dart`

**Interfaces:**
- Consumes: `savingsFor`, `removeUsed`, `siteUrl`.
- Produces: `SavingsScreen`; `SavingsCard({required int year, required int month, required int total, required int count})` used both on screen and for the image.

Copy: header "‹ Tháng 12/2026 ›" (next arrow disabled on current month); big total `formatVnd`; "N lần dùng deal"; empty "Chưa có deal nào được đánh dấu đã dùng trong tháng này."; button "Chia sẻ"; share text "Tháng 12 mình tiết kiệm 185.000đ nhờ Săn Deal $siteUrl".

- [ ] **Step 1: Failing tests:** with entries in Dec and Nov, shows Dec total; tapping ‹ shows Nov total; › disabled on Dec; swipe-delete an item updates the total; "Chia sẻ" hidden when total is 0.
- [ ] **Step 2:** → FAIL. **Step 3:** implement; share renders `SavingsCard` in an offstage `RepaintBoundary` at pixelRatio 3 → PNG in temp dir → `SharePlus.instance.share(ShareParams(files: [XFile(path)], text: ...))`. **Step 4:** → PASS.
- [ ] **Step 5: Commit** `app: monthly savings screen with a share image`.

### Task 7: Widget bridge in the app

**Files:**
- Create: `app/lib/home_widget_bridge.dart`
- Modify: `app/lib/main.dart`, `app/pubspec.yaml` (home_widget), `app/ios/Runner/Info.plist` + `app/android/app/src/main/AndroidManifest.xml` (URL scheme `sandeal`), `app/ios/Runner/Runner.entitlements` + `RunnerRelease.entitlements` (App Group)
- Test: `app/test/widget_bridge_test.dart`

**Interfaces:**
- Consumes: `pickWidgetDeal`, `AppState`.
- Produces: `abstract class WidgetStore { Future<void> save(String key, String value); Future<void> update(); }` with `HomeWidgetStore` (real, `HomeWidget.setAppGroupId('group.vn.sandeal.sandeal')`, `androidName: 'DealWidgetProvider'`, `iOSName: 'DealWidget'`). `Future<void> pushWidgetData(WidgetStore w, AppState s)` writes keys: `feedUrl` (= `dealsUrl`), `brands` (JSON list), `payments` (JSON list of names), `onlyUsable` (`"true"`/`"false"`), `fallback` (JSON of the picked deal or `""`), then `update()`. Deep link `sandeal://deal/<id>` handled in `main.dart` via `HomeWidget.widgetClicked` / initial launch → `_openDeal(id)`.

- [ ] **Step 1: Failing test** with a fake `WidgetStore`: keys and values as above for a known feed + settings; fallback is the same deal `pickWidgetDeal` returns; empty when nothing matches.
- [ ] **Step 2:** → FAIL. **Step 3:** implement; call `pushWidgetData` after each `refresh()` and `updateSettings()` (listener in `main.dart`, skipped in tests). **Step 4:** → PASS.
- [ ] **Step 5: Commit** `app: share widget settings and a fallback deal`.

### Task 8: Android widget

**Files:**
- Create: `app/android/app/src/main/kotlin/vn/sandeal/san_deal/DealWidgetProvider.kt`, `.../DealPicker.kt`, `.../DealWidgetWorker.kt`; `app/android/app/src/main/res/layout/deal_widget.xml`; `res/xml/deal_widget_info.xml`
- Modify: `AndroidManifest.xml` (receiver), `app/android/app/build.gradle.kts` (`androidx.work:work-runtime-ktx`)

**Interfaces:**
- Consumes: Task 7 keys from `HomeWidgetPlugin.getData(context)`; feed JSON (`deals[]` with `id, brand, source, title, headline, payments, validFrom, validTo, publishedAt, firstSeenAt`).
- Produces: `DealPicker.pick(deals: JSONArray, brands: Set<String>, payments: Set<String>, onlyUsable: Boolean, today: LocalDate): JSONObject?` — same rules as `pickWidgetDeal`. Brand display name and colour come from a small Kotlin map mirrored from `brands.dart` (13 entries).

- [ ] **Step 1:** Implement provider (`HomeWidgetProvider` subclass) rendering: colour strip, brand name, `headline`, title (2 lines), "HSD dd/MM" when `validTo`; empty text "Chưa có deal hợp với bạn". Click → `HomeWidgetLaunchIntent` with `sandeal://deal/<id>`.
- [ ] **Step 2:** Worker: `PeriodicWorkRequest` 3 h, `NetworkType.CONNECTED`, unique name `deal_widget_refresh`, `KEEP`; fetch `feedUrl`, pick, store `current` JSON, update all widgets; on error keep last `current`, else `fallback`. Enqueue from `onEnabled` and `onUpdate`.
- [ ] **Step 3:** `cd app && flutter build apk --debug` succeeds.
- [ ] **Step 4:** On emulator: add widget → shows a deal matching filters; change brands in app → widget follows after app pushes data; tap → app opens that deal; airplane mode + force run worker (`adb shell cmd jobscheduler run -f vn.sandeal.sandeal <id>` or WorkManager test hook) → content kept.
- [ ] **Step 5: Commit** `android: home-screen widget with the best deal`.

### Task 9: iOS widget

**Files:**
- Create: `app/ios/DealWidget/DealWidget.swift`, `DealPicker.swift`, `Info.plist`, `DealWidget.entitlements`
- Modify: `app/ios/Runner.xcodeproj/project.pbxproj` (new app-extension target `DealWidget`, bundle id `vn.sandeal.sandeal.DealWidget`, deployment 15.0, embedded in Runner, App Group on both)

**Interfaces:**
- Consumes: same keys via `UserDefaults(suiteName: "group.vn.sandeal.sandeal")`.
- Produces: `DealPicker.pick(...)` mirroring Kotlin/Dart; `TimelineProvider` with `.after(now + 3h)`; families `.systemSmall`, `.systemMedium`; `widgetURL(sandeal://deal/<id>)`.

- [ ] **Step 1:** Add the target (Xcode, or Ruby `xcodeproj` script kept in `scripts/` if used). Build: `cd app && flutter build ios --simulator --debug` succeeds.
- [ ] **Step 2:** Implement view (same content as Android) and provider (URLSession fetch, timeout 15 s; failure → `fallback`).
- [ ] **Step 3:** On iPhone 16 Pro Max simulator: add small and medium widgets → deal shown; tap → app opens the deal; change filters in app → widget reloads (`WidgetCenter.reloadAllTimelines` via `HomeWidget.updateWidget`).
- [ ] **Step 4: Commit** `ios: home-screen widget with the best deal`.

### Task 10: Docs and full verification

**Files:**
- Modify: `README.md` (features, widget, reminders), `docs/ROADMAP.md` (Phase 2 items 1–3 ✅), `docs/store/listing.md` (mention widget + reminders), `site/privacy.html` (local notifications; savings stay on the phone)

- [ ] **Step 1:** Update docs.
- [ ] **Step 2:** `cd packages/deal_core && dart analyze && dart test`; `cd scraper && dart analyze && dart test`; `cd app && flutter analyze && flutter test` → all pass.
- [ ] **Step 3:** Reminder on a device: save a deal whose `validTo` is tomorrow+1, set the clock to 08:59 the next day → notification "Mai hết hạn: …" arrives; tap opens the deal.
- [ ] **Step 4: Commit** `docs: saved deals, savings and widget`.
