import 'dart:convert';

import 'package:deal_core/deal_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'community.dart';
import 'config.dart';

/// User choices, persisted on the phone.
class Settings {
  const Settings({
    required this.myPayments,
    required this.brands,
    this.hotThreshold = defaultHotThreshold,
    this.notify = true,
    this.onlyHot = false,
    this.onlyUsable = true,
    this.onboarded = false,
    this.shareStats = true,
    this.remindSaved = true,
  });

  /// Payment methods the user has. Deals needing none of these are hidden
  /// when [onlyUsable] is on, and never pushed.
  final Set<PaymentMethod> myPayments;

  /// Brands the user follows.
  final Set<String> brands;
  final int hotThreshold;
  final bool notify;
  final bool onlyHot;
  final bool onlyUsable;

  /// The first-run screen was finished.
  final bool onboarded;

  /// Send anonymous usage events and crash reports.
  final bool shareStats;

  /// Notify the day before a saved deal ends.
  final bool remindSaved;

  static Settings get defaults => Settings(
        myPayments: PaymentMethod.values.toSet(),
        brands: Brands.all.map((b) => b.id).toSet(),
      );

  Settings copyWith({
    Set<PaymentMethod>? myPayments,
    Set<String>? brands,
    int? hotThreshold,
    bool? notify,
    bool? onlyHot,
    bool? onlyUsable,
    bool? onboarded,
    bool? shareStats,
    bool? remindSaved,
  }) =>
      Settings(
        myPayments: myPayments ?? this.myPayments,
        brands: brands ?? this.brands,
        hotThreshold: hotThreshold ?? this.hotThreshold,
        notify: notify ?? this.notify,
        onlyHot: onlyHot ?? this.onlyHot,
        onlyUsable: onlyUsable ?? this.onlyUsable,
        onboarded: onboarded ?? this.onboarded,
        shareStats: shareStats ?? this.shareStats,
        remindSaved: remindSaved ?? this.remindSaved,
      );

  Map<String, Object?> toJson() => {
        'myPayments': [for (final p in myPayments) p.name],
        'brands': brands.toList(),
        // Chains that existed when this was saved: ones added to the app
        // later are followed automatically (see fromJson).
        'knownBrands': [for (final b in Brands.all) b.id],
        'hotThreshold': hotThreshold,
        'notify': notify,
        'onlyHot': onlyHot,
        'onlyUsable': onlyUsable,
        'onboarded': onboarded,
        'shareStats': shareStats,
        'remindSaved': remindSaved,
      };

  factory Settings.fromJson(Map<String, Object?> j) {
    final d = defaults;
    return Settings(
      myPayments: j['myPayments'] is List
          ? {
              for (final n in j['myPayments'] as List)
                ?PaymentMethod.byName(n as String),
            }
          : d.myPayments,
      brands: j['brands'] is List
          ? {
              ...(j['brands'] as List).cast<String>(),
              ..._newBrands(j['knownBrands']),
            }
          : d.brands,
      hotThreshold: (j['hotThreshold'] as num?)?.toInt() ?? d.hotThreshold,
      notify: j['notify'] as bool? ?? d.notify,
      onlyHot: j['onlyHot'] as bool? ?? d.onlyHot,
      onlyUsable: j['onlyUsable'] as bool? ?? d.onlyUsable,
      // Settings saved before the first-run screen existed belong to people
      // who already set the app up.
      onboarded: j['onboarded'] as bool? ?? true,
      shareStats: j['shareStats'] as bool? ?? d.shareStats,
      remindSaved: j['remindSaved'] as bool? ?? d.remindSaved,
    );
  }
}

/// The first chains, before settings recorded which chains existed.
const _firstBrands = ['highlands', 'phuclong', 'cong'];

/// Chains added to the app since settings were saved: followed by default.
Iterable<String> _newBrands(Object? known) {
  final k = known is List ? known.cast<String>().toSet() : _firstBrands.toSet();
  return Brands.all.map((b) => b.id).where((id) => !k.contains(id));
}

/// A deal the user kept, copied whole so it outlives the feed.
class SavedDeal {
  const SavedDeal(this.deal, this.savedAt);

  final Deal deal;
  final DateTime savedAt;

  Map<String, Object?> toJson() =>
      {'deal': deal.toJson(), 'savedAt': savedAt.toIso8601String()};

  factory SavedDeal.fromJson(Map<String, Object?> j) => SavedDeal(
        Deal.fromJson((j['deal'] as Map).cast<String, Object?>()),
        DateTime.tryParse(j['savedAt'] as String? ?? '') ?? DateTime(2000),
      );
}

