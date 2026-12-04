import 'dart:convert';

import 'package:deal_core/deal_core.dart';

import 'source.dart';
import 'vpbank.dart' show parseSitemap;

/// Techcombank card offers (/khach-hang-ca-nhan/uu-dai/...), found through
/// the public sitemap. Only pages whose URL names a tracked brand are read.
/// Each offer page embeds its own details (description, expiry, image) in a
/// `data-cf` attribute, so no API is called.
class TechcombankSource extends PromoSource {
  TechcombankSource({this.maxAge = const Duration(days: 365)});

  static final sitemapUrl =
      Uri.parse('https://techcombank.com/vn.sitemap.vi-sitemap.xml');
  static const _offerPath = '/khach-hang-ca-nhan/uu-dai/';
  final Duration maxAge;

  @override
  String get name => 'techcombank';

  @override
  Duration get minInterval => const Duration(hours: 6);

  @override
  Future<List<Deal>> fetch(ScrapeContext ctx) async {
    final deals = <Deal>[];
    for (final e in parseSitemap(await ctx.fetcher.get(sitemapUrl))) {
      if (!e.url.path.startsWith(_offerPath)) continue;
      if (e.lastmod != null && ctx.now.difference(e.lastmod!) > maxAge) continue;
      final slug = lastSegment(e.url);
      final brands = ctx.brandsIn(slug.replaceAll('-', ' '));
      if (brands.isEmpty || ctx.knows('techcombank:$slug')) continue;
      try {
        final o = parseTechcombankOffer(await ctx.fetcher.get(e.url));
        deals.addAll(buildDeals(
          idPrefix: 'techcombank:$slug',
          brands: brands,
          source: DealSource.techcombank,
          // The embedded description is kept current; the page title can be
          // stale (title "13k", description "25,000VND"), so it leads.
          title: o.description.isNotEmpty ? o.description : o.title,
          summary: o.description.isNotEmpty ? o.title : '',
          url: e.url.toString(),
          imageUrl: o.imageUrl,
          publishedAt: e.lastmod,
          extraValidTo: o.expiry,
          forcedPayments: {PaymentMethod.techcombank},
        ));
      } catch (err) {
        ctx.log('techcombank: skip ${e.url}: $err');
      }
    }
    return deals;
  }
}

class TechcombankOffer {
  TechcombankOffer(this.title, this.description, this.expiry, this.imageUrl);
  final String title, description;
  final DateTime? expiry;
  final String? imageUrl;
}

TechcombankOffer parseTechcombankOffer(String html) {
  final title = pageTitle(html).replaceFirst(RegExp(r'\s*\|\s*Techcombank\s*$'), '');
  final cf = RegExp(r"data-cf='([^']*)'").firstMatch(html);
  if (cf == null) throw const FormatException('no offer details (data-cf)');
  final detail = ((jsonDecode(decodeEntities(cf[1]!)) as Map)['detail'] as Map?) ?? const {};
  final expiry = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})')
      .firstMatch('${detail['expiryDate'] ?? ''}');
  final thumb = detail['thumbnail'] as String?;
  return TechcombankOffer(
    title,
    htmlToText('${detail['description'] ?? ''}').trim(),
    expiry == null
        ? null
        : DateTime(int.parse(expiry[3]!), int.parse(expiry[2]!), int.parse(expiry[1]!)),
    thumb == null || thumb.isEmpty
        ? metaContent(html, 'og:image')
        : Uri.parse('https://techcombank.com').resolve(thumb).toString(),
  );
}
