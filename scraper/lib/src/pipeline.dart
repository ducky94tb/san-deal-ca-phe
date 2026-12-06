import 'package:deal_core/deal_core.dart';

import 'sources/source.dart';

/// Expired deals stay in the feed this long so the app can show "vừa hết hạn".
const keepExpiredFor = Duration(days: 7);

/// Deals with no end date are dropped after this long.
const dropUndatedAfter = Duration(days: 180);

class RunResult {
  RunResult(this.feed, this.newDeals, this.errors);
  final DealFeed feed;

  /// Deals not in the previous feed.
  final List<Deal> newDeals;

  /// Source name -> error, for sources that failed this run.
  final Map<String, String> errors;
}

/// Runs each source that is due (see [PromoSource.minInterval]; [force]
/// runs all) and merges what they found into [previous].
Future<RunResult> runSources({
  required List<PromoSource> sources,
  required ScrapeContext ctx,
  required DealFeed? previous,
  bool force = false,
}) async {
  final fresh = <Deal>[];
  final errors = <String, String>{};
  final checked = {...?previous?.sourcesCheckedAt};
  for (final s in sources) {
    final last = checked[s.name];
    if (!force && last != null && ctx.now.difference(last) < s.minInterval) {
      ctx.log('${s.name}: skipped, read ${ctx.now.difference(last).inMinutes} min ago');
      continue;
    }
    try {
      final got = await s.fetch(ctx);
      ctx.log('${s.name}: ${got.length} new/updated deal(s)');
      fresh.addAll(got);
      checked[s.name] = ctx.now;
    } catch (e) {
      errors[s.name] = '$e';
      ctx.log('${s.name}: FAILED: $e');
    }
  }
  final (feed, added) = mergeFeed(previous, fresh, ctx.now);
  return RunResult(
    DealFeed(generatedAt: feed.generatedAt, deals: feed.deals, sourcesCheckedAt: checked),
    added,
    errors,
  );
}

/// Whether a deal still belongs in the feed: ended less than [keepExpiredFor]
/// ago, or undated and seen within [dropUndatedAfter].
bool keepInFeed(Deal d, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  if (d.validTo != null) {
    return !d.validTo!.isBefore(today.subtract(keepExpiredFor));
  }
  final seen = d.publishedAt ?? d.firstSeenAt ?? now;
  return now.difference(seen) <= dropUndatedAfter;
}

/// Previous deals plus fresh ones (fresh wins, first-seen time is kept),
/// minus deals long expired. Returns the feed and the deals that are new.
(DealFeed, List<Deal>) mergeFeed(DealFeed? previous, List<Deal> fresh, DateTime now) {
  final byId = {for (final d in previous?.deals ?? const <Deal>[]) d.id: d};
  final added = <Deal>[];
  for (final d in fresh) {
    final old = byId[d.id];
    final seen = d.copyWith(firstSeenAt: old?.firstSeenAt ?? now);
    if (old == null) added.add(seen);
    byId[d.id] = seen;
  }
  final deals = byId.values.where((d) => keepInFeed(d, now)).toList()..sort(compareDeals);
  final keptIds = deals.map((d) => d.id).toSet();
  return (
    DealFeed(generatedAt: now, deals: deals),
    added.where((d) => keptIds.contains(d.id)).toList(),
  );
}
