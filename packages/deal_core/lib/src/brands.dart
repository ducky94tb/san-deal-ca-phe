import 'text.dart';

/// A coffee/tea chain the app tracks. To add a chain, add one entry to
/// [Brands.all]: every source and the app pick it up from here.
class Brand {
  const Brand({
    required this.id,
    required this.name,
    required this.keywords,
    required this.colorHex,
    required this.typicalPrice,
    this.names = const [],
  });

  /// Stable id used in JSON, push topics and settings, e.g. `highlands`.
  /// Lowercase letters and digits only.
  final String id;
  final String name;

  /// Diacritic-free, lowercase phrases that identify the brand in promo copy,
  /// matched as whole words. The first one (or the first of [names]) is the
  /// term sources search for, so it should be the name people write.
  final List<String> keywords;

  /// Exact, case-sensitive spellings, for names that become ordinary words
  /// once accents are dropped ("Phê La" vs "cà phê lạnh").
  final List<String> names;

  /// Accent colour for chips/cards in the app (0xAARRGGBB).
  final int colorHex;

  /// Price of a common drink in VND, used to prefill how much a
  /// buy-one-get-one or free-drink deal saved. A rough estimate.
  final int typicalPrice;

  /// What sources should search for.
  String get searchTerm =>
      names.isNotEmpty ? names.first : (keywords.isNotEmpty ? keywords.first : name);

  bool matches(String text) {
    if (names.any(text.contains)) return true;
    final f = fold(text);
    return keywords.any((k) => _wordRe(k).hasMatch(f));
  }
}

final _wordCache = <String, RegExp>{};
RegExp _wordRe(String keyword) => _wordCache.putIfAbsent(
    keyword,
    () => RegExp('(?<![a-z0-9])${RegExp.escape(keyword)}(?![a-z0-9])'));

class Brands {
  static const highlands = Brand(
    id: 'highlands',
    name: 'Highlands Coffee',
    keywords: ['highlands', 'highland coffee', 'highlandscoffee'],
    colorHex: 0xFFB22830,
    typicalPrice: 45000,
  );
  static const phucLong = Brand(
    id: 'phuclong',
    name: 'Phúc Long',
    keywords: ['phuc long', 'phuclong'],
    colorHex: 0xFF0B6E3A,
    typicalPrice: 55000,
  );
  static const cong = Brand(
    id: 'cong',
    name: 'Cộng Cà Phê',
    keywords: ['cong ca phe', 'cong caphe', 'cong coffee', 'congcaphe'],
    colorHex: 0xFF4E5B31,
    typicalPrice: 45000,
  );
  static const katinat = Brand(
    id: 'katinat',
    name: 'Katinat',
    keywords: ['katinat'],
    colorHex: 0xFF1F3A5F,
    typicalPrice: 50000,
  );
  static const coffeeHouse = Brand(
    id: 'tch',
    name: 'The Coffee House',
    keywords: ['the coffee house', 'thecoffeehouse'],
    colorHex: 0xFFE67E22,
    typicalPrice: 50000,
  );
  static const starbucks = Brand(
    id: 'starbucks',
    name: 'Starbucks',
    keywords: ['starbucks'],
    colorHex: 0xFF00704A,
    typicalPrice: 90000,
  );
  static const pheLa = Brand(
    id: 'phela',
    name: 'Phê La',
    keywords: ['phela'],
    names: ['Phê La', 'PHÊ LA', 'Phê la'],
    colorHex: 0xFF7A5C3E,
    typicalPrice: 55000,
  );
  static const trungNguyen = Brand(
    id: 'trungnguyen',
    name: 'Trung Nguyên E-Coffee',
    keywords: ['trung nguyen e-coffee', 'trung nguyen e coffee', 'trung nguyen legend', 'e-coffee'],
    colorHex: 0xFF5D2E0C,
    typicalPrice: 45000,
  );
  static const gongCha = Brand(
    id: 'gongcha',
    name: 'Gong Cha',
    keywords: ['gong cha', 'gongcha'],
    colorHex: 0xFF9E1B32,
    typicalPrice: 55000,
  );
  static const tocotoco = Brand(
    id: 'tocotoco',
    name: 'TocoToco',
    keywords: ['tocotoco', 'toco toco'],
    colorHex: 0xFFC2185B,
    typicalPrice: 40000,
  );
  static const mixue = Brand(
    id: 'mixue',
    name: 'Mixue',
    keywords: ['mixue'],
    colorHex: 0xFFE53935,
    typicalPrice: 25000,
  );
  static const bobapop = Brand(
    id: 'bobapop',
    name: 'Bobapop',
    keywords: ['bobapop', 'boba pop'],
    colorHex: 0xFF6A1B9A,
    typicalPrice: 40000,
  );
  static const passio = Brand(
    id: 'passio',
    name: 'Passio Coffee',
    keywords: ['passio'],
    colorHex: 0xFF37474F,
    typicalPrice: 40000,
  );

  static const all = [
    highlands, phucLong, cong, katinat, coffeeHouse, starbucks, pheLa, //
    trungNguyen, gongCha, tocotoco, mixue, bobapop, passio,
  ];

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
  acb('ACB'),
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
