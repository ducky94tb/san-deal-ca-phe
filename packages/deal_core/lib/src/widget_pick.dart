import 'brands.dart';
import 'deal.dart';
import 'rules.dart';

/// The deal a home-screen widget shows: the first one, in feed order (the
/// scraper sorts the feed with [compareDeals]), that the user follows, can
/// pay for, that runs today and that users have not reported gone. The Android and iOS widgets repeat these
/// rules natively; keep them in step.
Deal? pickWidgetDeal(
  Iterable<Deal> deals, {
  required Set<String> brands,
  required Set<PaymentMethod> payments,
  required bool onlyUsable,
  required DateTime now,
}) {
  for (final d in deals) {
    if (d.source == DealSource.manual) continue;
    if (!brands.contains(d.brandId)) continue;
    if (onlyUsable && !usableWith(d, payments)) continue;
    if (statusOf(d, now) != DealStatus.active) continue;
    if (reportedGone(d)) continue;
    return d;
  }
  return null;
}
