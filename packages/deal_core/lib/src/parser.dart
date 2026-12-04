import 'brands.dart';
import 'deal.dart';
import 'text.dart';

/// What could be read out of a promo's copy.
class ParsedPromo {
  ParsedPromo({
    required this.type,
    this.amountOff,
    this.percentOff,
    this.maxDiscount,
    this.minOrder,
    this.codes = const [],
    this.payments = const {},
    this.validFrom,
    this.validTo,
  });

  final DealType type;
  final int? amountOff;
  final int? percentOff;
  final int? maxDiscount;
  final int? minOrder;
  final List<String> codes;
  final Set<PaymentMethod> payments;
  final DateTime? validFrom;
  final DateTime? validTo;
}

// All patterns below run on folded text (lowercase, no diacritics) unless
// noted, so "Hoá đơn", "hóa đơn" and "HOA DON" all read the same.
const _num = r'(\d{1,3}(?:[.,]\d{3})+|\d+)';
const _unit = r'(trieu|tr\b|nghin|ngan|k\b|vnd|dong|d\b)';
const _money = '$_num\\s*$_unit';

final _moneyRe = RegExp(_money);
final _bogoRe = RegExp(
  r'mua\s*0?\d+\b[^.\n]{0,40}?\btang\s*(?:ngay\s*)?0?\d+\b'
  r'|\b1\s*tang\s*1\b'
  r'|buy\s*(?:1|one)\s*get\s*(?:1|one)',
);
final _freeRe = RegExp(
  r'(?<!upsize\s|size\s)mien phi(?!\s*(?:giao hang|van chuyen|ship|upsize|nang size|phi))'
  r'|\b0\s*(?:d|dong)\b',
);
final _freeshipRe =
    RegExp(r'free\s*ship|mien phi\s*(?:giao hang|van chuyen|ship)');
final _percentRe =
    RegExp(r'giam\s*(?:ngay\s*|den\s*|toi\s*|len den\s*)?(\d{1,3})\s*%');
// "tặng" alone is not money off ("tặng bộ quà 914.000đ" is a gift set):
// it only counts when a voucher is what is given.
final _amountRe = RegExp(
  r'(?:\b(?:giam|hoan)\s*(?:(?:ngay|den|toi|gia|tien)\s*)?'
  r'|\buu dai\s*(?:(?:giam|len den|den|toi)\s*)?'
  r'|\b(?:tang\s*(?:ngay\s*)?)?(?:e-?voucher|voucher|phieu|ma giam gia)\s*'
  r'(?:(?:giam|tri gia)\s*)?)'
  '$_money',
);
final _capRe = RegExp('toi da\\s*(?:den\\s*)?$_money');
final _minOrderRe = RegExp(
  r'\b(?:hoa don|don hang|don)\s*'
  r'(?:(?:tu|toi thieu|tren|dat|co gia tri tu|co gia tri|tri gia tu)\s*)?'
  '$_money',
);

final _rangeRe = RegExp(
  r'(\d{1,2})/(\d{1,2})(?:/(\d{4}))?\s*(?:-|–|den|toi)\s*(?:het\s*)?(?:ngay\s*)?'
  r'(\d{1,2})/(\d{1,2})(?:/(\d{4}))?',
);
final _untilRe = RegExp(
  r'(?:hsd|han su dung|den het ngay|den het|den ngay|het han(?: vao)?(?: ngay)?)'
  r'\s*:?\s*(?:ngay\s*)?(\d{1,2})/(\d{1,2})(?:/(\d{4}))?',
);

// Codes keep their case, so these run on the original text.
// Accept text typed without diacritics too ("nhap ma PL35K").
final _codeAfterVerbRe = RegExp(
  r'(?:[Nn]h[ậa]p|NH[ẬA]P|[Dd][ùu]ng|D[ÙU]NG|[Ss][ửu] d[ụu]ng)\s+(?:ngay\s+)?'
  r'(?:[Mm][ãa]\s+|M[ÃA]\s+)?'
  r'(?:[ưu]u đãi\s+|uu dai\s+|giảm giá\s+|giam gia\s+)?[‘' "'" r'"“”«]?([A-Z0-9]{4,20})\b',
);
final _codeAfterLabelRe = RegExp(
  r'[Mm][ãa](?:\s+ưu đãi|\s+uu dai|\s+giảm giá|\s+giam gia|\s+khuyến mãi|\s+khuyen mai)?'
  r'\s*[:：]\s*[‘' "'" r'"“”]?([A-Z0-9]{4,20})\b',
);
const _notCodes = {
  'MOMO', 'VPBANK', 'ATM', 'HSD', 'SKYJOY', 'ZALOPAY', 'SHOPEEPAY', //
  'VNPAY', 'HIGHLANDS', 'GRAB', 'VISA', 'NAPAS', 'VIETQR',
};

/// Reads the money amount in [text] ("25.000đ", "35k", "1 triệu").
int? parseVnd(String text) {
  final m = _moneyRe.firstMatch(fold(text));
  return m == null ? null : _moneyValue(m.group(1)!, m.group(2)!);
}

