import 'dart:async';

import 'package:deal_core/deal_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:san_deal/push.dart';
import 'package:san_deal/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeMessaging implements TopicMessaging {
  final subscribed = <String>[];
  final unsubscribed = <String>[];
  final tokens = StreamController<String>.broadcast();
  bool allowed = true;

  @override
  Future<bool> requestPermission() async => allowed;
  @override
  Future<void> subscribe(String topic) async => subscribed.add(topic);
  @override
  Future<void> unsubscribe(String topic) async => unsubscribed.add(topic);
  @override
  Stream<String> get tokenRefresh => tokens.stream;
}

void main() {
  final settings = Settings.defaults.copyWith(
    brands: {'highlands'},
    myPayments: {PaymentMethod.momo},
  );

  Future<(PushService, FakeMessaging)> make() async {
    final fake = FakeMessaging();
    final push = PushService(await SharedPreferences.getInstance())
      ..attach(fake);
    return (push, fake);
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('subscribes every wanted topic on every launch', () async {
    var (push, fake) = await make();
    await push.sync(settings);
    expect(fake.subscribed, unorderedEquals(['hot_highlands', 'pay_momo']));

    // Next launch: topics are already saved as subscribed, but FCM may have
    // dropped them (new token), so they are subscribed again.
    (push, fake) = await make();
    await push.sync(settings);
    expect(fake.subscribed, unorderedEquals(['hot_highlands', 'pay_momo']));
  });

  test('unsubscribes topics no longer wanted', () async {
    final (push, fake) = await make();
    await push.sync(settings);
    await push.sync(settings.copyWith(brands: {'phuclong'}));
    expect(fake.unsubscribed, ['hot_highlands']);
    expect(fake.subscribed.last, anyOf('hot_phuclong', 'pay_momo'));
  });

  test('turning notifications off unsubscribes everything', () async {
    final (push, fake) = await make();
    await push.sync(settings);
    await push.sync(settings.copyWith(notify: false));
    expect(fake.unsubscribed, unorderedEquals(['hot_highlands', 'pay_momo']));
  });

  test('a new FCM token re-subscribes with the latest settings', () async {
    final (push, fake) = await make();
    await push.sync(settings);
    fake.subscribed.clear();

    fake.tokens.add('new-token');
    await pumpEventQueue();
    expect(fake.subscribed, unorderedEquals(['hot_highlands', 'pay_momo']));
  });

  test('nothing is subscribed when permission is denied', () async {
    final (push, fake) = await make();
    fake.allowed = false;
    await push.sync(settings);
    expect(fake.subscribed, isEmpty);
  });
}
