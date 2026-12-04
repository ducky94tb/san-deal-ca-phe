/// Where the published deals feed lives (GitHub Pages, written by the
/// "Scrape deals" workflow). Override at build time if you fork the repo:
///   `flutter run --dart-define=DEALS_URL=https://USER.github.io/REPO/deals.json`
/// Pass an empty value to use the sample feed bundled in assets/.
const dealsUrl = String.fromEnvironment(
  'DEALS_URL',
  defaultValue: 'https://ducky94tb.github.io/san-deal-ca-phe/deals.json',
);

const sampleFeedAsset = 'assets/sample_deals.json';

/// Deals first seen within this window get a "Mới" badge.
const newBadgeWindow = Duration(hours: 48);

/// The app's web pages, published to GitHub Pages with the feed (site/).
const siteUrl = String.fromEnvironment(
  'SITE_URL',
  defaultValue: 'https://ducky94tb.github.io/san-deal-ca-phe',
);
const privacyUrl = '$siteUrl/privacy.html';

/// Where users report bugs and send feedback.
const feedbackUrl = 'https://github.com/ducky94tb/san-deal-ca-phe/issues';
