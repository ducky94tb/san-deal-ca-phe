import 'package:deal_core/deal_core.dart';
import 'package:test/test.dart';

Deal deal(DealType type,
        {String brand = 'highlands',
        int? amountOff,
        int? percentOff,
        int? maxDiscount}) =>
    Deal(
      id: 'test:1',
      brandId: brand,
      source: DealSource.momo,
      title: 't',
      type: type,
      amountOff: amountOff,
      percentOff: percentOff,
      maxDiscount: maxDiscount,
    );

void main() {
  test('every chain has a typical drink price', () {
    expect({for (final b in Brands.all) b.id: b.typicalPrice}, {
      'highlands': 45000,
      'phuclong': 55000,
      'cong': 45000,
      'katinat': 50000,
      'tch': 50000,
      'starbucks': 90000,
      'phela': 55000,
      'trungnguyen': 45000,
      'gongcha': 55000,
      'tocotoco': 40000,
      'mixue': 25000,
      'bobapop': 40000,
      'passio': 40000,
    });
  });

  group('estimatedSaving', () {
    test('amount off is the amount', () {
      expect(estimatedSaving(deal(DealType.amountOff, amountOff: 25000)), 25000);
    });
    test('percent off with a cap is the cap', () {
      expect(
          estimatedSaving(
              deal(DealType.percentOff, percentOff: 50, maxDiscount: 30000)),
          30000);
    });
    test('percent off without a cap is that share of a drink', () {
      expect(
          estimatedSaving(
              deal(DealType.percentOff, brand: 'starbucks', percentOff: 20)),
          18000);
    });
    test('buy one get one and free drinks are one drink', () {
      expect(estimatedSaving(deal(DealType.bogo)), 45000);
      expect(estimatedSaving(deal(DealType.freeItem, brand: 'phuclong')), 55000);
    });
    test('unknown for freeship, other, and unknown chains', () {
      expect(estimatedSaving(deal(DealType.freeship)), isNull);
      expect(estimatedSaving(deal(DealType.other)), isNull);
      expect(estimatedSaving(deal(DealType.bogo, brand: 'nope')), isNull);
    });
  });

  test('JSON carries the headline, and reading it back ignores it', () {
    final d = deal(DealType.amountOff, amountOff: 25000);
    final j = d.toJson();
    expect(j['headline'], dealHeadline(d));
    expect(Deal.fromJson(j).toJson(), j);
  });
}
