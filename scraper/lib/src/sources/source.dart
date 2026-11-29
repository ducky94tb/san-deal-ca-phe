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
