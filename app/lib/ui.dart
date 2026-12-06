import 'package:deal_core/deal_core.dart';
import 'package:flutter/material.dart';

import 'community.dart';
import 'push.dart';
import 'reminders.dart';
import 'state.dart';
import 'telemetry.dart';

/// Gives every screen the app state, push service and telemetry.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({
    super.key,
    required AppState state,
    required this.push,
    this.telemetry = const Telemetry.off(),
    this.reminders,
    this.community,
    required super.child,
  }) : super(notifier: state);

  final PushService push;
  final Telemetry telemetry;

  /// Null in tests that don't need reminders.
  final Reminders? reminders;

  /// Null when Firebase is off (and in most tests): no reports, no sending.
  final Community? community;

  static AppScope _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;
  static AppState state(BuildContext context) => _of(context).notifier!;
  static PushService pushOf(BuildContext context) => _of(context).push;
  static Telemetry telemetryOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.telemetry;
  static Reminders? remindersOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.reminders;
  static Community? communityOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.community;
}

Color brandColor(String brandId) {
  final b = Brands.byId(brandId);
  return b == null ? Colors.blueGrey : Color(b.colorHex);
}

String brandName(String brandId) => Brands.byId(brandId)?.name ?? brandId;

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.color, this.icon, this.strong = false});

  final String text;
  final Color? color;
  final IconData? icon;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = color ?? scheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: strong ? c : c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: strong ? Colors.white : c),
          const SizedBox(width: 3),
        ],
        Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: strong ? Colors.white : c,
          ),
        ),
      ]),
    );
  }
}

/// "HSD 31/12" or "Đã hết hạn" for a card.
String validityLabel(Deal d, DateTime now) {
  final status = statusOf(d, now);
  return switch (status) {
    DealStatus.expired => 'Hết hạn ${formatDate(d.validTo!)}',
    DealStatus.stale => status.label,
    DealStatus.upcoming => 'Từ ${formatDate(d.validFrom!)}',
    DealStatus.active when d.validTo != null => () {
        final days = DateTime(d.validTo!.year, d.validTo!.month, d.validTo!.day)
            .difference(DateTime(now.year, now.month, now.day))
            .inDays;
        if (days == 0) return 'Hết hạn hôm nay';
        if (days <= 3) return 'Còn $days ngày';
        return 'HSD ${formatDate(d.validTo!)}';
      }(),
    _ => 'Chưa rõ hạn',
  };
}
