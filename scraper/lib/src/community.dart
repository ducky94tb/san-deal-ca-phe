import 'package:deal_core/deal_core.dart';

import 'firestore.dart';
import 'pipeline.dart';

/// Reports older than this no longer count: codes run out, then get topped up.
const reportWindow = Duration(days: 14);

/// Longest note kept from a submitted deal.
const _maxNote = 2000;

/// A deal users sent in (`submissions/{id}`, see firestore.rules) and you
/// approved, as a feed deal. Null when it lacks what a deal needs.
Deal? communityDeal(FirestoreDoc doc) {
  final raw = doc.fields['deal'];
  if (raw is! Map) return null;
  final j = raw.cast<String, Object?>();
  final title = (j['title'] as String? ?? '').trim();
  final brand = j['brand'];
  if (title.isEmpty || brand is! String || Brands.byId(brand) == null) return null;
  final url = j['url'];
  final note = (j['note'] as String?)?.trim();
  try {
    return Deal.fromJson({
      ...j,
      'id': 'community:${doc.id}',
      'source': DealSource.community.name,
      'title': title,
      'url': url is String && url.startsWith('https://') ? url : null,
      'note': note == null || note.length <= _maxNote ? note : note.substring(0, _maxNote),
      'publishedAt': doc.createTime.toIso8601String(),
      'firstSeenAt': null,
      'reportsOk': null,
      'reportsGone': null,
    });
  } catch (_) {
    return null; // wrong field types
  }
}

typedef ReportCount = ({int ok, int gone});

/// "Still works" / "code is gone" votes per deal id from `reports/*`: one per
/// user and deal (the latest), within [reportWindow].
Map<String, ReportCount> countReports(List<FirestoreDoc> reports, {required DateTime now}) {
  final latest = <(String, String), FirestoreDoc>{};
  for (final r in reports) {
    final uid = r.fields['uid'], dealId = r.fields['dealId'];
    if (uid is! String || dealId is! String) continue;
    if (now.difference(r.updateTime) > reportWindow) continue;
    final key = (uid, dealId);
    final seen = latest[key];
    if (seen == null || r.updateTime.isAfter(seen.updateTime)) latest[key] = r;
  }
  final counts = <String, ReportCount>{};
  for (final MapEntry(key: (_, dealId), value: r) in latest.entries) {
    final kind = r.fields['kind'];
    if (kind != 'ok' && kind != 'gone') continue;
    final c = counts[dealId] ?? (ok: 0, gone: 0);
    counts[dealId] =
        kind == 'ok' ? (ok: c.ok + 1, gone: c.gone) : (ok: c.ok, gone: c.gone + 1);
  }
  return counts;
}

/// Puts the approved community deals and the report counts into [feed].
/// A null argument means it could not be read this run: what the feed
/// already has stays. Returns the feed and the community deals that are new.
(DealFeed, List<Deal>) applyCommunity(
  DealFeed feed, {
  List<Deal>? approved,
  Map<String, ReportCount>? reports,
  required DateTime now,
}) {
  var deals = feed.deals;
  final added = <Deal>[];
  if (approved != null) {
    final old = {for (final d in deals) d.id: d};
    deals = [
      for (final d in deals)
        if (d.source != DealSource.community) d,
      for (final d in approved)
        if (keepInFeed(d, now)) d.copyWith(firstSeenAt: old[d.id]?.firstSeenAt ?? now),
    ];
    added.addAll(deals.where((d) => d.source == DealSource.community && !old.containsKey(d.id)));
  }
  if (reports != null) {
    deals = [
      for (final d in deals)
        d.copyWith(
          reportsOk: reports[d.id]?.ok ?? 0,
          reportsGone: reports[d.id]?.gone ?? 0,
        ),
    ];
  }
  return (
    DealFeed(
      generatedAt: feed.generatedAt,
      deals: [...deals]..sort(compareDeals),
      sourcesCheckedAt: feed.sourcesCheckedAt,
    ),
    added,
  );
}
