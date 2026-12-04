import 'dart:convert';

import 'package:deal_core/deal_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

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

class AppState extends ChangeNotifier {
  AppState(this._prefs, {http.Client? client, DateTime Function()? clock})
      : _client = client ?? http.Client(),
        _clock = clock ?? DateTime.now;

  static const _kSettings = 'settings.v1';
  static const _kFeed = 'feed.v1';
  static const _kManual = 'manual.v1';

  final SharedPreferences _prefs;
  final http.Client _client;
  final DateTime Function() _clock;

  Settings settings = Settings.defaults;
  DealFeed? feed;
  List<Deal> manual = [];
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

  List<Deal> get allDeals => [...?feed?.deals, ...manual];

  Deal? byId(String id) {
    for (final d in allDeals) {
      if (d.id == id) return d;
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
