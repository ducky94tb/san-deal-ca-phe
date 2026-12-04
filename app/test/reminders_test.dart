import 'package:deal_core/deal_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:san_deal/reminders.dart';
import 'package:san_deal/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

final now = DateTime(2026, 12, 5, 10);

Deal deal(String id, {DateTime? validTo}) => Deal(
      id: id,
      brandId: 'highlands',
      source: DealSource.momo,
      title: 'Mua 1 tặng 1 ly Phin',
      type: DealType.bogo,
      validTo: validTo,
    );

void main() {
  group('reminderTime', () {
    test('09:00 the day before the deal ends', () {
      expect(reminderTime(deal('a', validTo: DateTime(2026, 12, 10)), now),
          DateTime(2026, 12, 9, 9));
    });
    test('none once that moment has passed', () {
      expect(
          reminderTime(deal('a', validTo: DateTime(2026, 12, 10)),
              DateTime(2026, 12, 9, 9, 30)),
          isNull);
      expect(reminderTime(deal('a', validTo: DateTime(2026, 12, 5)), now), isNull);
    });
    test('none without an end date', () {
      expect(reminderTime(deal('a'), now), isNull);
    });
  });

  test('reminderId is stable, 31-bit, and differs per deal', () {
    final a = reminderId('momo:8851:highlands');
    expect(a, reminderId('momo:8851:highlands'));
    expect(a, inInclusiveRange(0, 0x7fffffff));
    expect(a, isNot(reminderId('momo:8852:highlands')));
    // FNV-1a, so the value does not change between app runs or versions.
    expect(reminderId(''), 0x811c9dc5 & 0x7fffffff);
  });

  group('syncReminders', () {
    late AppState state;
    late FakeReminders r;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      state = AppState(await SharedPreferences.getInstance(), clock: () => now);
      r = FakeReminders();
      await state.toggleSaved(deal('dated', validTo: DateTime(2026, 12, 10)));
      await state.toggleSaved(deal('undated'));
    });

    test('schedules every saved deal that has an end date', () async {
      await syncReminders(r, state);
      expect(r.cancels, 1);
      expect(r.scheduled, hasLength(1));
      final s = r.scheduled.single;
      expect(s.id, reminderId('dated'));
      expect(s.at, DateTime(2026, 12, 9, 9));
      expect(s.title, 'Mai hết hạn: Mua 1 tặng 1 – Highlands Coffee');
      expect(s.body, 'Mua 1 tặng 1 ly Phin');
      expect(s.dealId, 'dated');
    });

    test('only clears when reminders are off', () async {
      await state.updateSettings(state.settings.copyWith(remindSaved: false));
      await syncReminders(r, state);
      expect(r.cancels, 1);
      expect(r.scheduled, isEmpty);
    });
  });
}