int _moneyValue(String digits, String unit) {
  final n = int.parse(digits.replaceAll(RegExp(r'[.,]'), ''));
  return switch (unit) {
    'trieu' || 'tr' => n * 1000000,
    'nghin' || 'ngan' || 'k' => n * 1000,
    _ => n,
  };
}

int? _firstMoney(RegExp re, String folded) {
  final m = re.firstMatch(folded);
  if (m == null) return null;
  final groups = m.groupCount;
  return _moneyValue(m.group(groups - 1)!, m.group(groups)!);
}

DealType? _classify(String f) {
  if (f.isEmpty) return null;
  if (_bogoRe.hasMatch(f)) return DealType.bogo;
  if (_freeRe.hasMatch(f)) return DealType.freeItem;
  if (_percentRe.hasMatch(f)) return DealType.percentOff;
  if (_amountRe.hasMatch(f)) return DealType.amountOff;
  if (_freeshipRe.hasMatch(f)) return DealType.freeship;
  return null;
}

/// Reads deal type, money, codes, payment requirement and validity out of a
/// promo's [title], [summary] and [body]. The headline decides the type; the
/// body only fills in what the headline leaves out.
///
/// [contextYear] completes dates written without a year ("15/06-31/12").
ParsedPromo parsePromo({
  required String title,
  String summary = '',
  String body = '',
  int? contextYear,
}) {
  final ft = fold(title), fs = fold(summary), fb = fold(body);
  final all = '$ft\n$fs\n$fb';
  final type = _classify(ft) ?? _classify(fs) ?? _classify(fb) ?? DealType.other;

  int? percent, cap;
  if (type == DealType.percentOff) {
    percent = int.parse(_percentRe.firstMatch(all)!.group(1)!);
    cap = _firstMoney(_capRe, all);
  }
  final (from, to) = _validity(all, contextYear);

  return ParsedPromo(
    type: type,
    amountOff: type == DealType.amountOff ? _firstMoney(_amountRe, all) : null,
    percentOff: percent,
    maxDiscount: cap,
    minOrder: _firstMoney(_minOrderRe, all),
    codes: _codes('$title\n$summary\n$body'),
    payments: detectPayments(all),
    validFrom: from,
    validTo: to,
  );
}

List<String> _codes(String original) {
  final out = <String>[];
  for (final re in [_codeAfterVerbRe, _codeAfterLabelRe]) {
    for (final m in re.allMatches(original)) {
      final code = m.group(1)!;
      if (!RegExp(r'[A-Z]').hasMatch(code)) continue;
      if (_notCodes.contains(code) || out.contains(code)) continue;
      out.add(code);
    }
  }
  return out;
}

/// Payment methods mentioned in [text] (folded or not).
Set<PaymentMethod> detectPayments(String text) {
  final f = fold(text);
  final out = <PaymentMethod>{};
  void hit(String pattern, PaymentMethod p) {
    if (RegExp(pattern).hasMatch(f)) out.add(p);
  }

  hit(r'vi tra sau', PaymentMethod.momoPayLater);
  if (!out.contains(PaymentMethod.momoPayLater)) {
    hit(r'\bmomo\b', PaymentMethod.momo);
  }
  hit(r'zalo\s*pay', PaymentMethod.zalopay);
  hit(r'shopee\s*pay', PaymentMethod.shopeepay);
  hit(r'shopee\s*food', PaymentMethod.shopeefood);
  hit(r'grab\s*food', PaymentMethod.grabfood);
  hit(r'\bvnpay\b', PaymentMethod.vnpay);
  hit(r'vpbank', PaymentMethod.vpbank);
  hit(r'techcombank', PaymentMethod.techcombank);
  hit(r'\bacb\b', PaymentMethod.acb);
  hit(r'skypoint|skyjoy', PaymentMethod.skyjoy);
  return out;
}

DateTime? _date(int d, int m, int y) {
  if (m < 1 || m > 12 || d < 1 || d > 31) return null;
  final date = DateTime(y, m, d);
  return date.month == m ? date : null;
}

(DateTime?, DateTime?) _validity(String f, int? contextYear) {
  final fallbackYear = contextYear ?? DateTime.now().year;
  for (final m in _rangeRe.allMatches(f)) {
    final d1 = int.parse(m.group(1)!), m1 = int.parse(m.group(2)!);
    final d2 = int.parse(m.group(4)!), m2 = int.parse(m.group(5)!);
    final y2 = int.tryParse(m.group(6) ?? '') ??
        int.tryParse(m.group(3) ?? '') ??
        fallbackYear;
    final y1 = int.tryParse(m.group(3) ?? '') ?? (m1 > m2 ? y2 - 1 : y2);
    final from = _date(d1, m1, y1), to = _date(d2, m2, y2);
    if (from != null && to != null && !to.isBefore(from)) return (from, to);
  }
  DateTime? until;
  for (final m in _untilRe.allMatches(f)) {
    final y = int.tryParse(m.group(3) ?? '') ?? fallbackYear;
    final d = _date(int.parse(m.group(1)!), int.parse(m.group(2)!), y);
    if (d != null && (until == null || d.isAfter(until))) until = d;
  }
  return (null, until);
}
