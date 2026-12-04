import 'package:deal_core/deal_core.dart';
import 'package:test/test.dart';

List<String> ids(String text) => Brands.detect(text).map((b) => b.id).toList();

void main() {
  test('finds the new chains without diacritics or case', () {
    expect(ids('KATINAT giảm 30%'), ['katinat']);
    expect(ids('The Coffee House: mua 1 tặng 1'), ['tch']);
    expect(ids('Ưu đãi Starbucks cho chủ thẻ'), ['starbucks']);
    expect(ids('Gong Cha tặng size L'), ['gongcha']);
    expect(ids('TocoToco đồng giá 25k'), ['tocotoco']);
    expect(ids('Mixue giảm 10k'), ['mixue']);
    expect(ids('Bobapop mua 2 tặng 1'), ['bobapop']);
    expect(ids('Passio Coffee giảm 20k'), ['passio']);
    expect(ids('Trung Nguyên E-Coffee giảm 15%'), ['trungnguyen']);
    expect(ids('#HighlandsCoffee mua 1 tặng 1'), ['highlands']);
  });

  test('Phê La only by its own name, not "cà phê lạnh"', () {
    expect(ids('Phê La tặng 1 ly Ô Long'), ['phela']);
    expect(ids('PHÊ LA ƯU ĐÃI THÁNG 12'), ['phela']);
    expect(ids('Giảm 20k cà phê lạnh, cà phê là chân ái'), isEmpty);
  });

  test('keywords match whole words only', () {
    // "mixue" inside another word, "starbucks" as part of a longer token.
    expect(ids('Cửa hàng mixuexyz'), isEmpty);
    expect(ids('Khuyến mãi không cộng dồn cà phê sữa'), isEmpty);
  });

  test('every brand id is a valid FCM topic suffix and unique', () {
    final seen = <String>{};
    for (final b in Brands.all) {
      expect(RegExp(r'^[a-z0-9]+$').hasMatch(b.id), isTrue, reason: b.id);
      expect(seen.add(b.id), isTrue, reason: 'duplicate ${b.id}');
    }
  });

  test('feed keeps per-source check times', () {
    final t = DateTime.utc(2026, 12, 4, 10);
    final feed = DealFeed(
        generatedAt: t, deals: const [], sourcesCheckedAt: {'techcombank': t});
    final back = DealFeed.fromJson(feed.toJson());
    expect(back.sourcesCheckedAt, {'techcombank': t});
    expect(DealFeed.fromJson({'generatedAt': t.toIso8601String()}).sourcesCheckedAt,
        isEmpty);
  });

  test('ACB payments are detected', () {
    expect(detectPayments('Thanh toán bằng thẻ ACB Visa'), {PaymentMethod.acb});
  });

  test('accented HTML entities are decoded', () {
    expect(decodeEntities('nhập m&atilde; &Aacute;p d&ugrave;ng &ocirc;'), 'nhập mã Áp dùng ô');
  });
}
