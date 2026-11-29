/// Where the published deals feed lives (GitHub Pages, see README).
/// Set at build time:
///   `flutter run --dart-define=DEALS_URL=https://USER.github.io/REPO/deals.json`
/// Left empty, the app shows the sample feed bundled in assets/.
const dealsUrl = String.fromEnvironment('DEALS_URL');

const sampleFeedAsset = 'assets/sample_deals.json';

/// Deals first seen within this window get a "Mới" badge.
const newBadgeWindow = Duration(hours: 48);
