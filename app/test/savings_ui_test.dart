import 'package:deal_core/deal_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:san_deal/push.dart';
import 'package:san_deal/screens/savings_screen.dart';
import 'package:san_deal/state.dart';
import 'package:san_deal/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  var now = DateTime(2026, 12, 5, 10);
  final bogo = Deal(
    id: 'momo:1:highlands',
    brandId: 'highlands',
    source: DealSource.momo,
    title: 'Mua 1 tặng 1 Phin Sữa Đá',
    type: DealType.bogo,
  );

  Future<AppState> pump(WidgetTester tester, {bool withUses = true}) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final state = AppState(prefs, clock: () => now);
    if (withUses) {
      now = DateTime(2026, 11, 20, 9);
      await state.addUsed(bogo, 40000);
      now = DateTime(2026, 12, 3, 9);
      await state.addUsed(bogo, 45000);
      now = DateTime(2026, 12, 5, 10);
      await state.addUsed(bogo, 30000);
    }
    await tester.pumpWidget(AppScope(
      state: state,
      push: PushService(prefs),
      child: const MaterialApp(home: SavingsScreen()),
    ));
    return state;
  }

  testWidgets('this month, then last month; no going past today',
      (tester) async {
    await pump(tester);
    expect(find.text('Tháng 12/2026'), findsOneWidget);
    expect(find.text('75.000đ'), findsOneWidget);
    expect(find.text('2 lần dùng deal'), findsOneWidget);
    expect(
        tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_right)).onPressed,
        isNull);

    await tester.tap(find.widgetWithIcon(IconButton, Icons.chevron_left));
    await tester.pump();
    expect(find.text('Tháng 11/2026'), findsOneWidget);
    expect(find.text('40.000đ'), findsWidgets);
  });

  testWidgets('swiping an entry away updates the total', (tester) async {
    final state = await pump(tester);
    await tester.drag(find.text('30.000đ'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('45.000đ'), findsWidgets);
    expect(state.savingsFor(2026, 12).total, 45000);
  });

  testWidgets('nothing yet: no share button', (tester) async {
    await pump(tester, withUses: false);
    expect(find.text('Chưa có deal nào được đánh dấu đã dùng trong tháng này.'),
        findsOneWidget);
    expect(find.text('Chia sẻ'), findsNothing);
  });

  testWidgets('share button when there is a total', (tester) async {
    await pump(tester);
    expect(find.text('Chia sẻ'), findsOneWidget);
  });

  test('share text', () {
    expect(savingsShareText(12, 185000, 'https://x.test'),
        'Tháng 12 mình tiết kiệm 185.000đ nhờ Săn Deal https://x.test');
  });
}
