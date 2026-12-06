import 'dart:async';

import 'package:deal_core/deal_core.dart';
import 'package:san_deal/community.dart';
import 'package:san_deal/push.dart';
import 'package:san_deal/reminders.dart';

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

class FakeReminders implements Reminders {
  final scheduled = <({int id, DateTime at, String title, String body, String dealId})>[];
  int cancels = 0;
  int permissionAsks = 0;

  @override
  Future<void> init({required void Function(String dealId) onTap}) async {}
  @override
  Future<bool> ensurePermission() async {
    permissionAsks++;
    return true;
  }

  @override
  Future<void> cancelAll() async {
    cancels++;
    scheduled.clear();
  }

  @override
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String dealId,
  }) async =>
      scheduled.add((id: id, at: at, title: title, body: body, dealId: dealId));
}

class FakeCommunity implements Community {
  final reports = <(String, ReportKind)>[];
  final submitted = <Deal>[];
  bool fail = false;
  String? uid;

  @override
  String? get userId => uid;

  @override
  Future<void> report(String dealId, ReportKind kind) async {
    if (fail) throw CommunityError('offline');
    reports.add((dealId, kind));
  }

  @override
  Future<void> submit(Deal deal) async {
    if (fail) throw CommunityError('offline');
    submitted.add(deal);
  }
}
