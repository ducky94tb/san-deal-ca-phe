import 'brands.dart';
import 'format.dart';

enum DealType {
  /// Free drink/item (0đ, "miễn phí", "tặng 1 ly"...).
  freeItem('Miễn phí'),

  /// Buy one get one, or buy N get M.
  bogo('Mua 1 tặng 1'),

  /// Fixed amount off, e.g. "giảm 35.000đ cho hoá đơn từ 99.000đ".
  amountOff('Giảm tiền'),

  /// Percentage off, usually with a cap ("giảm 50% tối đa 30.000đ").
  percentOff('Giảm %'),
  freeship('Freeship'),
  other('Ưu đãi khác');

  const DealType(this.label);
  final String label;

  static DealType byName(String name) =>
      values.firstWhere((t) => t.name == name, orElse: () => other);
}

enum DealSource {
  momo('MoMo'),
  vpbank('VPBank'),
  skyjoy('SkyJoy'),
  techcombank('Techcombank'),
  acb('ACB'),
  vnpay('VNPAY'),

  /// Sent in by users through the app and approved by hand.
  community('Cộng đồng'),
  manual('Tự thêm');

  const DealSource(this.label);
  final String label;

  static DealSource byName(String name) =>
      values.firstWhere((s) => s.name == name, orElse: () => manual);
}

/// One promotion for one brand, normalised from any source.
class Deal {
  const Deal({
    required this.id,
    required this.brandId,
    required this.source,
    required this.title,
    required this.type,
    this.summary = '',
    this.url,
    this.imageUrl,
    this.amountOff,
    this.percentOff,
    this.maxDiscount,
    this.minOrder,
    this.codes = const [],
    this.payments = const {},
    this.validFrom,
    this.validTo,
    this.publishedAt,
    this.firstSeenAt,
    this.note,
    this.reportsOk = 0,
    this.reportsGone = 0,
  });

  /// Stable id: `<source>:<source-specific id>`.
  final String id;
  final String brandId;
  final DealSource source;
  final String title;
  final String summary;
  final String? url;
  final String? imageUrl;
  final DealType type;

  /// VND off for [DealType.amountOff].
  final int? amountOff;
  final int? percentOff;

  /// Cap for [DealType.percentOff], in VND.
  final int? maxDiscount;

  /// Minimum bill in VND for the deal to apply.
  final int? minOrder;
  final List<String> codes;

  /// Payment methods of which at least one is required. Empty: anyone.
  final Set<PaymentMethod> payments;
  final DateTime? validFrom;
  final DateTime? validTo;
  final DateTime? publishedAt;

  /// When the scraper (or the user) first saw this deal.
  final DateTime? firstSeenAt;

  /// Free-text note for manually added deals.
  final String? note;

  /// Recent "still works" / "code is gone" reports from users.
  final int reportsOk;
  final int reportsGone;

  Brand? get brand => Brands.byId(brandId);

  /// Best-case VND saved, when it can be stated in money.
  int? get valueVnd => switch (type) {
        DealType.amountOff => amountOff,
        DealType.percentOff => maxDiscount,
        _ => null,
      };