/// One use of a deal, with what the user says it saved.
class UsedDeal {
  const UsedDeal({
    required this.id,
    required this.dealId,
    required this.brandId,
    required this.title,
    required this.amountVnd,
    required this.usedAt,
  });

  final String id;
  final String dealId;
  final String brandId;
  final String title;
  final int amountVnd;
  final DateTime usedAt;

  Map<String, Object?> toJson() => {
        'id': id,
        'dealId': dealId,
        'brand': brandId,
        'title': title,
        'amount': amountVnd,
        'usedAt': usedAt.toIso8601String(),
      };

  factory UsedDeal.fromJson(Map<String, Object?> j) => UsedDeal(
        id: j['id'] as String,
        dealId: j['dealId'] as String,
        brandId: j['brand'] as String,
        title: j['title'] as String? ?? '',
        amountVnd: (j['amount'] as num?)?.toInt() ?? 0,
        usedAt: DateTime.tryParse(j['usedAt'] as String? ?? '') ?? DateTime(2000),
      );
}

class AppState extends ChangeNotifier {
  AppState(this._prefs, {http.Client? client, DateTime Function()? clock})
      : _client = client ?? http.Client(),
        _clock = clock ?? DateTime.now;

  static const _kSettings = 'settings.v1';
  static const _kFeed = 'feed.v1';
  static const _kManual = 'manual.v1';
  static const _kSaved = 'saved.v1';
  static const _kUsed = 'used.v1';
  static const _kReports = 'reports.v1';
  static const _kSubmitted = 'submitted.v1';

  final SharedPreferences _prefs;
  final http.Client _client;
  final DateTime Function() _clock;

  Settings settings = Settings.defaults;
  DealFeed? feed;
  List<Deal> manual = [];

  /// Oldest first.
  List<SavedDeal> saved = [];

  /// Oldest first.
  List<UsedDeal> used = [];

  /// What this user last reported about each deal.
  Map<String, ReportKind> myReports = {};

  /// Ids of the user's own deals sent to everyone.
  Set<String> submitted = {};
  bool loading = false;
  String? error;

  DateTime get now => _clock();
  bool get usingSample => dealsUrl.isEmpty;

  Future<void> load() async {
    final s = _prefs.getString(_kSettings);
    if (s != null) settings = Settings.fromJson(_decode(s));
    final f = _prefs.getString(_kFeed);
    if (f != null) feed = DealFeed.fromJson(_decode(f));
    final m = _prefs.getString(_kManual);
    if (m != null) {
      manual = [
        for (final d in jsonDecode(m) as List)
          Deal.fromJson((d as Map).cast<String, Object?>()),
      ];
    }
    final sv = _prefs.getString(_kSaved);
    if (sv != null) {
      saved = [
        for (final e in jsonDecode(sv) as List)
          SavedDeal.fromJson((e as Map).cast<String, Object?>()),
      ];
    }
    final u = _prefs.getString(_kUsed);
    if (u != null) {
      used = [
        for (final e in jsonDecode(u) as List)
          UsedDeal.fromJson((e as Map).cast<String, Object?>()),
      ];
    }
    final r = _prefs.getString(_kReports);
    if (r != null) {
      myReports = {
        for (final MapEntry(:key, :value) in (jsonDecode(r) as Map).entries)
          key as String: ?ReportKind.values.asNameMap()[value],
      };
    }
    submitted = {...?_prefs.getStringList(_kSubmitted)};
    notifyListeners();
  }

  static Map<String, Object?> _decode(String s) =>
      (jsonDecode(s) as Map).cast<String, Object?>();

