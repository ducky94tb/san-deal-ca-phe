import 'package:deal_core/deal_core.dart';
import 'package:deal_scraper/deal_scraper.dart';
import 'package:test/test.dart';

Deal d(String id, {DateTime? validTo, DateTime? firstSeen, DateTime? published,
        DealType type = DealType.bogo, Set<PaymentMethod> pay = const {}}) =>
    Deal(
      id: id,
      brandId: 'highlands',
      source: DealSource.momo,
      title: id,
      type: type,
      validTo: validTo,
      firstSeenAt: firstSeen,
      publishedAt: published,
      payments: pay,
    );

void main() {
  final now = DateTime(2026, 11, 29, 12);

  test('keeps old deals, spots new ones, keeps first-seen time', () {
    final prev = DealFeed(generatedAt: now, deals: [
      d('a', firstSeen: DateTime(2026, 11, 1), published: DateTime(2026, 11, 1)),
    ]);
    final (feed, added) = mergeFeed(prev, [d('a'), d('b', published: now)], now);
    expect(feed.deals.map((x) => x.id).toSet(), {'a', 'b'});
    expect(added.map((x) => x.id), ['b']);
    expect(feed.deals.firstWhere((x) => x.id == 'a').firstSeenAt, DateTime(2026, 11, 1));
    expect(feed.deals.firstWhere((x) => x.id == 'b').firstSeenAt, now);
  });

  test('drops long-expired and very old undated deals', () {
    final (feed, added) = mergeFeed(null, [
      d('recently-expired', validTo: DateTime(2026, 11, 25)),
      d('long-expired', validTo: DateTime(2026, 10, 1)),
      d('old-undated', published: DateTime(2024, 12, 25)),
    ], now);
    expect(feed.deals.map((x) => x.id), ['recently-expired']);
    expect(added.map((x) => x.id), ['recently-expired']);
  });

  test('FCM condition targets brand and payment topics', () {
    expect(fcmCondition(d('x')), "'hot_highlands' in topics");
    expect(
      fcmCondition(d('x', pay: {PaymentMethod.momoPayLater, PaymentMethod.momo})),
      "'hot_highlands' in topics && ('pay_momo' in topics || 'pay_momoPayLater' in topics)",
    );
    final msg = fcmMessage(d('x', validTo: DateTime(2026, 12, 31)));
    final n = (msg['message'] as Map)['notification'] as Map;
    expect(n['title'], 'Highlands Coffee · Mua 1 tặng 1');
    expect(n['body'], contains('HSD: 31/12/2026'));
    final android = (msg['message'] as Map)['android'] as Map;
    expect((android['notification'] as Map)['channel_id'], 'hot_deals');
  });
}
