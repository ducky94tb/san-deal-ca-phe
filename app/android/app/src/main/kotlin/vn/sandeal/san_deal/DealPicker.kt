package vn.sandeal.san_deal

import java.time.Duration
import java.time.Instant
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.OffsetDateTime
import java.time.ZoneId
import org.json.JSONArray
import org.json.JSONObject

/**
 * Picks the deal the widget shows. Mirrors pickWidgetDeal in
 * packages/deal_core/lib/src/widget_pick.dart: the first deal in feed order
 * (the scraper sorts it) that the user follows, can pay for, that runs
 * today and that users have not reported gone. Keep the two in step.
 */
object DealPicker {
    /** goneReportsNeeded in rules.dart. */
    private const val GONE_REPORTS_NEEDED = 3

    /** Undated deals count as ended after this long (staleAfter in rules.dart). */
    private val STALE_AFTER: Duration = Duration.ofDays(60)

    fun pick(
        deals: JSONArray,
        brands: Set<String>,
        payments: Set<String>,
        onlyUsable: Boolean,
        now: Instant = Instant.now(),
        zone: ZoneId = ZoneId.systemDefault(),
    ): JSONObject? {
        val today = LocalDate.ofInstant(now, zone)
        for (i in 0 until deals.length()) {
            val d = deals.optJSONObject(i) ?: continue
            if (d.optString("source") == "manual") continue
            if (d.optString("brand") !in brands) continue
            if (onlyUsable && !usable(d.optJSONArray("payments"), payments)) continue
            if (!running(d, today, now, zone)) continue
            if (reportedGone(d)) continue
            return d
        }
        return null
    }

    /**
     * The deal's big line. Feeds from before the scraper wrote "headline"
     * lack it: rebuild the short form of dealHeadline (format.dart).
     */
    fun headline(d: JSONObject): String {
        d.optString("headline").takeIf { it.isNotEmpty() }?.let { return it }
        fun vnd(v: Long) = "%,d".format(v).replace(',', '.') + "đ"
        return when (d.optString("type")) {
            "freeItem" -> "Miễn phí đồ uống"
            "bogo" -> "Mua 1 tặng 1"
            "amountOff" -> if (d.has("amountOff")) "Giảm " + vnd(d.optLong("amountOff")) else d.optString("title")
            "percentOff" -> if (d.has("percentOff")) "Giảm ${d.optInt("percentOff")}%" else d.optString("title")
            "freeship" -> "Miễn phí giao hàng"
            else -> d.optString("title")
        }
    }

    /** reportedGone in rules.dart. */
    private fun reportedGone(d: JSONObject): Boolean {
        val gone = d.optInt("reportsGone")
        return gone >= GONE_REPORTS_NEEDED && gone > d.optInt("reportsOk")
    }

    private fun usable(needed: JSONArray?, mine: Set<String>): Boolean {
        if (needed == null || needed.length() == 0) return true
        for (i in 0 until needed.length()) if (needed.optString(i) in mine) return true
        return false
    }

    private fun running(d: JSONObject, today: LocalDate, now: Instant, zone: ZoneId): Boolean {
        val end = date(d.optString("validTo"))
        if (end != null) {
            if (end.isBefore(today)) return false
        } else {
            val seen = instant(d.optString("publishedAt"), zone)
                ?: instant(d.optString("firstSeenAt"), zone)
            if (seen != null && Duration.between(seen, now) > STALE_AFTER) return false
        }
        val start = date(d.optString("validFrom"))
        return start == null || !start.isAfter(today)
    }

    private fun date(s: String): LocalDate? =
        if (s.length < 10) null else runCatching { LocalDate.parse(s.substring(0, 10)) }.getOrNull()

    /** Dart writes UTC times with "Z" and local times without an offset. */
    private fun instant(s: String, zone: ZoneId): Instant? {
        if (s.isEmpty()) return null
        return runCatching { OffsetDateTime.parse(s).toInstant() }.getOrNull()
            ?: runCatching { LocalDateTime.parse(s).atZone(zone).toInstant() }.getOrNull()
    }
}

/** Display name and colour per chain, from Brands.all in brands.dart. */
object BrandInfo {
    private val all = mapOf(
        "highlands" to ("Highlands Coffee" to 0xFFB22830),
        "phuclong" to ("Phúc Long" to 0xFF0B6E3A),
        "cong" to ("Cộng Cà Phê" to 0xFF4E5B31),
        "katinat" to ("Katinat" to 0xFF1F3A5F),
        "tch" to ("The Coffee House" to 0xFFE67E22),
        "starbucks" to ("Starbucks" to 0xFF00704A),
        "phela" to ("Phê La" to 0xFF7A5C3E),
        "trungnguyen" to ("Trung Nguyên E-Coffee" to 0xFF5D2E0C),
        "gongcha" to ("Gong Cha" to 0xFF9E1B32),
        "tocotoco" to ("TocoToco" to 0xFFC2185B),
        "mixue" to ("Mixue" to 0xFFE53935),
        "bobapop" to ("Bobapop" to 0xFF6A1B9A),
        "passio" to ("Passio Coffee" to 0xFF37474F),
    )

    fun name(id: String): String = all[id]?.first ?: id
    fun color(id: String): Int = (all[id]?.second ?: 0xFF607D8B).toInt()
}
