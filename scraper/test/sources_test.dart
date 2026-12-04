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

  group('Techcombank', () {
    const offer = 'https://techcombank.com/khach-hang-ca-nhan/uu-dai/'
        'uu-dai-13k-khi-thanh-toan-bang-the-techcombank-visa-tai-starbucks';

    test('reads brand offers from the sitemap, description first', () async {
      final f = FakeFetcher({
        TechcombankSource.sitemapUrl.toString(): fixture('techcombank_sitemap.xml'),
        offer: fixture('techcombank_offer.html'),
      });
      final deals = await TechcombankSource().fetch(ctx(f));

      // Only offer pages naming a brand are opened (the second Starbucks
      // offer is missing from the fake site and skipped).
      expect(f.requested, hasLength(3));
      expect(f.requested.where((u) => u.contains('china-airlines')), isEmpty);
      expect(f.requested.where((u) => u.contains('highlands-gioi-thieu')), isEmpty);
      final d = deals.single;
      expect(d.id, 'techcombank:uu-dai-13k-khi-thanh-toan-bang-the-techcombank-visa-tai-starbucks:starbucks');
      expect(d.source, DealSource.techcombank);
      expect(d.title, startsWith('Giảm 25,000VND'));
      expect(d.type, DealType.amountOff);
      expect(d.amountOff, 25000);
      expect(d.validTo, DateTime(2026, 9, 30));
      expect(d.payments, {PaymentMethod.techcombank});
      expect(d.imageUrl, startsWith('https://techcombank.com/content/dam/'));
    });

    test('known offers are not opened again', () async {
      final f = FakeFetcher({
        TechcombankSource.sitemapUrl.toString(): fixture('techcombank_sitemap.xml'),
      });
      final known = {
        for (final slug in [
          'uu-dai-13k-khi-thanh-toan-bang-the-techcombank-visa-tai-starbucks',
          'uu-dai-mua-do-uong-tai-starbucks-voi-the-thanh-toan-eco',
        ])
          'techcombank:$slug:starbucks': Deal(
              id: 'techcombank:$slug:starbucks',
              brandId: 'starbucks',
              source: DealSource.techcombank,
              title: '',
              type: DealType.other),
      };
      // The eco offer's slug is longer in the sitemap; only exact ids count.
      await TechcombankSource().fetch(ctx(f, known: known));
      expect(f.requested.where((u) => u.contains('uu-dai-13k')), isEmpty);
    });
  });

  group('ACB', () {
    const offer = 'https://acb.com.vn/uu-dai-the/'
        'starbucks-x-acb-mot-cham-giam-ngay-40000-vnd-cho-combo-breakfast';

    test('follows the sitemap index and reads the embedded offer', () async {
      final f = FakeFetcher({
        AcbSource.sitemapUrl.toString():
            '<sitemapindex><sitemap><loc>https://acb.com.vn/sitemap-0.xml</loc></sitemap></sitemapindex>',
        'https://acb.com.vn/sitemap-0.xml': fixture('acb_sitemap.xml'),
        offer: fixture('acb_offer.html'),
      });
      final c = ScrapeContext(
          fetcher: f, known: const {}, now: DateTime(2026, 10, 1), log: (_) {});
      final deals = await AcbSource().fetch(c);

      // The ACB Rewards page and the airline offer are not opened.
      expect(f.requested, [
        AcbSource.sitemapUrl.toString(),
        'https://acb.com.vn/sitemap-0.xml',
        offer,
      ]);
      final d = deals.single;
      expect(d.id, 'acb:starbucks-x-acb-mot-cham-giam-ngay-40000-vnd-cho-combo-breakfast:starbucks');
      expect(d.title, 'Starbucks x ACB: một chạm giảm ngay 40.000 VND cho combo breakfast');
      expect(d.summary, contains('Combo Breakfast'));
      expect(d.amountOff, 40000);
      expect(d.validFrom, DateTime(2026, 9, 8));
      expect(d.validTo, DateTime(2026, 11, 5));
      expect(d.payments, {PaymentMethod.acb});
    });

    test('offers that ended long ago are dropped', () async {
      final f = FakeFetcher({
        AcbSource.sitemapUrl.toString(): fixture('acb_sitemap.xml'),
        offer: fixture('acb_offer.html'),
      });
      expect(await AcbSource().fetch(ctx(f)), isEmpty); // ctx is 29/11/2026
    });
  });

  group('VNPAY', () {
    const post = 'https://vnpay.vn/ghe-phuc-long-giam-15k-vnpay-qr-0zthzie38txg';

    test('reads recent drink posts from the sitemap', () async {
      final f = FakeFetcher({
        VnpaySource.sitemapUrl.toString(): fixture('vnpay_sitemap.xml'),
        post: fixture('vnpay_post.html'),
      });
      final deals = await VnpaySource().fetch(ctx(f));

      // The 2020 Phúc Long coupon is too old and the instalment post is not
      // about drinks; the ice-cream & milk-tea post is tried (404 here).
      expect(f.requested, unorderedEquals([
        VnpaySource.sitemapUrl.toString(),
        post,
        'https://vnpay.vn/ru-ban-an-kem-tra-sua-giam-15k-vnpay-0li82g9xjc3d',
      ]));
      final d = deals.single;
      expect(d.id, 'vnpay:ghe-phuc-long-giam-15k-vnpay-qr-0zthzie38txg:phuclong');
      expect(d.title, 'Ghé Phúc Long, nhận ưu đãi 15.000 đồng khi thanh toán bằng VNPAY-QR');
      expect(d.type, DealType.amountOff);
      expect(d.amountOff, 15000);
      expect(d.minOrder, 120000);
      expect(d.codes, ['VNPAYPL26']);
      expect(d.validTo, DateTime(2026, 12, 31));
      expect(d.publishedAt, DateTime(2026, 8, 28));
      expect(d.payments, {PaymentMethod.vnpay});
    });
  });

  test('readableTitle fixes ALL CAPS but keeps names', () {
    expect(readableTitle('PHÚC LONG GIẢM 20K KHI THANH TOÁN QUA VNPAY'),
        'Phúc Long giảm 20k khi thanh toán qua VNPAY');
    expect(readableTitle('Highlands mua 1 tặng 1'), 'Highlands mua 1 tặng 1');
  });
}

