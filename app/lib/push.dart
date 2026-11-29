import 'dart:async';

import 'package:deal_core/deal_core.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';
import 'state.dart';

/// The topics a phone with [s] should follow: the hot deals of each followed
/// brand, plus one topic per payment method the user has. The scraper sends
/// each hot deal to "brand topic AND any of its payment topics".
Set<String> topicsFor(Settings s) => s.notify
    ? {
        for (final b in s.brands) hotTopic(b),
        for (final p in s.myPayments) payTopic(p),
      }
    : {};

/// Firebase Cloud Messaging, when Firebase is configured (see
/// firebase_options.dart). Without it every method is a no-op.
class PushService {
  PushService(this._prefs);

  static const _kTopics = 'push.topics.v1';
  final SharedPreferences _prefs;
  bool available = false;

  /// Deal ids from tapped notifications.
  final _opened = StreamController<String>.broadcast();
  Stream<String> get openedDeals => _opened.stream;

  /// Hot deals that arrived while the app was open.
  final _foreground = StreamController<RemoteMessage>.broadcast();
  Stream<RemoteMessage> get foregroundMessages => _foreground.stream;

  Future<void> init() async {
    try {
      await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform);
    } catch (e) {
      debugPrint('Push off: $e');
      return;
    }
    available = true;
    final fm = FirebaseMessaging.instance;
    await fm.setForegroundNotificationPresentationOptions(
        alert: true, badge: true, sound: true);
    FirebaseMessaging.onMessage.listen(_foreground.add);
    FirebaseMessaging.onMessageOpenedApp.listen(_open);
    final initial = await fm.getInitialMessage();
    if (initial != null) _open(initial);
  }

  void _open(RemoteMessage m) {
    final id = m.data['dealId'];
    if (id is String) _opened.add(id);
  }

  /// Subscribes/unsubscribes so the phone follows exactly [topicsFor].
  Future<void> sync(Settings s) async {
    if (!available) return;
    final fm = FirebaseMessaging.instance;
    if (s.notify) {
      final perm = await fm.requestPermission();
      if (perm.authorizationStatus == AuthorizationStatus.denied) return;
    }
    final want = topicsFor(s);
    final have = (_prefs.getStringList(_kTopics) ?? const <String>[]).toSet();
    try {
      for (final t in want.difference(have)) {
        await fm.subscribeToTopic(t);
      }
      for (final t in have.difference(want)) {
        await fm.unsubscribeFromTopic(t);
      }
      await _prefs.setStringList(_kTopics, want.toList());
    } catch (e) {
      debugPrint('Topic sync failed: $e');
    }
  }
}
