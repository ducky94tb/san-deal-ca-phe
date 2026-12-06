import 'package:deal_core/deal_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:san_deal/community.dart';
import 'package:san_deal/push.dart';
import 'package:san_deal/screens/deal_detail_screen.dart';
import 'package:san_deal/state.dart';
import 'package:san_deal/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

final now = DateTime(2026, 12, 6, 10);

Deal deal({
  int ok = 0,
  int gone = 0,
  DealSource source = DealSource.momo,
  String? image,
}) => Deal(
  id: source == DealSource.manual ? 'manual:1' : 'momo:1',
  brandId: 'highlands',
  source: source,
  title: 'Deal một',
  type: DealType.bogo,
  validTo: DateTime(2026, 12, 20),
  reportsOk: ok,
  reportsGone: gone,
  imageUrl: image,
);

late AppState state;
late FakeCommunity community;

Future<void> open(
  WidgetTester tester,
  Deal d, {
  bool withCommunity = true,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  state = AppState(prefs, clock: () => now)
    ..feed = DealFeed(generatedAt: now, deals: [d]);
  community = FakeCommunity();
  await tester.pumpWidget(
    AppScope(
      state: state,
      push: PushService(prefs),
      community: withCommunity ? community : null,
      child: MaterialApp(home: DealDetailScreen(deal: d)),
    ),
  );
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('report the code gone: sent, remembered, thanked', (
    tester,
  ) async {
    await open(tester, deal());
    expect(find.text('Mã còn dùng được không?'), findsOneWidget);
    await tapText(tester, 'Hết mã rồi');
    expect(community.reports, [('momo:1', ReportKind.gone)]);
    expect(state.myReports['momo:1'], ReportKind.gone);
    expect(
      find.text('Cảm ơn bạn! Số liệu cập nhật sau vài giờ.'),
      findsOneWidget,
    );
  });

  testWidgets('a failed report is undone and says so', (tester) async {
    await open(tester, deal());
    community.fail = true;
    await tapText(tester, 'Còn dùng được');
    expect(state.myReports, isEmpty);
    expect(find.text('Chưa gửi được, thử lại sau.'), findsOneWidget);
  });

  testWidgets('shows counts, and a warning when many say it is gone', (
    tester,
  ) async {
    await open(tester, deal(ok: 1, gone: 4));
    expect(
      find.text('1 người báo còn dùng · 4 người báo hết mã'),
      findsOneWidget,
    );
    expect(find.text('Nhiều người báo hết mã'), findsOneWidget);
  });

  testWidgets(
    'no report box without the community service, nor on my own deals',
    (tester) async {
      await open(tester, deal(), withCommunity: false);
      expect(find.text('Mã còn dùng được không?'), findsNothing);
      await open(tester, deal(source: DealSource.manual));
      expect(find.text('Mã còn dùng được không?'), findsNothing);
    },
  );

  testWidgets('send my own deal to everyone after confirming', (tester) async {
    await open(tester, deal(source: DealSource.manual));
    await tapText(tester, 'Gửi cho mọi người');
    expect(find.text('Gửi deal này cho mọi người?'), findsOneWidget);
    await tester.tap(find.text('Gửi'));
    await tester.pumpAndSettle();
    expect(community.submitted.single.id, 'manual:1');
    expect(state.isSubmitted('manual:1'), isTrue);
    expect(find.text('Đã gửi, đang chờ duyệt'), findsOneWidget);
    expect(find.text('Gửi cho mọi người'), findsNothing);
  });

  testWidgets('cancelling the send dialog sends nothing', (tester) async {
    await open(tester, deal(source: DealSource.manual));
    await tapText(tester, 'Gửi cho mọi người');
    await tester.tap(find.text('Huỷ'));
    await tester.pumpAndSettle();
    expect(community.submitted, isEmpty);
    expect(state.isSubmitted('manual:1'), isFalse);
  });

  testWidgets('does not show the source banner, which carries brand logos', (
    tester,
  ) async {
    await open(tester, deal(image: 'https://example.com/banner.jpg'));
    expect(find.byType(Image), findsNothing);
  });
}
