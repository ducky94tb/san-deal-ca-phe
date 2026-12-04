import 'dart:async';

import 'package:san_deal/push.dart';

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
