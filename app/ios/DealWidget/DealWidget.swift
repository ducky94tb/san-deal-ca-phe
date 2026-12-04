import SwiftUI
import WidgetKit

private let appGroup = "group.vn.sandeal.sandeal"

struct DealEntry: TimelineEntry {
    let date: Date
    let deal: WidgetDeal?
}

/// Fetches deals.json every few hours and picks with the filters the app
/// saved (lib/home_widget_bridge.dart). Offline: the last feed it fetched,
/// else the deal the app picked.
struct Provider: TimelineProvider {
    private var store: UserDefaults? { UserDefaults(suiteName: appGroup) }

    private var cacheURL: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appendingPathComponent("widget-feed.json")
    }

    func placeholder(in context: Context) -> DealEntry {
        DealEntry(date: Date(), deal: WidgetDeal([
            "id": "", "brand": "highlands", "type": "bogo",
            "title": "Phin Sữa Đá khi trả bằng ví", "validTo": "2026-12-31",
        ]))
    }

    func getSnapshot(in context: Context, completion: @escaping (DealEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entry(from: cachedFeed()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DealEntry>) -> Void) {
        let next = Date().addingTimeInterval(3 * 3600)
        guard let s = store?.string(forKey: "feedUrl"), let url = URL(string: s) else {
            completion(Timeline(entries: [entry(from: cachedFeed())], policy: .after(next)))
            return
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        URLSession.shared.dataTask(with: request) { data, response, _ in
            var feed = cachedFeed()
            if let data, (response as? HTTPURLResponse)?.statusCode == 200, deals(in: data) != nil {
                if let url = cacheURL { try? data.write(to: url, options: .atomic) }
                feed = data
            }
            completion(Timeline(entries: [entry(from: feed)], policy: .after(next)))
        }.resume()
    }

    private func cachedFeed() -> Data? {
        guard let url = cacheURL else { return nil }
        return try? Data(contentsOf: url)
    }

    private func deals(in feed: Data?) -> [[String: Any]]? {
        guard let feed,
              let json = try? JSONSerialization.jsonObject(with: feed) as? [String: Any]
        else { return nil }
        return json["deals"] as? [[String: Any]]
    }

    private func strings(_ key: String) -> Set<String> {
        guard let s = store?.string(forKey: key), let d = s.data(using: .utf8),
              let a = try? JSONSerialization.jsonObject(with: d) as? [String]
        else { return [] }
        return Set(a)
    }

    private func entry(from feed: Data?) -> DealEntry {
        if let list = deals(in: feed) {
            let picked = DealPicker.pick(
                list,
                brands: strings("brands"),
                payments: strings("payments"),
                onlyUsable: store?.string(forKey: "onlyUsable") != "false"
            )
            return DealEntry(date: Date(), deal: picked.flatMap(WidgetDeal.init))
        }
        if let s = store?.string(forKey: "fallback"), let d = s.data(using: .utf8),
           let json = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
            return DealEntry(date: Date(), deal: WidgetDeal(json))
        }
        return DealEntry(date: Date(), deal: nil)
    }
}

struct DealWidgetView: View {
    let entry: DealEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        content
            .widgetURL(link)
            .widgetBackground(Color(UIColor.systemBackground))
    }

    private var link: URL? {
        guard let id = entry.deal?.id, !id.isEmpty,
              let encoded = id.addingPercentEncoding(withAllowedCharacters: .alphanumerics)
        else { return URL(string: "sandeal://home?homeWidget") }
        return URL(string: "sandeal://deal/\(encoded)?homeWidget")
    }

    @ViewBuilder private var content: some View {
        if let deal = entry.deal {
            let color = Color(rgb: BrandInfo.rgb(deal.brand))
            HStack(spacing: 0) {
                Rectangle().fill(color).frame(width: 5)
                VStack(alignment: .leading, spacing: 3) {
                    Text(BrandInfo.name(deal.brand).uppercased())
                        .font(.caption2.weight(.bold))
                        .foregroundColor(color)
                        .lineLimit(1)
                    Text(deal.headline)
                        .font(family == .systemSmall ? .headline : .title3.weight(.bold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                    if family != .systemSmall {
                        Text(deal.title)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                    if let until = deal.until {
                        Text(until).font(.caption2).foregroundColor(.secondary)
                    }
                }
                .padding(12)
                Spacer(minLength: 0)
            }
        } else {
            Text("Chưa có deal hợp với bạn")
                .font(.footnote)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding()
        }
    }
}

@main
struct DealWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DealWidget", provider: Provider()) { entry in
            DealWidgetView(entry: entry)
        }
        .configurationDisplayName("Deal hôm nay")
        .description("Deal tốt nhất hôm nay bạn dùng được")
        .supportedFamilies([.systemSmall, .systemMedium])
        .noContentMargins()
    }
}

extension Color {
    init(rgb: UInt32) {
        self.init(
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255
        )
    }
}

extension View {
    /// iOS 17 wants the widget's background declared this way.
    @ViewBuilder func widgetBackground(_ color: Color) -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            containerBackground(color, for: .widget)
        } else {
            background(color)
        }
    }
}

extension WidgetConfiguration {
    /// The colour strip runs to the edge; iOS 17 would inset it.
    func noContentMargins() -> some WidgetConfiguration {
        if #available(iOSApplicationExtension 17.0, *) {
            return contentMarginsDisabled()
        } else {
            return self
        }
    }
}
