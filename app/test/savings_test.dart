import 'package:deal_core/deal_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:san_deal/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  var now = DateTime(2026, 12, 5, 10);
  final bogo = Deal(
    id: 'momo:1:highlands',
    brandId: 'highlands',
    source: DealSource.momo,
    title: 'Mua 1 tặng 1',
    type: DealType.bogo,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Future<AppState> open() async {
    final s = AppState(prefs, clock: () => now);
    await s.load();
    return s;
  }

  test('monthly totals, newest first, times used', () async {
    final s = await open();
    now = DateTime(2026, 11, 28, 9);
    await s.addUsed(bogo, 40000);
    now = DateTime(2026, 12, 5, 9);
    await s.addUsed(bogo, 45000);
    now = DateTime(2026, 12, 5, 18);
    final last = await s.addUsed(bogo, 30000);

    final dec = s.savingsFor(2026, 12);
    expect(dec.total, 75000);
    expect(dec.items.map((u) => u.amountVnd), [30000, 45000]);
    expect(dec.items.first.id, last.id);
    expect(dec.items.first.title, 'Mua 1 tặng 1');
    expect(dec.items.first.brandId, 'highlands');
    expect(s.savingsFor(2026, 11).total, 40000);
    expect(s.savingsFor(2026, 10).items, isEmpty);
    expect(s.timesUsed(bogo.id), 3);
  });

  test('removing an entry persists, and zero is allowed', () async {
    final s = await open();
    final a = await s.addUsed(bogo, 45000);
    await s.addUsed(bogo, 0);
    await s.removeUsed(a.id);
    final again = await open();
    expect(again.used.map((u) => u.amountVnd), [0]);
    expect(again.timesUsed(bogo.id), 1);
  });
}
