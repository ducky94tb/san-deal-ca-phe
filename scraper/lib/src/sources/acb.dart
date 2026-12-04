import 'dart:convert';

import 'package:deal_core/deal_core.dart';

import 'source.dart';
import 'vpbank.dart' show parseSitemap;

/// ACB card offers (/uu-dai-the/...), found through the public sitemap
/// index. Only pages whose URL names a tracked brand are read; their content
/// comes from the page's embedded Next.js data.
class AcbSource extends PromoSource {
  AcbSource({this.maxAge = const Duration(days: 365)});

  static final sitemapUrl = Uri.parse('https://acb.com.vn/sitemap.xml');
  final Duration maxAge;

  @override
  String get name => 'acb';

  @override
  Duration get minInterval => const Duration(hours: 6);

  @override
  Future<List<Deal>> fetch(ScrapeContext ctx) async {
    var xml = await ctx.fetcher.get(sitemapUrl);
    final entries = parseSitemap(xml);
    if (xml.contains('<sitemapindex')) {
      for (final child in RegExp(r'<loc>\s*([^<\s]+)\s*</loc>').allMatches(xml).take(5)) {
        entries.addAll(parseSitemap(await ctx.fetcher.get(Uri.parse(child[1]!))));
      }
    }
    final deals = <Deal>[];
    for (final e in entries) {
      if (!e.url.path.startsWith('/uu-dai-the/')) continue;
      if (e.lastmod != null && ctx.now.difference(e.lastmod!) > maxAge) continue;
      final slug = lastSegment(e.url);
      final brands = ctx.brandsIn(slug.replaceAll('-', ' '));
      if (brands.isEmpty || ctx.knows('acb:$slug')) continue;
      try {
        final o = parseAcbOffer(await ctx.fetcher.get(e.url));
        if (o.validTo != null && o.validTo!.isBefore(ctx.now.subtract(const Duration(days: 7)))) {
          continue; // long over; the pipeline would drop it anyway
        }
        deals.addAll(buildDeals(
          idPrefix: 'acb:$slug',
          brands: brands,
          source: DealSource.acb,
          title: readableTitle(o.title, brands: ctx.brands),
          summary: o.summary,
          body: o.body,
          url: e.url.toString(),
          imageUrl: o.imageUrl,
          publishedAt: o.publishedAt,
          extraValidTo: o.validTo,
          forcedPayments: {PaymentMethod.acb},
        ));
      } catch (err) {
        ctx.log('acb: skip ${e.url}: $err');
      }
    }
    return deals;
  }
}

class AcbOffer {
  AcbOffer(this.title, this.summary, this.body, this.validTo, this.publishedAt, this.imageUrl);
  final String title, summary, body;
  final DateTime? validTo, publishedAt;
  final String? imageUrl;
}

AcbOffer parseAcbOffer(String html) {
  final props = ((nextData(html)?['props'] as Map?)?['pageProps'] as Map?) ?? const {};
  final detail = (props['detail'] as Map?) ?? const {};
  var summary = '';
  final body = StringBuffer();
  for (final b in (props['blocks'] as List?) ?? const []) {
    var form = (b as Map)['formdata'];
    if (form is String) form = jsonDecode(form);
    if (form is! Map) continue;
    final heading = '${form['title'] ?? ''}'.trim();
    final text = [
      for (final item in (form['list'] as List?) ?? const [])
        if (item is Map && item['desc'] != null) htmlToText('${item['desc']}').trim(),
    ].where((t) => t.isNotEmpty).join('\n');
    if (text.isEmpty) continue;
    final key = fold(heading).replaceAll(RegExp(r'\s+'), ' ');
    if (key.contains('noi dung uu dai') && summary.isEmpty) summary = text;
    body.writeln(heading.isEmpty ? text : '$heading: $text');
  }
  DateTime? day(Object? v) {
    final t = DateTime.tryParse('${v ?? ''}'.replaceFirst(' ', 'T').replaceFirst(RegExp(r'\+07$'), '+07:00'));
    return t == null ? null : DateTime(t.toLocal().year, t.toLocal().month, t.toLocal().day);
  }

  final title = '${detail['title'] ?? ''}'.trim();
  return AcbOffer(
    title.isEmpty ? pageTitle(html) : title,
    summary.length > 400 ? '${summary.substring(0, 400)}…' : summary,
    body.toString(),
    day(detail['published_end']),
    day(detail['created_at']),
    metaContent(html, 'og:image'),
  );
}
