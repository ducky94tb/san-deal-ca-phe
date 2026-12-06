import 'brands.dart';
import 'deal.dart';

/// Default "deal hời" line: 20.000đ off or more.
const defaultHotThreshold = 20000;

/// Deals with no end date are treated as stale after this long.
const staleAfter = Duration(days: 60);

/// "Code is gone" reports a deal needs before it drops to the bottom.
const goneReportsNeeded = 3;

/// Enough users say the code no longer works, and more say so than not.
bool reportedGone(Deal d) =>
    d.reportsGone >= goneReportsNeeded && d.reportsGone > d.reportsOk;

/// A deal is "hời" when it is a free drink, buy-one-get-one, or saves at
/// least [threshold] VND (for percent deals: their cap; uncapped >= 50%).
bool isHot(Deal d, {int threshold = defaultHotThreshold}) => switch (d.type) {
      DealType.freeItem || DealType.bogo => true,
      DealType.amountOff => (d.amountOff ?? 0) >= threshold,
      DealType.percentOff => d.maxDiscount != null
          ? d.maxDiscount! >= threshold
          : (d.percentOff ?? 0) >= 50,
      _ => false,
    };

enum DealStatus {
  active('Đang diễn ra'),
  upcoming('Sắp diễn ra'),
  expired('Đã hết hạn'),
  stale('Có thể đã hết');

  const DealStatus(this.label);
  final String label;
}

DealStatus statusOf(Deal d, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  if (d.validTo != null) {
    if (d.validTo!.isBefore(today)) return DealStatus.expired;
  } else {
    final seen = d.publishedAt ?? d.firstSeenAt;
    if (seen != null && now.difference(seen) > staleAfter) {
      return DealStatus.stale;
    }
  }
  if (d.validFrom != null && d.validFrom!.isAfter(now)) {
    return DealStatus.upcoming;
  }
  return DealStatus.active;
}

/// Whether someone holding [mine] can use [d].
bool usableWith(Deal d, Set<PaymentMethod> mine) =>
    d.payments.isEmpty || d.payments.any(mine.contains);

/// Sort: reported-gone deals last; otherwise hot first, then soonest-ending,
/// then newest.
int compareDeals(Deal a, Deal b, {int threshold = defaultHotThreshold}) {
  final ga = reportedGone(a), gb = reportedGone(b);
  if (ga != gb) return ga ? 1 : -1;
  final ha = isHot(a, threshold: threshold), hb = isHot(b, threshold: threshold);
  if (ha != hb) return ha ? -1 : 1;
  final ea = a.validTo, eb = b.validTo;
  if (ea != null && eb != null && ea != eb) return ea.compareTo(eb);
  if ((ea == null) != (eb == null)) return ea != null ? -1 : 1;
  final pa = a.publishedAt ?? a.firstSeenAt ?? DateTime(2000);
  final pb = b.publishedAt ?? b.firstSeenAt ?? DateTime(2000);
  return pb.compareTo(pa);
}
