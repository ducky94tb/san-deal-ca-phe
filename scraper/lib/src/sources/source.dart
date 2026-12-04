import 'dart:convert';

import 'package:deal_core/deal_core.dart';

import '../fetcher.dart';

/// What every source gets for one run.
class ScrapeContext {
  ScrapeContext({
    required this.fetcher,
    required this.known,
    required this.now,
    this.brands = Brands.all,
    this.log = print,
  });

  final Fetcher fetcher;

  /// Deals from the previous feed, by id. Sources skip re-fetching detail
  /// pages for ids they already know.
  final Map<String, Deal> known;
  final DateTime now;
  final List<Brand> brands;
  final void Function(String) log;

  List<Brand> brandsIn(String text) =>
      brands.where((b) => b.matches(text)).toList();

  /// True when every deal id for [prefix] (one per brand) is already known.
  bool knows(String prefix) => known.keys.any((k) => k.startsWith('$prefix:'));
}

abstract class PromoSource {
  String get name;

  /// Shortest time between two reads of this source. Sites that change
  /// slowly (bank sitemaps) are read every few hours, not every run.
  Duration get minInterval => Duration.zero;

  /// Returns the deals this source can see right now. Deals the source no
  /// longer lists are kept by the pipeline from the previous feed.
  Future<List<Deal>> fetch(ScrapeContext ctx);
}

/// Builds one deal per brand for a promo page.
List<Deal> buildDeals({
  required String idPrefix,
  required List<Brand> brands,
  required DealSource source,
  required String title,
  String summary = '',
  String body = '',
  String? url,
  String? imageUrl,
  DateTime? publishedAt,
  List<String> extraCodes = const [],
  DateTime? extraValidTo,
  Set<PaymentMethod> forcedPayments = const {},
}) {
  final p = parsePromo(
    title: title,
    summary: summary,
    body: body,
    contextYear: publishedAt?.year,
  );
  final codes = [...extraCodes, ...p.codes.where((c) => !extraCodes.contains(c))];
  return [
    for (final b in brands)
      Deal(
        id: '$idPrefix:${b.id}',
        brandId: b.id,
        source: source,
        title: title.trim(),
        summary: summary.trim(),
        url: url,
        imageUrl: imageUrl,
        type: p.type,
        amountOff: p.amountOff,
        percentOff: p.percentOff,
        maxDiscount: p.maxDiscount,
        minOrder: p.minOrder,
        codes: codes,
        payments: forcedPayments.isNotEmpty ? forcedPayments : p.payments,
        validFrom: p.validFrom,
        validTo: p.validTo ?? extraValidTo,
        publishedAt: publishedAt,
      ),
  ];
}

/// Last non-empty path segment of [url].
String lastSegment(Uri url) =>
    url.pathSegments.lastWhere((s) => s.isNotEmpty, orElse: () => url.path);

/// Titles written ALL CAPS ("STARBUCKS x ACB: MỘT CHẠM GIẢM NGAY…") in
/// sentence case, keeping brand names and common acronyms as written.
String readableTitle(String s, {List<Brand> brands = Brands.all}) {
  final letters = s.replaceAll(RegExp(r'[^A-Za-zÀ-ỹ]'), '');
  if (letters.isEmpty) return s;
  final upper = letters.split('').where((c) => c != c.toLowerCase()).length;
  if (upper / letters.length < 0.8) return s;
  var out = s.toLowerCase();
  out = out[0].toUpperCase() + out.substring(1);
  for (final word in [..._acronyms, for (final b in brands) b.name]) {
    out = out.replaceAll(
        RegExp('(?<![\\p{L}])${RegExp.escape(word.toLowerCase())}(?![\\p{L}])',
            unicode: true, caseSensitive: false),
        word);
  }
  return out;
}

const _acronyms = [
  'ACB', 'VND', 'VNĐ', 'QR', 'VNPAY', 'VPBank', 'Techcombank', 'MoMo', //
  'SkyJoy', 'ZaloPay', 'ShopeePay', 'Visa', 'Mastercard', 'JCB', 'Apple Pay', 'Google Pay',
];

/// The JSON a Next.js page embeds in `<script id="__NEXT_DATA__">`.
Map<String, Object?>? nextData(String html) {
  final m = RegExp(r'<script id="__NEXT_DATA__"[^>]*>([\s\S]*?)</script>').firstMatch(html);
  if (m == null) return null;
  return (jsonDecode(m[1]!) as Map).cast<String, Object?>();
}

/// `content` of `<meta property|name="key">`.
String? metaContent(String html, String key) {
  final m = RegExp('<meta[^>]+(?:property|name)="${RegExp.escape(key)}"[^>]+content="([^"]*)"')
      .firstMatch(html);
  return m == null ? null : decodeEntities(m[1]!);
}

String pageTitle(String html) =>
    decodeEntities(RegExp(r'<title>([\s\S]*?)</title>').firstMatch(html)?[1] ?? '').trim();
