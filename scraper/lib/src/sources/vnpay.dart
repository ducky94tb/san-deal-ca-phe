import 'package:deal_core/deal_core.dart';

import 'source.dart';
import 'vpbank.dart' show parseSitemap;

/// VNPAY promo news (`vnpay.vn/<slug>`), found through the public sitemap.
/// Posts updated within [maxAge] are read when the URL names a tracked brand
/// or a drink word; the brand is then taken from the post itself.
class VnpaySource extends PromoSource {
  VnpaySource({this.maxAge = const Duration(days: 120)});

  static final sitemapUrl = Uri.parse('https://vnpay.vn/sitemap.xml');
  static final _drinkSlug =
      RegExp(r'(^|-)(ca-phe|caphe|cafe|coffee|tra-sua|do-uong|milk-tea)(-|$)');
  final Duration maxAge;

  @override
  String get name => 'vnpay';

  @override
  Duration get minInterval => const Duration(hours: 6);

  @override
  Future<List<Deal>> fetch(ScrapeContext ctx) async {
    final deals = <Deal>[];
    for (final e in parseSitemap(await ctx.fetcher.get(sitemapUrl))) {
      if (e.url.host != 'vnpay.vn' || e.url.pathSegments.length != 1) continue;
      if (e.lastmod == null || ctx.now.difference(e.lastmod!) > maxAge) continue;
      final slug = lastSegment(e.url).toLowerCase();
      final named = ctx.brandsIn(slug.replaceAll('-', ' '));
      if (named.isEmpty && !_drinkSlug.hasMatch(slug)) continue;
      if (ctx.knows('vnpay:$slug')) continue;
      try {
        final post = parseVnpayPost(await ctx.fetcher.get(e.url));
        var brands = ctx.brandsIn('${post.title}\n${post.summary}');
        if (brands.isEmpty) brands = ctx.brandsIn(post.body);
        if (brands.isEmpty) continue;
        deals.addAll(buildDeals(
          idPrefix: 'vnpay:$slug',
          brands: brands,
          source: DealSource.vnpay,
          title: post.title,
          summary: post.summary,
          body: post.body,
          url: e.url.toString(),
          imageUrl: post.imageUrl,
          publishedAt: post.publishedAt ?? e.lastmod,
          forcedPayments: {PaymentMethod.vnpay},
        ));
      } catch (err) {
        ctx.log('vnpay: skip ${e.url}: $err');
      }
    }
    return deals;
  }
}

class VnpayPost {
  VnpayPost(this.title, this.summary, this.body, this.publishedAt, this.imageUrl);
  final String title, summary, body;
  final DateTime? publishedAt;
  final String? imageUrl;
}

VnpayPost parseVnpayPost(String html) {
  final h1 = RegExp(r'<h1[^>]*>([\s\S]*?)</h1>').firstMatch(html);
  final title = h1 != null ? htmlToText(h1[1]!).trim() : pageTitle(html);
  var text = htmlToText(h1 == null ? html : html.substring(h1.end));
  final end = text.indexOf('Ngày đăng');
  final dateText = end >= 0 ? text.substring(end, (end + 40).clamp(0, text.length)) : '';
  if (end >= 0) text = text.substring(0, end);
  final d = RegExp(r'(\d{1,2})/(\d{1,2})/(\d{4})').firstMatch(dateText);
  return VnpayPost(
    title,
    metaContent(html, 'description') ?? '',
    text.trim(),
    d == null ? null : DateTime(int.parse(d[3]!), int.parse(d[2]!), int.parse(d[1]!)),
    metaContent(html, 'og:image'),
  );
}
