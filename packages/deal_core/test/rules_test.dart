import 'package:deal_core/deal_core.dart';
import 'package:test/test.dart';

Deal deal({
  DealType type = DealType.other,
  int? amountOff,
  int? percentOff,
  int? maxDiscount,
  Set<PaymentMethod> payments = const {},
  DateTime? validFrom,
  DateTime? validTo,
  DateTime? publishedAt,
  String brand = 'highlands',
}) =>
    Deal(
      id: 'test:1',
      brandId: brand,
      source: DealSource.momo,
      title: 't',
      type: type,
      amountOff: amountOff,
      percentOff: percentOff,
      maxDiscount: maxDiscount,
      payments: payments,
      validFrom: validFrom,
      validTo: validTo,
      publishedAt: publishedAt,
    );

void main() {
  group('isHot', () {
    test('free drinks and buy one get one are always hot', () {
      expect(isHot(deal(type: DealType.freeItem)), isTrue);
      expect(isHot(deal(type: DealType.bogo)), isTrue);
    });

    test('money off at or above the threshold', () {
      expect(isHot(deal(type: DealType.amountOff, amountOff: 20000)), isTrue);
      expect(isHot(deal(type: DealType.amountOff, amountOff: 10000)), isFalse);
      expect(
          isHot(deal(type: DealType.amountOff, amountOff: 35000),
              threshold: 40000),
          isFalse);
    });

    test('percent off counts its cap', () {
      expect(
          isHot(deal(
              type: DealType.percentOff, percentOff: 50, maxDiscount: 30000)),
          isTrue);
      expect(
          isHot(deal(
              type: DealType.percentOff, percentOff: 50, maxDiscount: 10000)),
          isFalse);
      expect(isHot(deal(type: DealType.percentOff, percentOff: 50)), isTrue);
      expect(isHot(deal(type: DealType.percentOff, percentOff: 20)), isFalse);
    });

    test('freeship and other are not hot', () {
      expect(isHot(deal(type: DealType.freeship)), isFalse);
      expect(isHot(deal(type: DealType.other)), isFalse);
    });
  });

  group('statusOf', () {
    final now = DateTime(2026, 11, 29, 10);

    test('valid through the whole last day', () {
      expect(statusOf(deal(validTo: DateTime(2026, 11, 29)), now),
          DealStatus.active);
      expect(statusOf(deal(validTo: DateTime(2026, 11, 28)), now),
          DealStatus.expired);
    });

    test('not started yet', () {
      expect(statusOf(deal(validFrom: DateTime(2026, 12, 1)), now),
          DealStatus.upcoming);
    });

    test('no end date: stale after 60 days', () {
      expect(statusOf(deal(publishedAt: DateTime(2026, 11, 1)), now),
          DealStatus.active);
      expect(statusOf(deal(publishedAt: DateTime(2024, 12, 25)), now),
          DealStatus.stale);
    });
  });

  group('usableWith', () {
    test('no requirement: anyone', () {
      expect(usableWith(deal(), {}), isTrue);
    });

    test('needs one of the required methods', () {
      final d = deal(payments: {PaymentMethod.momoPayLater});
      expect(usableWith(d, {PaymentMethod.momo}), isFalse);
      expect(usableWith(d, {PaymentMethod.momo, PaymentMethod.momoPayLater}),
          isTrue);
    });
  });

  test('Deal JSON round trip', () {
    final d = Deal(
      id: 'momo:8851',
      brandId: 'highlands',
      source: DealSource.momo,
      title: 'Mua 1 tặng 1',
      type: DealType.bogo,
      codes: const ['VTSCF29'],
      payments: const {PaymentMethod.momoPayLater},
      validTo: DateTime(2026, 12, 31),
      minOrder: 50000,
    );
    final back = Deal.fromJson(d.toJson());
    expect(back.toJson(), d.toJson());
    expect(back.validTo, DateTime(2026, 12, 31));
  });

  test('Brands.detect finds brands without diacritics', () {
    expect(Brands.detect('Ưu đãi PHÚC LONG và Highlands').map((b) => b.id),
        ['highlands', 'phuclong']);
    expect(Brands.detect('Cộng Cà Phê giảm 20k').single.id, 'cong');
  });
}
