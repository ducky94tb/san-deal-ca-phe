import 'dart:io';

import 'package:deal_core/deal_core.dart';
import 'package:deal_scraper/deal_scraper.dart';
import 'package:test/test.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

/// Serves fixtures by URL; fails on anything unexpected.
class FakeFetcher implements Fetcher {
  FakeFetcher(this.pages);
  final Map<String, String> pages;
  final requested = <String>[];

  @override
  Future<String> get(Uri url) async {
    requested.add(url.toString());
    final page = pages[url.toString()];
    if (page == null) throw FetchException(url, 404);
    return page;
  }
}

ScrapeContext ctx(Fetcher f, {Map<String, Deal> known = const {}}) => ScrapeContext(
      fetcher: f,
      known: known,
      now: DateTime(2026, 11, 29),
      log: (_) {},
    );

void main() {
  const articleUrl =
      'https://www.momo.vn/tin-tuc/khuyen-mai/highlands-coffee-mua-1-tang-1-phin-sua-da-cuc-hoi-8851';

  group('MoMo', () {
    test('listing keeps every post once', () {
      final items = parseMomoListing(fixture('momo_listing.html'));
      expect(items.first.id, 8851);
      expect(items.map((i) => i.id).toSet().length, items.length);
    });

    test('reads a Highlands post into a deal', () async {
      final f = FakeFetcher({
        MomoSource.listingUrl.toString(): fixture('momo_listing.html'),
        articleUrl: fixture('momo_article.html'),
      });
      final deals = await MomoSource().fetch(ctx(f));

      // Only the Highlands post is opened; other promos are skipped.
      expect(f.requested, [MomoSource.listingUrl.toString(), articleUrl]);
      final d = deals.single;
      expect(d.id, 'momo:8851:highlands');
      expect(d.brandId, 'highlands');
      expect(d.type, DealType.bogo);
      expect(d.codes, ['VTSCF29', 'VTSCF35']);
      expect(d.payments, {PaymentMethod.momoPayLater});
      expect(d.validFrom, DateTime(2026, 6, 15));
      expect(d.validTo, DateTime(2026, 12, 31));
      expect(d.url, articleUrl);
      expect(d.imageUrl, startsWith('https://'));
      expect(isHot(d), isTrue);
    });

    test('does not re-open posts already in the feed', () async {
      final f = FakeFetcher({
        MomoSource.listingUrl.toString(): fixture('momo_listing.html'),
      });
      final known = {
        'momo:8851:highlands': Deal(
          id: 'momo:8851:highlands',
          brandId: 'highlands',
          source: DealSource.momo,
          title: 'x',
          type: DealType.bogo,
        ),
      };
      expect(await MomoSource().fetch(ctx(f, known: known)), isEmpty);
      expect(f.requested, [MomoSource.listingUrl.toString()]);
    });
  });

  group('VPBank', () {
    test('sitemap entries with dates', () {
      final entries = parseSitemap(fixture('vpbank_sitemap.xml'));
      expect(entries, isNotEmpty);
      expect(entries.where((e) => e.lastmod != null), isNotEmpty);
    });

    test('reads recent brand promo pages only', () async {
      final pages = {VpbankSource.sitemapUrl.toString(): fixture('vpbank_sitemap.xml')};
      for (final e in parseSitemap(fixture('vpbank_sitemap.xml'))) {
        pages[e.url.toString()] = fixture('vpbank_page.html');
      }
      final f = FakeFetcher(pages);
      final deals = await VpbankSource().fetch(ctx(f));

      final opened = f.requested.skip(1).toList();
      expect(opened, isNotEmpty);
      expect(opened.every((u) => u.contains('/uu-dai/')), isTrue);
      expect(opened.any((u) => u.contains('katinat')), isFalse,
          reason: 'Katinat is not a tracked brand');
      final d = deals.firstWhere((d) => d.id.contains('vpbank-highlands-coffee-bankrista'));
      expect(d.title, contains('Highlands'));
      expect(d.payments, {PaymentMethod.vpbank});
      expect(d.validFrom, DateTime(2025, 12, 9));
      expect(d.validTo, DateTime(2026, 1, 31));
    });
  });

  group('SkyJoy', () {
    test('RSS items', () {
      final items = parseRss(fixture('skyjoy_feed.xml'));
      expect(items, hasLength(2));
      expect(items.first.title, contains('MUA 1 TẶNG 1'));
      expect(items.first.pubDate, DateTime.utc(2024, 12, 25, 8, 12, 57));
    });

    test('buy-one-get-one post becomes a SkyJoy deal', () {
      final item = parseRss(fixture('skyjoy_feed.xml')).first;
      final d = skyjoyDeals(item, ctx(FakeFetcher({}))).single;
      expect(d.brandId, 'highlands');
      expect(d.type, DealType.bogo);
      expect(d.payments, {PaymentMethod.skyjoy});
      expect(d.title, startsWith('Chỉ 1 skypoint'));
    });
  });
}
