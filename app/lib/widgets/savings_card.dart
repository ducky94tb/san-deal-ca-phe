import 'package:deal_core/deal_core.dart';
import 'package:flutter/material.dart';

/// The month's savings, shown at the top of the Tiết kiệm tab and saved as
/// the picture users share.
class SavingsCard extends StatelessWidget {
  const SavingsCard({
    super.key,
    required this.year,
    required this.month,
    required this.total,
    required this.count,
  });

  final int year;
  final int month;
  final int total;
  final int count;

  @override
  Widget build(BuildContext context) {
    const onCard = Colors.white;
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFB22830), Color(0xFF7A1A20)],
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.local_cafe, color: onCard, size: 18),
          const SizedBox(width: 6),
          Text('Săn Deal',
              style: t.labelLarge?.copyWith(color: onCard, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 14),
        Text('Tháng $month/$year mình đã tiết kiệm',
            style: t.bodyMedium?.copyWith(color: onCard.withValues(alpha: 0.85))),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(formatVnd(total),
              style: t.displaySmall
                  ?.copyWith(color: onCard, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 4),
        Text('$count lần dùng deal',
            style: t.bodyMedium?.copyWith(color: onCard.withValues(alpha: 0.85))),
      ]),
    );
  }
}
