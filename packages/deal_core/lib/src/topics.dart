import 'brands.dart';

// Push topics shared by the scraper (sender) and the app (subscriber).
// A hot deal goes to: hot_<brand> AND any of pay_<method> it accepts.

String hotTopic(String brandId) => 'hot_$brandId';
String payTopic(PaymentMethod p) => 'pay_${p.name}';
