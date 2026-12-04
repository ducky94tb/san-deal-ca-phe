import 'dart:convert';

import 'package:deal_core/deal_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:san_deal/push.dart';
import 'package:san_deal/screens/onboarding_screen.dart';
import 'package:san_deal/state.dart';
import 'package:san_deal/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  group('Settings.onboarded', () {
    test('a fresh install has not been onboarded', () {
      expect(Settings.defaults.onboarded, isFalse);
    });

    test('settings saved by an older version count as onboarded', () {
      final old = Settings.defaults.toJson()..remove('onboarded');
      expect(Settings.fromJson(old).onboarded, isTrue);
      final s = Settings.fromJson(
          jsonDecode(jsonEncode(Settings.defaults.copyWith(onboarded: false).toJson()))
              as Map<String, Object?>);
      expect(s.onboarded, isFalse);
    });
  });

  group('new chains', () {
    test('settings from before the new chains follow them too', () {
      // Saved by v1.0 with only the first three chains known.
      final old = Settings.fromJson({
        'brands': ['highlands'],
        'myPayments': ['momo'],
      });
      expect(old.brands, contains('highlands'));
      expect(old.brands, containsAll(['katinat', 'starbucks', 'phela']));
      expect(old.brands, isNot(contains('phuclong'))); // turned off by the user
    });

    test('a chain the user turned off stays off', () {
      final s = Settings.defaults.copyWith(brands: {'highlands'});
      final back = Settings.fromJson(
          jsonDecode(jsonEncode(s.toJson())) as Map<String, Object?>);
      expect(back.brands, {'highlands'});
    });
  });

  testWidgets('onboarding saves choices and subscribes push', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final state = AppState(prefs);
    final fake = FakeMessaging();
    final push = PushService(prefs)..attach(fake);

    await tester.pumpWidget(AppScope(
      state: state,
      push: push,
      child: const MaterialApp(home: OnboardingScreen()),
    ));

    expect(find.textContaining('không cần đi lùng'), findsOneWidget);
    await tester.tap(find.text('Tiếp'));
    await tester.pumpAndSettle();

    // Follow only Highlands.
    await tester.tap(find.text('Bỏ chọn hết'));
    await tester.pump();
    expect(find.text('Chọn hết'), findsOneWidget);
    await tester.tap(find.text('Highlands Coffee'));
    await tester.pump();
    await tester.tap(find.text('Tiếp'));
    await tester.pumpAndSettle();

    await tester.tap(find.text(PaymentMethod.momo.label));
    await tester.pump();
    await tester.tap(find.text('Bắt đầu săn deal'));
    await tester.pumpAndSettle();

    final s = state.settings;
    expect(s.onboarded, isTrue);
    expect(s.brands, {'highlands'});
    expect(s.myPayments, {PaymentMethod.momo});
    expect(s.notify, isTrue);
    expect(fake.subscribed, unorderedEquals(['hot_highlands', 'pay_momo']));
  });

  testWidgets('no wallet chosen shows every deal', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final state = AppState(prefs);
    await tester.pumpWidget(AppScope(
      state: state,
      push: PushService(prefs),
      child: const MaterialApp(home: OnboardingScreen()),
    ));
    await tester.tap(find.text('Tiếp'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếp'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bắt đầu săn deal'));
    await tester.pumpAndSettle();
    expect(state.settings.myPayments, PaymentMethod.values.toSet());
  });
}
