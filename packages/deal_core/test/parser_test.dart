import 'package:deal_core/deal_core.dart';
import 'package:test/test.dart';

void main() {
  group('parseVnd', () {
    test('reads the common ways prices are written', () {
      expect(parseVnd('25.000đ'), 25000);
      expect(parseVnd('25,000 đ'), 25000);
      expect(parseVnd('30.000Đ'), 30000);
      expect(parseVnd('35k'), 35000);
      expect(parseVnd('45K'), 45000);
      expect(parseVnd('20 nghìn'), 20000);
      expect(parseVnd('1 triệu'), 1000000);
      expect(parseVnd('99.000 VNĐ'), 99000);
      expect(parseVnd('50 ly'), isNull);
    });
  });

  group('parsePromo type and amounts', () {
    test('buy one get one from a MoMo headline', () {
      final p = parsePromo(
        title: 'Highlands Coffee: Mua 1 tặng 1 Phin Sữa Đá cực hời',
      );
      expect(p.type, DealType.bogo);
    });

    test('fixed amount off with a minimum bill', () {
      final p = parsePromo(
        title:
            'Đặt nước ngon - Hưởng quà trọn: Highlands giảm 25.000đ cho hóa đơn 50.000đ',
      );
      expect(p.type, DealType.amountOff);
      expect(p.amountOff, 25000);
      expect(p.minOrder, 50000);
    });

    test('"nhận ưu đãi 15.000 đồng" is an amount off (VNPAY wording)', () {
      final p = parsePromo(
        title: 'Ghé Phúc Long, nhận ưu đãi 15.000 đồng khi thanh toán bằng VNPAY-QR',
        body: 'Cụ thể, với hóa đơn từ 120.000 đồng, nhập mã VNPAYPL26.',
      );
      expect(p.type, DealType.amountOff);
      expect(p.amountOff, 15000);
      expect(p.minOrder, 120000);
    });

    test('"ưu đãi" without money stays something else', () {
      final p = parsePromo(title: 'Ưu đãi hấp dẫn cho chủ thẻ tại Katinat');
      expect(p.type, isNot(DealType.amountOff));
    });

    test('short "k" amounts', () {
      final p = parsePromo(title: 'Giảm 35k cho đơn từ 99k tại Highlands');
      expect(p.type, DealType.amountOff);
      expect(p.amountOff, 35000);
      expect(p.minOrder, 99000);
    });

    test('voucher amount for qualifying bills', () {
      final p = parsePromo(
          title: 'Tặng voucher 45K cho hoá đơn tối thiểu 120K tại Phúc Long');
      expect(p.type, DealType.amountOff);
      expect(p.amountOff, 45000);
      expect(p.minOrder, 120000);
    });

    test('percent off with a cap', () {
      final p = parsePromo(
        title: 'Giảm 40% tối đa 35.000Đ khi đặt Highlands Coffee trên MoMo',
      );
      expect(p.type, DealType.percentOff);
      expect(p.percentOff, 40);
      expect(p.maxDiscount, 35000);
      expect(p.amountOff, isNull);
    });

    test('percent off with cap and minimum bill', () {
      final p = parsePromo(
        title:
            'Quà Highlands vẫy gọi - Giảm 50% tối đa 20.000Đ cho đơn từ 40.000Đ tai Mini App Highlands trên MoMo',
      );
      expect(p.type, DealType.percentOff);
      expect(p.percentOff, 50);
      expect(p.maxDiscount, 20000);
      expect(p.minOrder, 40000);
    });

    test('free drink', () {
      expect(
        parsePromo(title: 'Nhập ‘MOMODAYS’ - Highlands Coffee miễn phí cả ngày')
            .type,
        DealType.freeItem,
      );
      expect(
        parsePromo(
                title:
                    'Quét QR, nạp tỉnh táo với phin sữa đá 0 đồng từ Highlands Coffee')
            .type,
        DealType.freeItem,
      );
    });

    test('free upsize is not a free drink', () {
      expect(
        parsePromo(
                title:
                    'Upsize miễn phí Highlands Coffee cho thẻ ghi nợ VPBank')
            .type,
        DealType.other,
      );
    });

    test('free size-up and gift sets are not money off or free drinks', () {
      final a = parsePromo(
          title:
              'BANKRISTA X HIGHLANDS COFFEE: SĂN BỘ QUÀ TẶNG 914.000Đ VÀ ĐẶC QUYỀN NÂNG SIZE MIỄN PHÍ');
      expect(a.type, DealType.other);
      final b = parsePromo(
        title:
            '"ĐẠI TIỆC BANKRISTA X HIGHLANDS COFFEE": TẶNG BỘ QUÀ 914.000Đ VÀ ĐẶC QUYỀN MIỄN PHÍ UPSIZE',
        body: 'Tặng bộ quà trị giá 914.000đ cho khách hàng đăng ký.',
      );
      expect(b.type, DealType.other);
      expect(b.amountOff, isNull);
    });

    test('e-voucher with a value is money off', () {
      final p = parsePromo(title: 'Tặng ngay e-voucher 20.000đ Highlands');
      expect(p.type, DealType.amountOff);
      expect(p.amountOff, 20000);
    });

    test('freeship ranks below money off', () {
      expect(parsePromo(title: 'Highlands miễn phí giao hàng').type,
          DealType.freeship);
      expect(
        parsePromo(title: 'Giảm 20.000đ + miễn phí giao hàng Highlands').type,
        DealType.amountOff,
      );
    });

    test('headline wins over details in the body', () {
      final p = parsePromo(
        title: 'Trải nghiệm thanh toán chuẩn chill – Nhận quà xịn từ VPBank & Highlands Coffee',
        body: 'Combo quà tặng trị giá 969.000đ. '
            'E-voucher Highlands Coffee “Mua 1 tặng 1” trị giá 45.000đ dành cho 20.000 khách hàng tiếp theo.',
      );
      expect(p.type, DealType.bogo);
    });
  });

  group('parsePromo codes', () {
    test('codes after "nhập mã" and in quotes', () {
      expect(
        parsePromo(
          title: 'Mua 1 tặng 1',
          body: '- Nhập mã VTSCF29 tại cửa hàng.\n- Nhập mã VTSCF35 tại cửa hàng.',
        ).codes,
        ['VTSCF29', 'VTSCF35'],
      );
      expect(
        parsePromo(title: 'Nhập ‘MOMODAYS’ - Highlands Coffee miễn phí cả ngày')
            .codes,
        ['MOMODAYS'],
      );
      expect(parsePromo(title: 'Mã ưu đãi: HL35K giảm 35k').codes, ['HL35K']);
    });

    test('codes in text typed without diacritics', () {
      expect(parsePromo(title: 'giam 35k, nhap ma PL35K, HSD 31/12/2026').codes,
          ['PL35K']);
      expect(parsePromo(title: 'nhập ma HL20 ngay').codes, ['HL20']);
      expect(parsePromo(title: 'Ma uu dai: HLFREE').codes, ['HLFREE']);
    });

    test('ignores words that are not codes', () {
      expect(parsePromo(title: 'Nhập mã QR tại quầy MOMO').codes, isEmpty);
    });
  });

  group('parsePromo dates', () {
    test('date range with years', () {
      final p = parsePromo(
        title: 'x',
        body: 'Thời gian diễn ra:\nTừ ngày 15/06/2026 - 31/12/2026 hoặc đến khi có thông báo mới.',
      );
      expect(p.validFrom, DateTime(2026, 6, 15));
      expect(p.validTo, DateTime(2026, 12, 31));
    });

    test('range with only the end year, spread over lines', () {
      final p = parsePromo(
          title: 'x', body: 'Thời gian: \n09/12/2025\n -\n31/01/2026\nĐịa chỉ');
      expect(p.validFrom, DateTime(2025, 12, 9));
      expect(p.validTo, DateTime(2026, 1, 31));
    });

    test('short range uses the context year', () {
      final p = parsePromo(
        title: 'x',
        summary: 'Áp dụng Thứ 6, Thứ 7 và Chủ nhật, từ 15/06-31/12. Lên kèo ngay!',
        contextYear: 2026,
      );
      expect(p.validFrom, DateTime(2026, 6, 15));
      expect(p.validTo, DateTime(2026, 12, 31));
    });

    test('expiry wording', () {
      expect(parsePromo(title: 'x', body: 'HSD: 31/12/2026').validTo,
          DateTime(2026, 12, 31));
      expect(
          parsePromo(title: 'x', body: 'Áp dụng đến hết ngày 05/01/2027')
              .validTo,
          DateTime(2027, 1, 5));
    });
  });

  group('parsePromo payments', () {
    test('MoMo pay-later only, not plain MoMo', () {
      final p = parsePromo(
        title: 'Mua 1 tặng 1',
        summary: 'khi thanh toán bằng Ví Trả Sau trên MoMo',
      );
      expect(p.payments, {PaymentMethod.momoPayLater});
    });

    test('banks and wallets', () {
      expect(parsePromo(title: 'Ưu đãi chủ thẻ VPBank tại Highlands').payments,
          {PaymentMethod.vpbank});
      expect(
          parsePromo(title: 'Chỉ 1 SkyPoint đổi voucher Highlands').payments,
          {PaymentMethod.skyjoy});
      expect(
          parsePromo(title: 'Đặt Highlands trên ShopeeFood, trả bằng ShopeePay')
              .payments,
          {PaymentMethod.shopeefood, PaymentMethod.shopeepay});
    });
  });
}
