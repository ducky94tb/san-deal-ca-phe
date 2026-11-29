import 'deal.dart';

/// 35000 -> "35.000đ".
String formatVnd(int vnd) {
  final s = vnd.abs().toString();
  final buf = StringBuffer(vnd < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  buf.write('đ');
  return buf.toString();
}

/// 35000 -> "35k" (for badges).
String formatVndShort(int vnd) =>
    vnd % 1000 == 0 && vnd < 1000000 ? '${vnd ~/ 1000}k' : formatVnd(vnd);

/// "31/12/2026".
String formatDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// One line saying what the deal gives, e.g. "Giảm 35.000đ · đơn từ 99.000đ".
String dealHeadline(Deal d) {
  final main = switch (d.type) {
    DealType.freeItem => 'Miễn phí đồ uống',
    DealType.bogo => 'Mua 1 tặng 1',
    DealType.amountOff when d.amountOff != null => 'Giảm ${formatVnd(d.amountOff!)}',
    DealType.percentOff when d.percentOff != null => d.maxDiscount != null
        ? 'Giảm ${d.percentOff}% tối đa ${formatVnd(d.maxDiscount!)}'
        : 'Giảm ${d.percentOff}%',
    DealType.freeship => 'Miễn phí giao hàng',
    _ => d.type.label,
  };
  return d.minOrder != null ? '$main · đơn từ ${formatVnd(d.minOrder!)}' : main;
}
