import 'package:deal_core/deal_core.dart';
import 'package:flutter/material.dart';

import '../ui.dart';
import '../widgets/deal_card.dart';
import 'deals_screen.dart';

/// Deals the user kept: running ones first, soonest-ending at the top, then
/// the ones that have ended.
class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.state(context);
    final t = state.now;
    bool ended(Deal d) => switch (statusOf(d, t)) {
          DealStatus.expired || DealStatus.stale => true,
          _ => false,
        };
    int byEnd(Deal a, Deal b) {
      final ea = a.validTo, eb = b.validTo;
      if (ea == null || eb == null) return (ea == null ? 1 : 0) - (eb == null ? 1 : 0);
      return ea.compareTo(eb);
    }

    final deals = [for (final s in state.saved) s.deal];
    final live = deals.where((d) => !ended(d)).toList()..sort(byEnd);
    final gone = deals.where(ended).toList()..sort(byEnd);

    return Scaffold(
      appBar: AppBar(title: const Text('Đã lưu')),
      body: deals.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.bookmark_border,
                      size: 48, color: Theme.of(context).colorScheme.outline),
                  const SizedBox(height: 8),
                  const Text(
                    'Bấm biểu tượng lưu trên deal để giữ lại và được nhắc trước hạn.',
                    textAlign: TextAlign.center,
                  ),
                ]),
              ),
            )
          : ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: [
              for (final d in [...live, ...gone])
                DealCard(deal: d, onTap: () => DealsScreen.openDeal(context, d)),
            ]),
    );
  }
}