  Deal copyWith({DateTime? firstSeenAt, int? reportsOk, int? reportsGone}) => Deal(
        id: id,
        brandId: brandId,
        source: source,
        title: title,
        type: type,
        summary: summary,
        url: url,
        imageUrl: imageUrl,
        amountOff: amountOff,
        percentOff: percentOff,
        maxDiscount: maxDiscount,
        minOrder: minOrder,
        codes: codes,
        payments: payments,
        validFrom: validFrom,
        validTo: validTo,
        publishedAt: publishedAt,
        firstSeenAt: firstSeenAt ?? this.firstSeenAt,
        note: note,
        reportsOk: reportsOk ?? this.reportsOk,
        reportsGone: reportsGone ?? this.reportsGone,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'brand': brandId,
        'source': source.name,
        'title': title,
        if (summary.isNotEmpty) 'summary': summary,
        if (url != null) 'url': url,
        if (imageUrl != null) 'imageUrl': imageUrl,
        'type': type.name,
        // For readers without this package (the home-screen widgets).
        'headline': dealHeadline(this),
        if (amountOff != null) 'amountOff': amountOff,
        if (percentOff != null) 'percentOff': percentOff,
        if (maxDiscount != null) 'maxDiscount': maxDiscount,
        if (minOrder != null) 'minOrder': minOrder,
        if (codes.isNotEmpty) 'codes': codes,
        if (payments.isNotEmpty)
          'payments': (payments.map((p) => p.name).toList()..sort()),
        if (validFrom != null) 'validFrom': _date(validFrom!),
        if (validTo != null) 'validTo': _date(validTo!),
        if (publishedAt != null) 'publishedAt': publishedAt!.toIso8601String(),
        if (firstSeenAt != null) 'firstSeenAt': firstSeenAt!.toIso8601String(),
        if (note != null && note!.isNotEmpty) 'note': note,
        if (reportsOk > 0) 'reportsOk': reportsOk,
        if (reportsGone > 0) 'reportsGone': reportsGone,
      };

  factory Deal.fromJson(Map<String, Object?> j) => Deal(
        id: j['id'] as String,
        brandId: j['brand'] as String,
        source: DealSource.byName(j['source'] as String? ?? ''),
        title: j['title'] as String,
        summary: j['summary'] as String? ?? '',
        url: j['url'] as String?,
        imageUrl: j['imageUrl'] as String?,
        type: DealType.byName(j['type'] as String? ?? ''),
        amountOff: (j['amountOff'] as num?)?.toInt(),
        percentOff: (j['percentOff'] as num?)?.toInt(),
        maxDiscount: (j['maxDiscount'] as num?)?.toInt(),
        minOrder: (j['minOrder'] as num?)?.toInt(),
        codes: [...?(j['codes'] as List?)?.cast<String>()],
        payments: {
          for (final p in (j['payments'] as List?) ?? const [])
            if (PaymentMethod.byName(p as String) case final m?) m,
        },
        validFrom: _parse(j['validFrom']),
        validTo: _parse(j['validTo']),
        publishedAt: _parse(j['publishedAt']),
        firstSeenAt: _parse(j['firstSeenAt']),
        note: j['note'] as String?,
        reportsOk: (j['reportsOk'] as num?)?.toInt() ?? 0,
        reportsGone: (j['reportsGone'] as num?)?.toInt() ?? 0,
      );

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime? _parse(Object? v) =>
      v is String ? DateTime.tryParse(v) : null;
}

/// The published feed the app downloads.
class DealFeed {
  const DealFeed({
    required this.generatedAt,
    required this.deals,
    this.sourcesCheckedAt = const {},
  });

  final DateTime generatedAt;
  final List<Deal> deals;

  /// When each source last ran successfully. The scraper uses it to read
  /// slow-changing sites (bank sitemaps) every few hours, not every run.
  final Map<String, DateTime> sourcesCheckedAt;

  Map<String, Object?> toJson() => {
        'version': 1,
        'generatedAt': generatedAt.toUtc().toIso8601String(),
        if (sourcesCheckedAt.isNotEmpty)
          'sourcesCheckedAt': {
            for (final e in sourcesCheckedAt.entries)
              e.key: e.value.toUtc().toIso8601String(),
          },
        'deals': [for (final d in deals) d.toJson()],
      };

  factory DealFeed.fromJson(Map<String, Object?> j) => DealFeed(
        generatedAt:
            DateTime.tryParse(j['generatedAt'] as String? ?? '') ?? DateTime(2000),
        deals: [
          for (final d in (j['deals'] as List? ?? const []))
            Deal.fromJson((d as Map).cast<String, Object?>()),
        ],
        sourcesCheckedAt: {
          for (final e in ((j['sourcesCheckedAt'] as Map?) ?? const {}).entries)
            if (DateTime.tryParse('${e.value}') case final t?) '${e.key}': t,
        },
      );
}
