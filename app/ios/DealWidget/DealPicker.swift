import Foundation

/// A deal from deals.json, as the widget needs it.
struct WidgetDeal {
    let id: String
    let brand: String
    let headline: String
    let title: String
    let validTo: String?

    init?(_ d: [String: Any]) {
        guard let id = d["id"] as? String, let brand = d["brand"] as? String else { return nil }
        self.id = id
        self.brand = brand
        self.title = d["title"] as? String ?? ""
        self.headline = DealPicker.headline(d)
        self.validTo = d["validTo"] as? String
    }

    /// "HSD 31/12", or nil without an end date.
    var until: String? {
        guard let v = validTo, v.count >= 10 else { return nil }
        let parts = v.prefix(10).split(separator: "-")
        guard parts.count == 3 else { return nil }
        return "HSD \(parts[2])/\(parts[1])"
    }
}

/// Mirrors pickWidgetDeal in packages/deal_core/lib/src/widget_pick.dart
/// (and DealPicker.kt): the first deal in feed order that the user follows,
/// can pay for, that runs today and that users have not reported gone.
/// Keep them in step.
enum DealPicker {
    /// goneReportsNeeded in rules.dart.
    static let goneReportsNeeded = 3

    /// staleAfter in rules.dart.
    static let staleAfter: TimeInterval = 60 * 24 * 3600

    static func pick(
        _ deals: [[String: Any]],
        brands: Set<String>,
        payments: Set<String>,
        onlyUsable: Bool,
        now: Date = Date()
    ) -> [String: Any]? {
        let today = dayString(now)
        for d in deals {
            if d["source"] as? String == "manual" { continue }
            guard let brand = d["brand"] as? String, brands.contains(brand) else { continue }
            if onlyUsable {
                let needed = d["payments"] as? [String] ?? []
                if !needed.isEmpty && needed.allSatisfy({ !payments.contains($0) }) { continue }
            }
            if let end = (d["validTo"] as? String)?.prefix(10) {
                if end < today { continue }
            } else if let seen = instant(d["publishedAt"]) ?? instant(d["firstSeenAt"]),
                      now.timeIntervalSince(seen) > staleAfter {
                continue
            }
            if let start = (d["validFrom"] as? String)?.prefix(10), start > today { continue }
            let gone = d["reportsGone"] as? Int ?? 0
            if gone >= goneReportsNeeded && gone > (d["reportsOk"] as? Int ?? 0) { continue }
            return d
        }
        return nil
    }

    /// The big line: the feed's "headline", or the short form of
    /// dealHeadline (format.dart) for feeds written before that field.
    static func headline(_ d: [String: Any]) -> String {
        if let h = d["headline"] as? String, !h.isEmpty { return h }
        let title = d["title"] as? String ?? ""
        switch d["type"] as? String {
        case "freeItem": return "Miễn phí đồ uống"
        case "bogo": return "Mua 1 tặng 1"
        case "amountOff":
            if let v = d["amountOff"] as? Int { return "Giảm \(vnd(v))" }
            return title
        case "percentOff":
            if let p = d["percentOff"] as? Int { return "Giảm \(p)%" }
            return title
        case "freeship": return "Miễn phí giao hàng"
        default: return title
        }
    }

    static func vnd(_ v: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = "."
        f.usesGroupingSeparator = true
        return (f.string(from: NSNumber(value: v)) ?? "\(v)") + "đ"
    }

    private static func dayString(_ d: Date) -> Substring {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return Substring(f.string(from: d))
    }

    /// Dart writes UTC times with "Z" and local times without an offset.
    private static func instant(_ v: Any?) -> Date? {
        guard let s = v as? String, !s.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = iso.date(from: s) { return d }
        iso.formatOptions = [.withInternetDateTime]
        if let d = iso.date(from: s) { return d }
        let local = DateFormatter()
        local.locale = Locale(identifier: "en_US_POSIX")
        for format in ["yyyy-MM-dd'T'HH:mm:ss.SSSSSS", "yyyy-MM-dd'T'HH:mm:ss.SSS", "yyyy-MM-dd'T'HH:mm:ss"] {
            local.dateFormat = format
            if let d = local.date(from: s) { return d }
        }
        return nil
    }
}

/// Display name and colour per chain, from Brands.all in brands.dart.
enum BrandInfo {
    private static let all: [String: (String, UInt32)] = [
        "highlands": ("Highlands Coffee", 0xB22830),
        "phuclong": ("Phúc Long", 0x0B6E3A),
        "cong": ("Cộng Cà Phê", 0x4E5B31),
        "katinat": ("Katinat", 0x1F3A5F),
        "tch": ("The Coffee House", 0xE67E22),
        "starbucks": ("Starbucks", 0x00704A),
        "phela": ("Phê La", 0x7A5C3E),
        "trungnguyen": ("Trung Nguyên E-Coffee", 0x5D2E0C),
        "gongcha": ("Gong Cha", 0x9E1B32),
        "tocotoco": ("TocoToco", 0xC2185B),
        "mixue": ("Mixue", 0xE53935),
        "bobapop": ("Bobapop", 0x6A1B9A),
        "passio": ("Passio Coffee", 0x37474F),
    ]

    static func name(_ id: String) -> String { all[id]?.0 ?? id }
    static func rgb(_ id: String) -> UInt32 { all[id]?.1 ?? 0x607D8B }
}
