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

  test('feed deals are sorted by compareDeals (the widgets rely on it)', () {
    final (feed, _) = mergeFeed(null, [
      d('not-hot', type: DealType.amountOff, validTo: DateTime(2026, 12, 20)),
      d('bogo', validTo: DateTime(2026, 12, 31)),
      Deal(
        id: 'off30',
        brandId: 'highlands',
        source: DealSource.momo,
        title: 'off30',
        type: DealType.amountOff,
        amountOff: 30000,
        validTo: DateTime(2026, 12, 10),
      ),
    ], now);
    expect(feed.deals.map((x) => x.id), ['off30', 'bogo', 'not-hot']);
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

  test('slow sources run only after their interval, and --refresh forces them', () async {
    final slow = _CountingSource('slow', const Duration(hours: 6));
    final fast = _CountingSource('fast', Duration.zero);
    ScrapeContext at(DateTime t) =>
        ScrapeContext(fetcher: _NoFetch(), known: const {}, now: t, log: (_) {});

    final t0 = DateTime(2026, 12, 4, 8);
    final r1 = await runSources(sources: [slow, fast], ctx: at(t0), previous: null);
    expect(r1.feed.sourcesCheckedAt, {'slow': t0, 'fast': t0});

    final t1 = t0.add(const Duration(minutes: 30));
    final r2 = await runSources(sources: [slow, fast], ctx: at(t1), previous: r1.feed);
    expect((slow.calls, fast.calls), (1, 2));
    expect(r2.feed.sourcesCheckedAt['slow'], t0); // carried forward
    expect(r2.feed.deals.map((d) => d.id), contains('slow:1:highlands')); // kept

    await runSources(sources: [slow], ctx: at(t1), previous: r2.feed, force: true);
    expect(slow.calls, 2);

    await runSources(sources: [slow], ctx: at(t0.add(const Duration(hours: 6))), previous: r2.feed);
    expect(slow.calls, 3);
  });
}

class _NoFetch implements Fetcher {
  @override
  Future<String> get(Uri url) => throw UnimplementedError();
}

class _CountingSource extends PromoSource {
  _CountingSource(this.name, this.minInterval);
  @override
  final String name;
  @override
  final Duration minInterval;
  int calls = 0;

  @override
  Future<List<Deal>> fetch(ScrapeContext ctx) async {
    calls++;
    return [d('$name:1:highlands', validTo: DateTime(2026, 12, 31))];
  }
}
