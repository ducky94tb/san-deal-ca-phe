import 'dart:convert';

import 'package:deal_core/deal_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:san_deal/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

final now = DateTime(2026, 12, 5, 10);

Deal deal(String id, {String title = 'Mua 1 tặng 1', DateTime? validTo}) => Deal(
      id: id,
      brandId: 'highlands',
      source: DealSource.momo,
      title: title,
      type: DealType.bogo,
      validTo: validTo,
    );

/// Serves whatever feed [deals] holds at request time.
http.Client feedClient(List<Deal> Function() deals) => MockClient((_) async =>
    http.Response.bytes(
        utf8.encode(jsonEncode(
            DealFeed(generatedAt: now, deals: deals()).toJson())),
        200));

void main() {
  late SharedPreferences prefs;
  var served = <Deal>[];

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    served = [deal('a', validTo: DateTime(2026, 12, 20))];
  });

  Future<AppState> open() async {
    final s = AppState(prefs, client: feedClient(() => served), clock: () => now);
    await s.load();
    return s;
  }

  test('save and unsave, kept across restarts', () async {
    final s = await open();
    await s.refresh();
    await s.toggleSaved(s.byId('a')!);
    expect(s.isSaved('a'), isTrue);
    expect(s.saved.single.savedAt, now);

    final again = await open();
    expect(again.isSaved('a'), isTrue);
    await again.toggleSaved(again.byId('a')!);
    expect(again.isSaved('a'), isFalse);
    expect((await open()).saved, isEmpty);
  });

  test('a saved deal stays after it leaves the feed', () async {
    final s = await open();
    await s.refresh();
    await s.toggleSaved(s.byId('a')!);
    served = [deal('b')];
    await s.refresh();
    expect(s.saved.map((x) => x.deal.id), ['a']);
    expect(s.byId('a')?.title, 'Mua 1 tặng 1');
  });

  test('a saved deal takes newer details from the feed', () async {
    final s = await open();
    await s.refresh();
    await s.toggleSaved(s.byId('a')!);
    served = [deal('a', title: 'Mua 1 tặng 1 size L')];
    await s.refresh();
    expect(s.saved.single.deal.title, 'Mua 1 tặng 1 size L');
    expect(s.saved.single.savedAt, now);
    expect((await open()).saved.single.deal.title, 'Mua 1 tặng 1 size L');
  });

  test('reminders for saved deals are on unless turned off', () {
    expect(Settings.fromJson({}).remindSaved, isTrue);
    final off = Settings.defaults.copyWith(remindSaved: false);
    expect(Settings.fromJson(off.toJson()).remindSaved, isFalse);
  });
}
