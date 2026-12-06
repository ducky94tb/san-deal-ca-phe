import 'dart:convert';

import 'package:deal_core/deal_core.dart';

import 'source.dart';

/// MoMo's public promo news (www.momo.vn/tin-tuc/khuyen-mai). The category
/// page lists the newest posts; each post page carries the full terms and
/// the promo codes with their expiry. MoMo posts a promo every day or two
/// and the first page holds 8, so a few runs a day catch every new post.
///
/// `/tim-kiem` (search) is disallowed by robots.txt, so it is not used.
class MomoSource extends PromoSource {
  MomoSource({this.seedUrls = const []});

  static final base = Uri.parse('https://www.momo.vn');
  static final listingUrl = base.resolve('/tin-tuc/khuyen-mai');

  /// Extra post URLs to read every run (e.g. older posts worth backfilling).
  final List<String> seedUrls;

  @override
  String get name => 'momo';

  @override
  Future<List<Deal>> fetch(ScrapeContext ctx) async {
    final listing = parseMomoListing(await ctx.fetcher.get(listingUrl));
    final links = <int, String>{
      for (final item in listing)
        if (ctx.brandsIn('${item.title} ${item.summary}').isNotEmpty)
          item.id: item.link,
    };
    for (final seed in seedUrls) {
      final id = int.tryParse(RegExp(r'-(\d+)/?$').firstMatch(seed)?[1] ?? '');
      if (id != null) links.putIfAbsent(id, () => Uri.parse(seed).path);
    }

    final deals = <Deal>[];
    for (final MapEntry(key: id, value: link) in links.entries) {
      if (ctx.knows('momo:$id')) continue;
      try {
        final post = parseMomoArticle(await ctx.fetcher.get(base.resolve(link)));
        if (post == null) continue;
        deals.addAll(momoDeals(post, ctx.brandsIn('${post.title} ${post.summary}')));
      } catch (e) {
        ctx.log('momo: skip $link: $e');
      }
    }
    return deals;
  }
}

class MomoListItem {
  MomoListItem(this.id, this.title, this.summary, this.link);
  final int id;
  final String title, summary, link;
}

class MomoPost {
  MomoPost({
    required this.id,
    required this.title,
    required this.summary,
    required this.bodyHtml,
    required this.link,
    this.imageUrl,
    this.publishedAt,
    this.codes = const [],
    this.codesExpireAt,
  });

  final int id;
  final String title, summary, bodyHtml, link;
  final String? imageUrl;
  final DateTime? publishedAt;
  final List<String> codes;
  final DateTime? codesExpireAt;
}

Map<String, Object?>? _nextData(String html) {
  final m = RegExp(
    r'<script id="__NEXT_DATA__"[^>]*>([\s\S]*?)</script>',
  ).firstMatch(html);
  if (m == null) return null;
  return (jsonDecode(m[1]!) as Map).cast<String, Object?>();
}

Object? _at(Object? o, List<Object> path) {
  for (final key in path) {
    if (o is Map && key is String) {
      o = o[key];
    } else if (o is List && key is int && key < o.length) {
      o = o[key];
    } else {
      return null;
    }
  }
  return o;
}

List<MomoListItem> parseMomoListing(String html) {
  final data = _at(_nextData(html), ['props', 'pageProps', 'dataHomePost', 'Data']);
  final out = <MomoListItem>[];
  final seen = <int>{};
  for (final list in ['Lists', 'ListFeatured', 'ListTopView']) {
    for (final item in (_at(data, [list, 'Items']) as List?) ?? const []) {
      final m = (item as Map).cast<String, Object?>();
      final id = (m['Id'] as num?)?.toInt();
      if (id == null || !seen.add(id)) continue;
      out.add(MomoListItem(
        id,
        m['Title'] as String? ?? '',
        m['ShortContent'] as String? ?? '',
        m['Link'] as String? ?? '',
      ));
    }
  }
  return out;
}

MomoPost? parseMomoArticle(String html) {
  final d = _at(_nextData(html), ['props', 'pageProps', 'dataPostDetail', 'Data']);
  if (d is! Map) return null;
  final codes = <String>[];
  DateTime? expires;
  for (final c in (_at(d, ['PromotionConfig', 'PromotionCodes']) as List?) ?? const []) {
    final code = (c as Map)['Code'] as String?;
    if (code != null && code.isNotEmpty) codes.add(code.trim());
    final exp = DateTime.tryParse(c['ExpiredDate'] as String? ?? '');
    if (exp != null && (expires == null || exp.isAfter(expires))) {
      expires = DateTime(exp.year, exp.month, exp.day);
    }
  }
  return MomoPost(
    id: (d['Id'] as num).toInt(),
    title: d['Title'] as String? ?? '',
    summary: d['Short'] as String? ?? '',
    bodyHtml: d['Content'] as String? ?? '',
    link: d['Link'] as String? ?? '',
    imageUrl: d['Avatar'] as String?,
    publishedAt: _vnDate(d['PublishDate'] as String?),
    codes: codes,
    codesExpireAt: expires,
  );
}

DateTime? _vnDate(String? s) {
  if (s == null) return null;
  final m = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})').firstMatch(s);
  if (m != null) return DateTime(int.parse(m[3]!), int.parse(m[2]!), int.parse(m[1]!));
  return DateTime.tryParse(s);
}

List<Deal> momoDeals(MomoPost post, List<Brand> brands) {
  final deals = buildDeals(
    idPrefix: 'momo:${post.id}',
    brands: brands,
    source: DealSource.momo,
    title: post.title,
    summary: post.summary,
    body: htmlToText(post.bodyHtml),
    url: MomoSource.base.resolve(post.link).toString(),
    imageUrl: post.imageUrl,
    publishedAt: post.publishedAt,
    extraCodes: post.codes,
    extraValidTo: post.codesExpireAt,
  );
  // Every MoMo promo is paid through MoMo; keep a narrower method if found.
  return [
    for (final d in deals)
      d.payments.isEmpty ? _withPayments(d, {PaymentMethod.momo}) : d,
  ];
}

Deal _withPayments(Deal d, Set<PaymentMethod> p) =>
    Deal.fromJson({...d.toJson(), 'payments': [for (final m in p) m.name]});
