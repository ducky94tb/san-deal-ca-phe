import 'dart:convert';

import 'package:deal_core/deal_core.dart';
import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import 'config.dart';
import 'state.dart';

/// Where the app leaves data for the home-screen widgets. [HomeWidgetStore]
/// is the real one; tests use a fake.
abstract class WidgetStore {
  Future<void> save(String key, String value);

  /// Asks the widgets to redraw.
  Future<void> update();
}

class HomeWidgetStore implements WidgetStore {
  static const appGroup = 'group.vn.sandeal.sandeal';

  static Future<HomeWidgetStore> start() async {
    await HomeWidget.setAppGroupId(appGroup);
    return HomeWidgetStore();
  }

  @override
  Future<void> save(String key, String value) =>
      HomeWidget.saveWidgetData<String>(key, value);

  /// The Kotlin package (vn.sandeal.san_deal) differs from the application
  /// id (vn.sandeal.sandeal), so the provider is named in full.
  @override
  Future<void> update() => HomeWidget.updateWidget(
      qualifiedAndroidName: 'vn.sandeal.san_deal.DealWidgetProvider',
      iOSName: 'DealWidget');
}

/// Gives the widgets the user's filters, so they can pick from a feed they
/// fetch themselves, and the deal the app would pick now, shown until then.
Future<void> pushWidgetData(WidgetStore w, AppState s) async {
  final set = s.settings;
  final pick = pickWidgetDeal(s.feed?.deals ?? const [],
      brands: set.brands,
      payments: set.myPayments,
      onlyUsable: set.onlyUsable,
      now: s.now);
  await w.save('feedUrl', dealsUrl);
  await w.save('brands', jsonEncode(set.brands.toList()..sort()));
  await w.save('payments', jsonEncode([for (final p in set.myPayments) p.name]..sort()));
  await w.save('onlyUsable', '${set.onlyUsable}');
  await w.save('fallback', pick == null ? '' : jsonEncode(pick.toJson()));
  await w.update();
}

/// `sandeal://deal/<id>` from a widget tap, or null.
String? dealIdFromWidgetUri(Uri? uri) {
  if (uri == null || uri.scheme != 'sandeal' || uri.host != 'deal') return null;
  final id = uri.path.startsWith('/') ? uri.path.substring(1) : uri.path;
  if (id.isEmpty) return null;
  try {
    return Uri.decodeComponent(id);
  } catch (e) {
    debugPrint('Widget link: $e');
    return null;
  }
}
