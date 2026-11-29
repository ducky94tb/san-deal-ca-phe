import 'package:deal_core/deal_core.dart';

import 'source.dart';

/// SkyJoy (Vietjet loyalty) partner news, via WordPress' public RSS search
/// feed: one request per brand, full post text included.
class SkyjoySource implements PromoSource {
  static Uri feedFor(String keyword) => Uri.parse(
      'https://skyjoy.vietjetair.com/feed/?s=${Uri.encodeQueryComponent(keyword)}');

  @override
  String get name => 'skyjoy';

  @override
  Future<List<Deal>> fetch(ScrapeContext ctx) async {
    final byId = <String, Deal>{};
    for (final brand in ctx.brands) {
      final xml = await ctx.fetcher.get(feedFor(brand.keywords.first));
      for (final item in parseRss(xml)) {
        final deals = skyjoyDeals(item, ctx);
        for (final d in deals) {
          byId[d.id] = d;
        }
      }
    }
    return byId.values.toList();
  }
}

List<Deal> skyjoyDeals(RssItem item, ScrapeContext ctx) {
  final summary = htmlToText(item.descriptionHtml)
      .split('\n')
      .where((l) => !l.startsWith('The post '))
      .join('\n');
  // Only posts whose headline or excerpt is about the brand: the search
  // also matches long posts that mention it in passing.
  final brands = ctx.brandsIn('${item.title} $summary');
  if (brands.isEmpty) return const [];
  final slug = Uri.parse(item.link).pathSegments.lastWhere((s) => s.isNotEmpty,
      orElse: () => item.link);
  return buildDeals(
    idPrefix: 'skyjoy:$slug',
    brands: brands,
    source: DealSource.skyjoy,
    title: _titleCase(item.title),
    summary: summary,
    body: htmlToText(item.contentHtml),
    url: item.link,
    imageUrl: item.imageUrl,
    publishedAt: item.pubDate,
    forcedPayments: {PaymentMethod.skyjoy},
  );
}

/// SkyJoy titles are often ALL CAPS; make them readable.
String _titleCase(String s) {
  final letters = s.replaceAll(RegExp(r'[^A-Za-zÀ-ỹ]'), '');
  if (letters.isEmpty || letters != letters.toUpperCase()) return s;
  final lower = s.toLowerCase();
  return lower.isEmpty ? lower : lower[0].toUpperCase() + lower.substring(1);
}

class RssItem {
  RssItem({
    required this.title,
    required this.link,
    required this.descriptionHtml,
    required this.contentHtml,
    this.pubDate,
    this.imageUrl,
  });

  final String title, link, descriptionHtml, contentHtml;
  final DateTime? pubDate;
  final String? imageUrl;
}

String _tag(String xml, String tag) {
  final m = RegExp('<$tag[^>]*>([\\s\\S]*?)</$tag>').firstMatch(xml);
  if (m == null) return '';
  var v = m[1]!.trim();
  final cdata = RegExp(r'^<!\[CDATA\[([\s\S]*)\]\]>$').firstMatch(v);
  if (cdata != null) return cdata[1]!;
  return decodeEntities(v);
}

List<RssItem> parseRss(String xml) => [
      for (final m in RegExp(r'<item>([\s\S]*?)</item>').allMatches(xml))
        () {
          final it = m[1]!;
          final content = _tag(it, 'content:encoded');
          return RssItem(
            title: decodeEntities(_tag(it, 'title')).trim(),
            link: _tag(it, 'link').trim(),
            descriptionHtml: _tag(it, 'description'),
            contentHtml: content,
            pubDate: parseRfc822(_tag(it, 'pubDate')),
            imageUrl: RegExp(r'<img[^>]+src="([^"]+)"').firstMatch(content)?[1],
          );
        }(),
    ];

const _months = {
  'Jan': 1, 'Feb': 2, 'Mar': 3, 'Apr': 4, 'May': 5, 'Jun': 6, //
  'Jul': 7, 'Aug': 8, 'Sep': 9, 'Oct': 10, 'Nov': 11, 'Dec': 12,
};

/// "Wed, 25 Dec 2024 08:12:57 +0000" -> UTC DateTime.
DateTime? parseRfc822(String s) {
  final m = RegExp(r'(\d{1,2}) (\w{3}) (\d{4}) (\d{2}):(\d{2}):(\d{2})').firstMatch(s);
  final month = m == null ? null : _months[m[2]];
  if (m == null || month == null) return null;
  return DateTime.utc(int.parse(m[3]!), month, int.parse(m[1]!), int.parse(m[4]!),
      int.parse(m[5]!), int.parse(m[6]!));
}
