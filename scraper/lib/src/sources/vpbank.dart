import 'package:deal_core/deal_core.dart';

import 'source.dart';

/// VPBank's promo pages (/uu-dai/...), found through the public sitemap.
/// A page is read only when its URL names a tracked brand and it was
/// updated within [maxAge].
class VpbankSource extends PromoSource {
  VpbankSource({this.maxAge = const Duration(days: 365)});

  static final sitemapUrl = Uri.parse('https://www.vpbank.com.vn/sitemap.xml');
  final Duration maxAge;

  @override
  String get name => 'vpbank';

  @override
  Duration get minInterval => const Duration(hours: 6);

  @override
  Future<List<Deal>> fetch(ScrapeContext ctx) async {
    final entries = parseSitemap(await ctx.fetcher.get(sitemapUrl));
    final deals = <Deal>[];
    for (final e in entries) {
      if (!e.url.path.contains('/uu-dai/')) continue;
      if (e.lastmod != null && ctx.now.difference(e.lastmod!) > maxAge) continue;
      final slug = e.url.pathSegments.lastWhere((s) => s.isNotEmpty);
      final brands = ctx.brandsIn(slug.replaceAll('-', ' '));
      if (brands.isEmpty || ctx.knows('vpbank:$slug')) continue;
      try {
        final page = parseVpbankPage(await ctx.fetcher.get(e.url));
        deals.addAll(buildDeals(
          idPrefix: 'vpbank:$slug',
          brands: brands,
          source: DealSource.vpbank,
          title: page.title,
          summary: page.summary,
          body: page.body,
          url: e.url.toString(),
          imageUrl: page.imageUrl,
          publishedAt: e.lastmod,
          forcedPayments: {PaymentMethod.vpbank},
        ));
      } catch (err) {
        ctx.log('vpbank: skip ${e.url}: $err');
      }
    }
    return deals;
  }
}

class SitemapEntry {
  SitemapEntry(this.url, this.lastmod);
  final Uri url;
  final DateTime? lastmod;
}

List<SitemapEntry> parseSitemap(String xml) => [
      for (final m in RegExp(r'<url>([\s\S]*?)</url>').allMatches(xml))
        if (RegExp(r'<loc>\s*([^<\s]+)\s*</loc>').firstMatch(m[1]!) case final loc?)
          SitemapEntry(
            Uri.parse(decodeEntities(loc[1]!)),
            DateTime.tryParse(
              RegExp(r'<lastmod>\s*([^<\s]+)\s*</lastmod>').firstMatch(m[1]!)?[1] ?? '',
            ),
          ),
    ];

class VpbankPage {
  VpbankPage(this.title, this.summary, this.body, this.imageUrl);
  final String title, summary, body;
  final String? imageUrl;
}

String? _meta(String html, String property) {
  final m = RegExp('<meta[^>]+property="${RegExp.escape(property)}"[^>]+content="([^"]*)"')
      .firstMatch(html);
  return m == null ? null : decodeEntities(m[1]!);
}

VpbankPage parseVpbankPage(String html) {
  final title = _meta(html, 'og:title') ??
      decodeEntities(RegExp(r'<title>([\s\S]*?)</title>').firstMatch(html)?[1] ?? '').trim();
  var text = htmlToText(html);
  // Skip site navigation: the promo starts after the breadcrumb.
  final start = text.indexOf('Chi tiết ưu đãi');
  if (start >= 0) text = text.substring(start + 'Chi tiết ưu đãi'.length);
  if (text.length > 8000) text = text.substring(0, 8000);
  final lines = text.split('\n').where((l) => l.trim().length > 60);
  return VpbankPage(
    title,
    lines.isEmpty ? '' : lines.first.trim(),
    text,
    _meta(html, 'og:image'),
  );
}
