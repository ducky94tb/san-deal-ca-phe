import 'text.dart';

/// A coffee/tea chain the app tracks. To add a chain, add one entry to
/// [Brands.all]: every source and the app pick it up from here.
class Brand {
  const Brand({
    required this.id,
    required this.name,
    required this.keywords,
    required this.colorHex,
  });

  /// Stable id used in JSON, push topics and settings, e.g. `highlands`.
  final String id;
  final String name;

  /// Diacritic-free, lowercase phrases that identify the brand in promo copy.
  final List<String> keywords;

  /// Accent colour for chips/cards in the app (0xAARRGGBB).
  final int colorHex;

  bool matches(String text) {
    final f = fold(text);
    return keywords.any(f.contains);
  }
}

class Brands {
  static const highlands = Brand(
    id: 'highlands',
    name: 'Highlands Coffee',
    keywords: ['highlands', 'highland coffee'],
    colorHex: 0xFFB22830,
  );
  static const phucLong = Brand(
    id: 'phuclong',
    name: 'Phúc Long',
    keywords: ['phuc long', 'phuclong'],
    colorHex: 0xFF0B6E3A,
  );
  static const cong = Brand(
    id: 'cong',
    name: 'Cộng Cà Phê',
    keywords: ['cong ca phe', 'cong caphe', 'cong coffee', 'congcaphe'],
    colorHex: 0xFF4E5B31,
  );

  static const all = [highlands, phucLong, cong];

  static Brand? byId(String id) {
    for (final b in all) {
      if (b.id == id) return b;
    }
    return null;
  }

  /// Every brand mentioned in [text], in registry order.
  static List<Brand> detect(String text) =>
      all.where((b) => b.matches(text)).toList();
}

/// Ways of paying that a deal can require. A deal with no requirement is
/// usable by anyone.
enum PaymentMethod {
  momo('MoMo'),
  momoPayLater('Ví Trả Sau MoMo'),
  zalopay('ZaloPay'),
  shopeepay('ShopeePay'),
  vnpay('VNPAY'),
  vpbank('VPBank'),
  techcombank('Techcombank'),
  skyjoy('SkyJoy (SkyPoint)'),
  shopeefood('ShopeeFood'),
  grabfood('GrabFood'),
  brandApp('App của quán');

  const PaymentMethod(this.label);
  final String label;

  static PaymentMethod? byName(String name) {
    for (final p in values) {
      if (p.name == name) return p;
    }
    return null;
  }
}
