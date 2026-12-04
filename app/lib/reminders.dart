import 'package:deal_core/deal_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'state.dart';

/// Scheduled notifications on the phone. [LocalReminders] is the real one;
/// tests use a fake.
abstract class Reminders {
  /// [onTap] gets the deal id of a reminder the user tapped, including the
  /// one that launched the app.
  Future<void> init({required void Function(String dealId) onTap});
  Future<bool> ensurePermission();

  /// Cancels every scheduled reminder (not notifications already shown).
  Future<void> cancelAll();
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String dealId,
  });
}

/// 09:00 local on the day before [d] ends, or null when it has no end date
/// or that moment is not after [now].
DateTime? reminderTime(Deal d, DateTime now) {
  final end = d.validTo;
  if (end == null) return null;
  final at = DateTime(end.year, end.month, end.day - 1, 9);
  return at.isAfter(now) ? at : null;
}

/// Notification id for a deal: FNV-1a over the id, kept to 31 bits.
/// [String.hashCode] would change between runs.
int reminderId(String dealId) {
  var h = 0x811c9dc5;
  for (final c in dealId.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xffffffff;
  }
  return h & 0x7fffffff;
}

/// Makes the scheduled reminders match the saved deals and the setting.
Future<void> syncReminders(Reminders r, AppState s) async {
  await r.cancelAll();
  if (!s.settings.remindSaved) return;
  for (final saved in s.saved) {
    final d = saved.deal;
    final at = reminderTime(d, s.now);
    if (at == null) continue;
    await r.schedule(
      id: reminderId(d.id),
      at: at,
      title: 'Mai hết hạn: ${dealHeadline(d)} – ${Brands.byId(d.brandId)?.name ?? d.brandId}',
      body: d.title,
      dealId: d.id,
    );
  }
}

class LocalReminders implements Reminders {
  final _plugin = FlutterLocalNotificationsPlugin();

  static const _channel = AndroidNotificationDetails(
    'saved_reminders',
    'Nhắc deal đã lưu',
    channelDescription: 'Báo một ngày trước khi deal bạn đã lưu hết hạn',
    importance: Importance.defaultImportance,
  );

  @override
  Future<void> init({required void Function(String dealId) onTap}) async {
    tzdata.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (e) {
      // Zone name the database lacks: assume Vietnam time.
      debugPrint('Timezone: $e');
      tz.setLocalLocation(tz.getLocation('Asia/Ho_Chi_Minh'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_launcher_monochrome'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        if (r.payload case final id? when id.isNotEmpty) onTap(id);
      },
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      final id = launch!.notificationResponse?.payload;
      if (id != null && id.isNotEmpty) onTap(id);
    }
  }

  @override
  Future<bool> ensurePermission() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  }

  @override
  Future<void> cancelAll() => _plugin.cancelAllPendingNotifications();

  @override
  Future<void> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required String dealId,
  }) =>
      _plugin.zonedSchedule(
        id: id,
        scheduledDate: tz.TZDateTime(
            tz.local, at.year, at.month, at.day, at.hour, at.minute),
        notificationDetails: const NotificationDetails(
          android: _channel,
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: title,
        body: body,
        payload: dealId,
      );
}
