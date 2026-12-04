import 'package:deal_core/deal_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:san_deal/push.dart';
import 'package:san_deal/screens/home_screen.dart';
import 'package:san_deal/state.dart';
import 'package:san_deal/ui.dart';
import 'package:san_deal/widgets/used_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

final now = DateTime(2026, 12, 5, 10);

Deal deal(String id,
        {DealType type = DealType.bogo, DateTime? validTo, String title = ''}) =>
    Deal(
      id: id,
      brandId: 'highlands',
      source: DealSource.momo,
      title: title.isEmpty ? 'Deal $id' : title,
      type: type,
      validTo: validTo,
      publishedAt: DateTime(2026, 12, 1),
    );

late AppState state;
late FakeReminders reminders;

Future<void> pumpApp(WidgetTester tester, List<Deal> deals) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  state = AppState(prefs, clock: () => now)
    ..feed = DealFeed(generatedAt: now, deals: deals);
  reminders = FakeReminders();
  await tester.pumpWidget(AppScope(
    state: state,
    push: PushService(prefs),
    reminders: reminders,
    child: const MaterialApp(home: HomeScreen()),
  ));
}

void main() {
  testWidgets('save from the deal, find it under Đã lưu', (tester) async {
    await pumpApp(tester, [deal('a', validTo: DateTime(2026, 12, 20))]);
    await tester.tap(find.text('Deal a'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Lưu deal'));
    await tester.pump();
    expect(find.text('Đã lưu. Sẽ nhắc bạn 1 ngày trước hạn.'), findsOneWidget);
    expect(state.isSaved('a'), isTrue);
    expect(reminders.permissionAsks, 1);
    expect(find.byTooltip('Bỏ lưu'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đã lưu').last);
    await tester.pumpAndSettle();
    expect(find.text('Deal a'), findsOneWidget);
    expect(find.text('Thêm deal'), findsNothing);
  });

  testWidgets('undated deal saves without a reminder promise', (tester) async {
    await pumpApp(tester, [deal('u')]);
    await tester.tap(find.text('Deal u'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Lưu deal'));
    await tester.pump();
    expect(find.text('Đã lưu.'), findsOneWidget);
  });

  testWidgets('Đã lưu is empty-stated and lists ended deals last',
      (tester) async {
    await pumpApp(tester, []);
    await tester.tap(find.text('Đã lưu').last);
    await tester.pumpAndSettle();
    expect(
        find.text('Bấm biểu tượng lưu trên deal để giữ lại và được nhắc trước hạn.'),
        findsOneWidget);

    await state.toggleSaved(deal('ended', validTo: DateTime(2026, 12, 1)));
    await state.toggleSaved(deal('live', validTo: DateTime(2026, 12, 30)));
    await tester.pumpAndSettle();
    double y(String t) => tester.getTopLeft(find.text(t)).dy;
    expect(y('Deal live'), lessThan(y('Deal ended')));
  });

  testWidgets('Tôi đã dùng: prefilled, adds up, undo', (tester) async {
    await pumpApp(tester, [deal('b')]);
    await tester.tap(find.text('Deal b'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tôi đã dùng'));
    await tester.pumpAndSettle();
    expect(find.text('Bạn tiết kiệm được bao nhiêu?'), findsOneWidget);
    expect(find.widgetWithText(TextField, '45.000'), findsOneWidget);

    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(find.text('Đã cộng 45.000đ'), findsOneWidget);
    expect(state.timesUsed('b'), 1);
    expect(find.text('Đã dùng 1 lần'), findsOneWidget);

    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    expect(state.timesUsed('b'), 0);
  });

  testWidgets('no estimate: empty field, Lưu needs a number', (tester) async {
    await pumpApp(tester, []);
    final ctx = tester.element(find.byType(HomeScreen));
    int? result = -1;
    showUsedDialog(ctx, deal('o', type: DealType.other))
        .then((v) => result = v);
    await tester.pumpAndSettle();

    final save = find.widgetWithText(TextButton, 'Lưu');
    expect(tester.widget<TextButton>(save).onPressed, isNull);
    await tester.enterText(find.byType(TextField), '12a000');
    await tester.pump();
    expect(find.widgetWithText(TextField, '12.000'), findsOneWidget);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(result, 12000);
  });
}
