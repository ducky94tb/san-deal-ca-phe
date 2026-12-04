import 'package:deal_core/deal_core.dart';
import 'package:test/test.dart';

final now = DateTime(2026, 12, 5, 10);

Deal deal(String id,
        {String brand = 'highlands',
        DealSource source = DealSource.momo,
        Set<PaymentMethod> payments = const {},
        DateTime? validFrom,
        DateTime? validTo,
        DateTime? firstSeenAt}) =>
    Deal(
      id: id,
      brandId: brand,
      source: source,
      title: id,
      type: DealType.bogo,
      payments: payments,
      validFrom: validFrom,
      validTo: validTo,
      firstSeenAt: firstSeenAt,
    );

String? pick(List<Deal> deals,
        {Set<String> brands = const {'highlands', 'phuclong'},
        Set<PaymentMethod> payments = const {PaymentMethod.momo},
        bool onlyUsable = true}) =>
    pickWidgetDeal(deals,
            brands: brands, payments: payments, onlyUsable: onlyUsable, now: now)
        ?.id;

void main() {
  test('first deal in feed order that passes', () {
    expect(pick([deal('a'), deal('b')]), 'a');
  });
  test('skips chains not followed', () {
    expect(pick([deal('a', brand: 'katinat'), deal('b')]), 'b');
  });
  test('skips deals needing a card the user lacks, unless filter is off', () {
    final vp = deal('vp', payments: {PaymentMethod.vpbank});
    expect(pick([vp, deal('b')]), 'b');
    expect(pick([vp, deal('b')], onlyUsable: false), 'vp');
    expect(pick([deal('any')]), 'any');
  });
  test('only deals running today', () {
    expect(pick([deal('old', validTo: DateTime(2026, 12, 4)), deal('b')]), 'b');
    expect(pick([deal('today', validTo: DateTime(2026, 12, 5))]), 'today');
    expect(pick([deal('soon', validFrom: DateTime(2026, 12, 6)), deal('b')]), 'b');
    expect(
        pick([
          deal('stale', firstSeenAt: now.subtract(const Duration(days: 61))),
          deal('b'),
        ]),
        'b');
  });
  test('never a deal the user added by hand', () {
    expect(pick([deal('m', source: DealSource.manual), deal('b')]), 'b');
  });
  test('nothing to show', () {
    expect(pick([]), isNull);
  });
}
