import 'dart:async';

import 'package:deal_core/deal_core.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Anonymous usage events and crash reports (Firebase Analytics and
/// Crashlytics). Nothing personal is sent: no name, phone, location or the
/// deals a user added by hand, only which kind of deal was opened.
///
/// [Telemetry.off] does nothing, for tests and builds without Firebase.
class Telemetry {
  const Telemetry.off() : _on = false;
  Telemetry._() : _on = true;

  final bool _on;

  /// Starts crash reporting. Call after Firebase.initializeApp.
  static Future<Telemetry> start({required bool enabled}) async {
    final t = Telemetry._();
    final crash = FirebaseCrashlytics.instance;
    FlutterError.onError = crash.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (e, st) {
      crash.recordError(e, st, fatal: true);
      return true;
    };
    await t.setEnabled(enabled);
    return t;
  }

  /// Follows the user's choice in settings. Debug builds never send.
  Future<void> setEnabled(bool on) async {
    if (!_on) return;
    final send = on && !kDebugMode;
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(send);
    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(send);
  }

  void _log(String name, Map<String, Object> params) {
    if (!_on) return;
    unawaited(FirebaseAnalytics.instance
        .logEvent(name: name, parameters: params)
        .catchError((Object e) => debugPrint('Analytics: $e')));
  }

  Map<String, Object> _deal(Deal d) => {
        'brand': d.brandId,
        'deal_type': d.type.name,
        'deal_source': d.source.name,
      };

  void dealOpened(Deal d) => _log('deal_open', _deal(d));
  void codeCopied(Deal d) => _log('code_copy', _deal(d));
  void sourceOpened(Deal d) => _log('source_open', _deal(d));
  void dealSaved(Deal d) => _log('deal_save', _deal(d));
  void dealUsed(Deal d) => _log('deal_used', _deal(d));
  void dealReported(Deal d, String kind) =>
      _log('deal_report', {..._deal(d), 'kind': kind});
  void dealSubmitted(Deal d) => _log('deal_submit', {'brand': d.brandId});
  void manualDealAdded(Deal d) => _log('manual_deal_add', {'brand': d.brandId});
  void onboardingDone({
    required int brands,
    required int payments,
    required bool notify,
  }) =>
      _log('onboarding_done', {
        'brands': brands,
        'payments': payments,
        'notify': notify ? 1 : 0,
      });
}
