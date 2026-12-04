import 'brands.dart';
import 'deal.dart';

/// How much using [d] once probably saved, in VND, to prefill the
/// "Tôi đã dùng" field. Null when there is no sensible guess.
int? estimatedSaving(Deal d) {
  final price = Brands.byId(d.brandId)?.typicalPrice;
  return switch (d.type) {
    DealType.amountOff => d.amountOff,
    DealType.percentOff when d.maxDiscount != null => d.maxDiscount,
    DealType.percentOff when d.percentOff != null && price != null =>
      price * d.percentOff! ~/ 100,
    DealType.bogo || DealType.freeItem => price,
    _ => null,
  };
}