  /// Downloads the latest feed (or the bundled sample when no URL is set).
  Future<void> refresh() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final String body;
      if (usingSample) {
        body = await rootBundle.loadString(sampleFeedAsset);
      } else {
        final res = await _client
            .get(Uri.parse(dealsUrl), headers: {'Cache-Control': 'no-cache'})
            .timeout(const Duration(seconds: 20));
        if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
        body = utf8.decode(res.bodyBytes);
      }
      feed = DealFeed.fromJson(_decode(body));
      await _prefs.setString(_kFeed, body);
      await _refreshSaved();
    } catch (e) {
      error = 'Không tải được deal mới ($e). Đang hiện bản đã lưu.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> updateSettings(Settings s) async {
    settings = s;
    notifyListeners();
    await _prefs.setString(_kSettings, jsonEncode(s.toJson()));
  }

  Future<void> addManual(Deal d) async {
    manual = [...manual.where((m) => m.id != d.id), d];
    await _saveManual();
  }

  Future<void> removeManual(String id) async {
    manual = manual.where((m) => m.id != id).toList();
    await _saveManual();
  }

  Future<void> _saveManual() async {
    notifyListeners();
    await _prefs.setString(
        _kManual, jsonEncode([for (final d in manual) d.toJson()]));
  }

  bool isSaved(String id) => saved.any((s) => s.deal.id == id);

  Future<void> toggleSaved(Deal d) async {
    saved = isSaved(d.id)
        ? saved.where((s) => s.deal.id != d.id).toList()
        : [...saved, SavedDeal(d, now)];
    await _saveSaved();
  }

  /// Saved copies take the feed's latest details for the same deal.
  Future<void> _refreshSaved() async {
    if (saved.isEmpty) return;
    final fresh = {for (final d in allDeals) d.id: d};
    if (!saved.any((s) => fresh.containsKey(s.deal.id))) return;
    saved = [for (final s in saved) SavedDeal(fresh[s.deal.id] ?? s.deal, s.savedAt)];
    await _saveSaved();
  }

  Future<void> _saveSaved() async {
    notifyListeners();
    await _prefs.setString(
        _kSaved, jsonEncode([for (final s in saved) s.toJson()]));
  }

  Future<UsedDeal> addUsed(Deal d, int amountVnd) async {
    final t = now;
    // Unique even when two uses share a clock tick.
    var id = '${t.microsecondsSinceEpoch}-${d.id}';
    for (var n = 2; used.any((u) => u.id == id); n++) {
      id = '${t.microsecondsSinceEpoch}-$n-${d.id}';
    }
    final u = UsedDeal(
      id: id,
      dealId: d.id,
      brandId: d.brandId,
      title: d.title,
      amountVnd: amountVnd,
      usedAt: t,
    );
    used = [...used, u];
    await _saveUsed();
    return u;
  }

  Future<void> removeUsed(String id) async {
    used = used.where((u) => u.id != id).toList();
    await _saveUsed();
  }

  int timesUsed(String dealId) => used.where((u) => u.dealId == dealId).length;

  /// What the user saved in a calendar month (phone time), newest first.
  ({int total, List<UsedDeal> items}) savingsFor(int year, int month) {
    final items = [
      for (final u in used.reversed)
        if (u.usedAt.year == year && u.usedAt.month == month) u,
    ];
    return (total: items.fold(0, (sum, u) => sum + u.amountVnd), items: items);
  }

  Future<void> _saveUsed() async {
    notifyListeners();
    await _prefs.setString(_kUsed, jsonEncode([for (final u in used) u.toJson()]));
  }

  /// Remembers (or with null forgets) the user's report on a deal.
  Future<void> setMyReport(String dealId, ReportKind? kind) async {
    myReports = {...myReports}..remove(dealId);
    if (kind != null) myReports[dealId] = kind;
    notifyListeners();
    await _prefs.setString(
        _kReports, jsonEncode({for (final e in myReports.entries) e.key: e.value.name}));
  }

  bool isSubmitted(String dealId) => submitted.contains(dealId);

  Future<void> markSubmitted(String dealId) async {
    submitted = {...submitted, dealId};
    notifyListeners();
    await _prefs.setStringList(_kSubmitted, submitted.toList());
  }

  List<Deal> get allDeals => [...?feed?.deals, ...manual];

  /// Any deal the app knows: the feed, the user's own, and saved copies of
  /// deals that have since left the feed.
  Deal? byId(String id) {
    for (final d in allDeals) {
      if (d.id == id) return d;
    }
    for (final s in saved) {
      if (s.deal.id == id) return s.deal;
    }
    return null;
  }

  bool isHotDeal(Deal d) => isHot(d, threshold: settings.hotThreshold);

  bool isNew(Deal d) =>
      d.firstSeenAt != null && now.difference(d.firstSeenAt!) < newBadgeWindow;

  bool _passesFilters(Deal d) =>
      settings.brands.contains(d.brandId) &&
      (!settings.onlyHot || isHotDeal(d)) &&
      (!settings.onlyUsable ||
          d.source == DealSource.manual ||
          usableWith(d, settings.myPayments));

  /// Deals to show: current ones first (hot, then ending soonest), and
  /// separately the ones that have or may have ended.
  ({List<Deal> current, List<Deal> ended}) visibleDeals() {
    final t = now;
    final current = <Deal>[], ended = <Deal>[];
    for (final d in allDeals.where(_passesFilters)) {
      switch (statusOf(d, t)) {
        case DealStatus.active || DealStatus.upcoming:
          current.add(d);
        case DealStatus.expired || DealStatus.stale:
          ended.add(d);
      }
    }
    int cmp(Deal a, Deal b) =>
        compareDeals(a, b, threshold: settings.hotThreshold);
    return (current: current..sort(cmp), ended: ended..sort(cmp));
  }
}
