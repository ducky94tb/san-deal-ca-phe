import 'package:deal_core/deal_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:san_deal/push.dart';
import 'package:san_deal/screens/deals_screen.dart';
import 'package:san_deal/state.dart';
import 'package:san_deal/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final now = DateTime(2026, 11, 29, 10);

Deal deal(String id,
        {String brand = 'highlands',
        DealType type = DealType.bogo,
        int? amountOff,
        Set<PaymentMethod> pay = const {},
        DateTime? validTo,
        DealSource source = DealSource.momo}) =>
    Deal(
      id: id,
      brandId: brand,
      source: source,
      title: 'Deal $id',
      type: type,
      amountOff: amountOff,
      payments: pay,
      validTo: validTo,
      publishedAt: DateTime(2026, 11, 20),
    );

Future<AppState> makeState(List<Deal> deals, {Settings? settings}) async {
  SharedPreferences.setMockInitialValues({});
  final s = AppState(await SharedPreferences.getInstance(), clock: () => now);
  s.feed = DealFeed(generatedAt: now, deals: deals);
  if (settings != null) await s.updateSettings(settings);
  return s;
}

void main() {
  group('visibleDeals', () {
    test('hot first, ended separately', () async {
      final s = await makeState([
        deal('small', type: DealType.amountOff, amountOff: 10000),
        deal('bogo'),
        deal('old', validTo: DateTime(2026, 11, 1)),
      ]);
      final v = s.visibleDeals();
      expect(v.current.map((d) => d.id), ['bogo', 'small']);
      expect(v.ended.map((d) => d.id), ['old']);
    });

    test('hides deals needing a wallet the user lacks', () async {
      final s = await makeState(
        [deal('paylater', pay: {PaymentMethod.momoPayLater}), deal('any')],
        settings: Settings.defaults.copyWith(myPayments: {PaymentMethod.momo}),
      );
      expect(s.visibleDeals().current.map((d) => d.id), ['any']);
    });

    test('brand and hot-only filters; threshold setting', () async {
      final s = await makeState(
        [
          deal('hl35', type: DealType.amountOff, amountOff: 35000),
          deal('pl', brand: 'phuclong'),
        ],
        settings: Settings.defaults.copyWith(
            brands: {'highlands'}, onlyHot: true, hotThreshold: 45000),
      );
      expect(s.visibleDeals().current, isEmpty);
      await s.updateSettings(s.settings.copyWith(hotThreshold: 35000));
      expect(s.visibleDeals().current.map((d) => d.id), ['hl35']);
    });

    test('manual deals persist across restarts', () async {
      final s = await makeState([]);
      await s.addManual(deal('manual:1', source: DealSource.manual));
      final again = AppState(await SharedPreferences.getInstance(), clock: () => now);
      await again.load();
      expect(again.manual.single.id, 'manual:1');
    });
  });

  test('push topics follow settings', () {
    final s = Settings.defaults.copyWith(
        brands: {'highlands'}, myPayments: {PaymentMethod.momo});
    expect(topicsFor(s), {'hot_highlands', 'pay_momo'});
    expect(topicsFor(s.copyWith(notify: false)), isEmpty);
  });

  testWidgets('deal list shows headline, code and hot badge', (tester) async {
    final state = await makeState([
      Deal(
        id: 'momo:8851:highlands',
        brandId: 'highlands',
        source: DealSource.momo,
        title: 'Highlands Coffee: Mua 1 tặng 1 Phin Sữa Đá',
        type: DealType.bogo,
        codes: const ['VTSCF29'],
        payments: const {PaymentMethod.momoPayLater},
        validTo: DateTime(2026, 12, 31),
      ),
    ]);
    SharedPreferences.setMockInitialValues({});
    final push = PushService(await SharedPreferences.getInstance());
    await tester.pumpWidget(AppScope(
      state: state,
      push: push,
      child: const MaterialApp(home: DealsScreen()),
    ));

    expect(find.text('Mua 1 tặng 1'), findsOneWidget);
    expect(find.text('VTSCF29'), findsOneWidget);
    expect(find.text('Hời'), findsOneWidget);
    expect(find.text('HSD 31/12/2026'), findsOneWidget);

    await tester.tap(find.text('Mua 1 tặng 1'));
    await tester.pumpAndSettle();
    expect(find.text('Sao chép'), findsOneWidget);
  });
}
