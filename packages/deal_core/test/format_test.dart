import 'package:deal_core/deal_core.dart';
import 'package:test/test.dart';

void main() {
  test('formatVnd', () {
    expect(formatVnd(35000), '35.000đ');
    expect(formatVnd(1000000), '1.000.000đ');
    expect(formatVnd(500), '500đ');
    expect(formatVndShort(45000), '45k');
  });

  test('dealHeadline', () {
    Deal d(DealType t, {int? amount, int? pct, int? cap, int? min}) => Deal(
          id: 'x',
          brandId: 'highlands',
          source: DealSource.manual,
          title: 't',
          type: t,
          amountOff: amount,
          percentOff: pct,
          maxDiscount: cap,
          minOrder: min,
        );
    expect(dealHeadline(d(DealType.bogo)), 'Mua 1 tặng 1');
    expect(dealHeadline(d(DealType.amountOff, amount: 35000, min: 99000)),
        'Giảm 35.000đ · đơn từ 99.000đ');
    expect(dealHeadline(d(DealType.percentOff, pct: 50, cap: 30000)),
        'Giảm 50% tối đa 30.000đ');
  });
}
