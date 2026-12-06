import 'package:deal_core/deal_core.dart';
import 'package:test/test.dart';

Deal deal(String id, {int ok = 0, int gone = 0, DealSource source = DealSource.momo}) =>
    Deal(
      id: id,
      brandId: 'highlands',
      source: source,
      title: id,
      type: DealType.bogo,
      reportsOk: ok,
      reportsGone: gone,
    );

void main() {
  group('report counts in JSON', () {
    test('round-trip', () {
      final d = Deal.fromJson(deal('a', ok: 4, gone: 2).toJson());
      expect((d.reportsOk, d.reportsGone), (4, 2));
    });
    test('left out when zero, read as zero when missing', () {
      final j = deal('a').toJson();
      expect(j.containsKey('reportsOk'), isFalse);
      expect(j.containsKey('reportsGone'), isFalse);
      expect(Deal.fromJson(j).reportsGone, 0);
    });
    test('copyWith keeps and replaces counts', () {
      final d = deal('a', ok: 1, gone: 5);
      expect(d.copyWith(firstSeenAt: DateTime(2026)).reportsGone, 5);
      final r = d.copyWith(reportsOk: 7, reportsGone: 0);
      expect((r.reportsOk, r.reportsGone), (7, 0));
    });
  });

  test('community source reads back by name', () {
    final d = Deal.fromJson(deal('c', source: DealSource.community).toJson());
    expect(d.source, DealSource.community);
    expect(DealSource.community.label, 'Cộng đồng');
  });

  group('reportedGone', () {
    test('needs at least $goneReportsNeeded "gone" reports', () {
      expect(reportedGone(deal('a', gone: goneReportsNeeded - 1)), isFalse);
      expect(reportedGone(deal('a', gone: goneReportsNeeded)), isTrue);
    });
    test('and more "gone" than "ok"', () {
      expect(reportedGone(deal('a', ok: 3, gone: 3)), isFalse);
      expect(reportedGone(deal('a', ok: 2, gone: 3)), isTrue);
    });
  });

  test('compareDeals puts reported-gone deals last, even hot ones', () {
    final gone = deal('gone', gone: 5);
    final plain = Deal(
        id: 'plain', brandId: 'highlands', source: DealSource.momo, title: 'x',
        type: DealType.other);
    expect(([gone, plain]..sort(compareDeals)).map((d) => d.id), ['plain', 'gone']);
  });

  test('pickWidgetDeal skips reported-gone deals', () {
    final picked = pickWidgetDeal([deal('gone', gone: 4), deal('ok')],
        brands: {'highlands'},
        payments: const {},
        onlyUsable: false,
        now: DateTime(2026, 12, 6));
    expect(picked?.id, 'ok');
  });
}
