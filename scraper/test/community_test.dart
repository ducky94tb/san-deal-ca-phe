import 'dart:convert';

import 'package:deal_core/deal_core.dart';
import 'package:deal_scraper/deal_scraper.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

final now = DateTime.utc(2026, 12, 6, 12);

FirestoreDoc doc(String id, Map<String, Object?> fields,
        {DateTime? created, DateTime? updated}) =>
    FirestoreDoc(
      id: id,
      fields: fields,
      createTime: created ?? now.subtract(const Duration(days: 1)),
      updateTime: updated ?? now.subtract(const Duration(hours: 1)),
    );

FirestoreDoc submission(String id, Map<String, Object?> deal) =>
    doc(id, {'uid': 'u1', 'status': 'approved', 'deal': deal});

FirestoreDoc report(String uid, String dealId, String kind, {Duration ago = const Duration(hours: 1)}) =>
    doc('${uid}_x', {'uid': uid, 'dealId': dealId, 'kind': kind},
        updated: now.subtract(ago));

Deal feedDeal(String id, {DealSource source = DealSource.momo, DateTime? firstSeen}) => Deal(
      id: id,
      brandId: 'highlands',
      source: source,
      title: id,
      type: DealType.other,
      firstSeenAt: firstSeen,
    );

void main() {
  group('decodeFirestoreValue', () {
    test('scalars, arrays and maps', () {
      expect(
        decodeFirestoreValue({
          'mapValue': {
            'fields': {
              's': {'stringValue': 'x'},
              'i': {'integerValue': '45000'},
              'd': {'doubleValue': 1.5},
              'b': {'booleanValue': true},
              'n': {'nullValue': null},
              't': {'timestampValue': '2026-12-06T01:02:03Z'},
              'a': {
                'arrayValue': {
                  'values': [
                    {'stringValue': 'momo'},
                  ]
                }
              },
              'empty': {'arrayValue': {}},
            }
          }
        }),
        {
          's': 'x',
          'i': 45000,
          'd': 1.5,
          'b': true,
          'n': null,
          't': '2026-12-06T01:02:03Z',
          'a': ['momo'],
          'empty': <Object?>[],
        },
      );
    });
  });

  test('parseRunQuery reads documents and skips empty results', () {
    final docs = parseRunQuery(jsonEncode([
      {
        'document': {
          'name': 'projects/p/databases/(default)/documents/submissions/abc',
          'fields': {
            'status': {'stringValue': 'approved'},
          },
          'createTime': '2026-12-05T10:00:00.123456Z',
          'updateTime': '2026-12-06T10:00:00Z',
        },
        'readTime': '2026-12-06T11:00:00Z',
      },
      {'readTime': '2026-12-06T11:00:00Z'},
    ]));
    expect(docs, hasLength(1));
    expect(docs.single.id, 'abc');
    expect(docs.single.fields['status'], 'approved');
    expect(docs.single.updateTime, DateTime.utc(2026, 12, 6, 10));
  });

  test('FirestoreReader.query posts a runQuery with the filter', () async {
    late Map<String, Object?> sent;
    final client = MockClient((req) async {
      expect(req.url.toString(),
          'https://firestore.googleapis.com/v1/projects/p/databases/(default)/documents:runQuery');
      sent = jsonDecode(req.body) as Map<String, Object?>;
      return http.Response('[{"readTime":"2026-12-06T11:00:00Z"}]', 200);
    });
    final docs = await FirestoreReader(client, 'p')
        .query('submissions', whereEquals: ('status', 'approved'));
    expect(docs, isEmpty);
    expect(sent, {
      'structuredQuery': {
        'from': [
          {'collectionId': 'submissions'}
        ],
        'where': {
          'fieldFilter': {
            'field': {'fieldPath': 'status'},
            'op': 'EQUAL',
            'value': {'stringValue': 'approved'},
          }
        },
      }
    });
  });

  group('communityDeal', () {
    test('maps an approved submission to a community deal', () {
      final d = communityDeal(submission('abc', {
        'brand': 'phuclong',
        'title': 'Giảm 20k trên ShopeeFood',
        'type': 'amountOff',
        'amountOff': 20000,
        'codes': ['PL20'],
        'payments': ['shopeepay'],
        'validTo': '2026-12-31',
        'url': 'https://example.com/pl',
        'note': 'Dán từ app',
      }))!;
      expect(d.id, 'community:abc');
      expect(d.source, DealSource.community);
      expect(d.brandId, 'phuclong');
      expect(d.amountOff, 20000);
      expect(d.codes, ['PL20']);
      expect(d.payments, {PaymentMethod.shopeepay});
      expect(d.validTo, DateTime(2026, 12, 31));
      expect(d.url, 'https://example.com/pl');
      expect(d.note, 'Dán từ app');
      expect(d.publishedAt, now.subtract(const Duration(days: 1)));
    });
    test('drops unknown brands and empty titles', () {
      expect(communityDeal(submission('a', {'brand': 'nope', 'title': 'x', 'type': 'bogo'})), isNull);
      expect(communityDeal(submission('b', {'brand': 'highlands', 'title': ' ', 'type': 'bogo'})), isNull);
      expect(communityDeal(submission('c', {'brand': 'highlands'})), isNull);
    });
    test('keeps only https links and trims long notes', () {
      final d = communityDeal(submission('a', {
        'brand': 'highlands',
        'title': 't',
        'type': 'bogo',
        'url': 'javascript:alert(1)',
        'note': 'x' * 5000,
      }))!;
      expect(d.url, isNull);
      expect(d.note!.length, 2000);
    });
  });

  group('countReports', () {
    test('one vote per user and deal: the latest wins', () {
      final counts = countReports([
        report('u1', 'momo:1', 'gone', ago: const Duration(hours: 5)),
        report('u1', 'momo:1', 'ok', ago: const Duration(hours: 1)),
        report('u2', 'momo:1', 'gone'),
        report('u3', 'momo:2', 'gone'),
      ], now: now);
      expect(counts['momo:1'], (ok: 1, gone: 1));
      expect(counts['momo:2'], (ok: 0, gone: 1));
    });
    test('ignores reports older than $reportWindow and unknown kinds', () {
      final counts = countReports([
        report('u1', 'momo:1', 'gone', ago: reportWindow + const Duration(hours: 1)),
        report('u2', 'momo:1', 'maybe'),
      ], now: now);
      expect(counts, isEmpty);
    });
  });

  group('applyCommunity', () {
    final first = DateTime(2026, 12, 1);

    test('adds approved deals, keeps their first-seen time, returns the new ones', () {
      final feed = DealFeed(generatedAt: now, deals: [
        feedDeal('momo:1'),
        feedDeal('community:old', source: DealSource.community, firstSeen: first),
      ]);
      final (out, added) = applyCommunity(feed,
          approved: [
            feedDeal('community:old', source: DealSource.community),
            feedDeal('community:new', source: DealSource.community),
          ],
          now: now);
      expect(out.deals.map((d) => d.id).toSet(), {'momo:1', 'community:old', 'community:new'});
      expect(out.deals.firstWhere((d) => d.id == 'community:old').firstSeenAt, first);
      expect(out.deals.firstWhere((d) => d.id == 'community:new').firstSeenAt, now);
      expect(added.map((d) => d.id), ['community:new']);
    });

    test('drops community deals no longer approved', () {
      final feed = DealFeed(generatedAt: now, deals: [
        feedDeal('community:gone', source: DealSource.community, firstSeen: first),
      ]);
      final (out, _) = applyCommunity(feed, approved: const [], now: now);
      expect(out.deals, isEmpty);
    });

    test('without an approved list (Firestore down) community deals stay', () {
      final feed = DealFeed(generatedAt: now, deals: [
        feedDeal('community:a', source: DealSource.community, firstSeen: first),
      ]);
      final (out, added) = applyCommunity(feed, now: now);
      expect(out.deals.single.id, 'community:a');
      expect(added, isEmpty);
    });

    test('sets report counts, clears old ones, and re-sorts', () {
      final feed = DealFeed(generatedAt: now, deals: [
        feedDeal('a').copyWith(reportsOk: 2),
        feedDeal('b'),
      ]);
      final (out, _) = applyCommunity(feed,
          reports: {'a': (ok: 0, gone: 4)}, now: now);
      expect(out.deals.map((d) => d.id), ['b', 'a']);
      expect((out.deals.last.reportsOk, out.deals.last.reportsGone), (0, 4));
    });

    test('without report counts (Firestore down) old counts stay', () {
      final feed = DealFeed(generatedAt: now, deals: [feedDeal('a').copyWith(reportsGone: 3)]);
      final (out, _) = applyCommunity(feed, now: now);
      expect(out.deals.single.reportsGone, 3);
    });

    test('approved deals long past their end date are left out, like scraped ones', () {
      final old = Deal(
        id: 'community:old',
        brandId: 'highlands',
        source: DealSource.community,
        title: 'x',
        type: DealType.bogo,
        validTo: DateTime(2026, 11, 1),
      );
      final (out, added) = applyCommunity(DealFeed(generatedAt: now, deals: const []),
          approved: [old], now: now);
      expect(out.deals, isEmpty);
      expect(added, isEmpty);
    });

    test('keeps when each source was last read', () {
      final feed = DealFeed(generatedAt: now, deals: const [], sourcesCheckedAt: {'momo': first});
      final (out, _) = applyCommunity(feed, approved: const [], now: now);
      expect(out.sourcesCheckedAt, {'momo': first});
    });
  });
}
