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

/// The part of FCM that [PushService] needs; faked in tests.
abstract class TopicMessaging {
  /// True unless the user denied notifications.
  Future<bool> requestPermission();
  Future<void> subscribe(String topic);
  Future<void> unsubscribe(String topic);

  /// Fires when FCM issues this phone a new token. Topic subscriptions belong
  /// to the token, so a new token starts with none.
  Stream<String> get tokenRefresh;
}

class _Fcm implements TopicMessaging {
  final _fm = FirebaseMessaging.instance;

  @override
  Future<bool> requestPermission() async =>
      (await _fm.requestPermission()).authorizationStatus !=
      AuthorizationStatus.denied;
  @override
  Future<void> subscribe(String topic) => _fm.subscribeToTopic(topic);
  @override
  Future<void> unsubscribe(String topic) => _fm.unsubscribeFromTopic(topic);
  @override
  Stream<String> get tokenRefresh => _fm.onRegistered;
}

/// Firebase Cloud Messaging, when Firebase is configured (see
/// firebase_options.dart). Without it every method is a no-op.
class PushService {
  PushService(this._prefs);

  static const _kTopics = 'push.topics.v1';
  final SharedPreferences _prefs;
  TopicMessaging? _messaging;
  StreamSubscription<String>? _tokenSub;
  Settings? _last;

  bool get available => _messaging != null;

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
    attach(_Fcm());
    final fm = FirebaseMessaging.instance;
    await fm.setForegroundNotificationPresentationOptions(
        alert: true, badge: true, sound: true);
    FirebaseMessaging.onMessage.listen(_foreground.add);
    FirebaseMessaging.onMessageOpenedApp.listen(_open);
    final initial = await fm.getInitialMessage();
    if (initial != null) _open(initial);
  }

  /// Uses [m] for topics, and re-subscribes whenever its token changes.
  @visibleForTesting
  void attach(TopicMessaging m) {
    _messaging = m;
    _tokenSub?.cancel();
    _tokenSub = m.tokenRefresh.listen((_) {
      final s = _last;
      if (s != null) sync(s);
    });
  }

  void _open(RemoteMessage m) {
    final id = m.data['dealId'];
    if (id is String) _opened.add(id);
  }

  /// Makes the phone follow exactly [topicsFor]. Every wanted topic is
  /// subscribed each time, not only new ones: FCM can drop subscriptions
  /// (new token, reinstall) without the app knowing, and subscribing to a
  /// topic the phone already follows is harmless.
  Future<void> sync(Settings s) async {
    final m = _messaging;
    if (m == null) return;
    _last = s;
    if (s.notify && !await m.requestPermission()) return;
    final want = topicsFor(s);
    final had = (_prefs.getStringList(_kTopics) ?? const <String>[]).toSet();
    try {
      for (final t in want) {
        await m.subscribe(t);
      }
      for (final t in had.difference(want)) {
        await m.unsubscribe(t);
      }
      await _prefs.setStringList(_kTopics, want.toList());
    } catch (e) {
      debugPrint('Topic sync failed: $e');
    }
  }
}
