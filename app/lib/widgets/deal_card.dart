import 'package:deal_core/deal_core.dart';
import 'package:flutter/material.dart';

import '../ui.dart';

class DealCard extends StatelessWidget {
  const DealCard({super.key, required this.deal, required this.onTap});

  final Deal deal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.state(context);
    final theme = Theme.of(context);
    final color = brandColor(deal.brandId);
    final status = statusOf(deal, state.now);
    final ended = status == DealStatus.expired || status == DealStatus.stale;
    final hot = state.isHotDeal(deal);

    return Opacity(
      opacity: ended ? 0.55 : 1,
      child: Card(
        clipBehavior: Clip.antiAlias,
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        child: InkWell(
          onTap: onTap,
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(width: 5, color: color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                          child: Text(
                            '${brandName(deal.brandId).toUpperCase()} · ${deal.source.label}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: color,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                        if (state.isNew(deal) && !ended) ...[
                          const Pill('Mới', color: Colors.blue, strong: true),
                          const SizedBox(width: 4),
                        ],
                        if (state.isSaved(deal.id)) ...[
                          Icon(Icons.bookmark, size: 16, color: color),
                          const SizedBox(width: 4),
                        ],
                        if (reportedGone(deal) && !ended) ...[
                          const Pill('Báo hết mã', icon: Icons.report_outlined),
                          const SizedBox(width: 4),
                        ],
                        if (hot && !ended && !reportedGone(deal))
                          const Pill('Hời',
                              color: Color(0xFFE8590C),
                              icon: Icons.local_fire_department,
                              strong: true),
                      ]),
                      const SizedBox(height: 4),
                      Text(
                        dealHeadline(deal),
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        deal.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final p in deal.payments)
                          Pill(p.label, icon: Icons.account_balance_wallet_outlined),
                        for (final c in deal.codes.take(2))
                          Pill(c, icon: Icons.confirmation_number_outlined, color: color),
                        Pill(
                          validityLabel(deal, state.now),
                          icon: Icons.schedule,
                          color: status == DealStatus.active &&
                                  deal.validTo != null &&
                                  deal.validTo!.difference(state.now).inDays < 3
                              ? Colors.red
                              : null,
                        ),
                      ]),
                    ],
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
