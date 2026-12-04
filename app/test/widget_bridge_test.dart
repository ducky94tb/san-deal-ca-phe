import 'dart:convert';

import 'package:deal_core/deal_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:san_deal/config.dart';
import 'package:san_deal/home_widget_bridge.dart';
import 'package:san_deal/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeStore implements WidgetStore {
  final data = <String, String>{};
  int updates = 0;

  @override
  Future<void> save(String key, String value) async => data[key] = value;
  @override
  Future<void> update() async => updates++;
}

final now = DateTime(2026, 12, 5, 10);

Deal deal(String id, {String brand = 'highlands', Set<PaymentMethod> pay = const {}}) =>
    Deal(
      id: id,
      brandId: brand,
      source: DealSource.momo,
      title: 'Deal $id',
      type: DealType.bogo,
      payments: pay,
      validTo: DateTime(2026, 12, 31),
    );

void main() {
  late AppState state;
  late FakeStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = AppState(await SharedPreferences.getInstance(), clock: () => now)
      ..feed = DealFeed(generatedAt: now, deals: [
        deal('vp', pay: {PaymentMethod.vpbank}),
        deal('kat', brand: 'katinat'),
        deal('ok'),
      ]);
    await state.updateSettings(state.settings.copyWith(
        brands: {'highlands'}, myPayments: {PaymentMethod.momo}));
    store = FakeStore();
  });

  test('writes the filters and the deal the widget would pick', () async {
    await pushWidgetData(store, state);
    expect(store.data['feedUrl'], dealsUrl);
    expect(jsonDecode(store.data['brands']!), ['highlands']);
    expect(jsonDecode(store.data['payments']!), ['momo']);
    expect(store.data['onlyUsable'], 'true');
    final fallback = jsonDecode(store.data['fallback']!) as Map;
    expect(fallback['id'], 'ok');
    expect(fallback['headline'], 'Mua 1 tặng 1');
    expect(store.updates, 1);
  });

  test('empty fallback when nothing matches', () async {
    await state.updateSettings(state.settings.copyWith(brands: {'mixue'}));
    await pushWidgetData(store, state);
    expect(store.data['fallback'], '');
  });

  test('deal link parsing', () {
    expect(dealIdFromWidgetUri(Uri.parse('sandeal://deal/momo:8851:highlands')),
        'momo:8851:highlands');
    // iOS: home_widget only reports links that carry a homeWidget query.
    expect(dealIdFromWidgetUri(Uri.parse('sandeal://deal/vnpay%3Aabc?homeWidget')),
        'vnpay:abc');
    expect(dealIdFromWidgetUri(Uri.parse('sandeal://deal/')), isNull);
    expect(dealIdFromWidgetUri(Uri.parse('sandeal://other/x')), isNull);
    expect(dealIdFromWidgetUri(null), isNull);
  });
}
