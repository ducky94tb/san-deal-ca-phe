import 'brands.dart';

// Push topics shared by the scraper (sender) and the app (subscriber).
// A hot deal goes to: hot_<brand> AND any of pay_<method> it accepts.

/// Android notification channel "Deal hời". Created by the app in
/// app/android/.../MainActivity.kt (id in res/values/strings.xml).
const hotDealsChannelId = 'hot_deals';

String hotTopic(String brandId) => 'hot_$brandId';
String payTopic(PaymentMethod p) => 'pay_${p.name}';
