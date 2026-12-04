package vn.sandeal.san_deal

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import org.json.JSONArray
import org.json.JSONObject

/**
 * Home-screen widget: the best deal the user can use today. Picks from the
 * feed the worker downloaded, with the filters the app saved (see
 * lib/home_widget_bridge.dart); before the first download, shows the deal
 * the app picked.
 */
class DealWidgetProvider : HomeWidgetProvider() {

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        DealWidgetWorker.schedule(context)
        DealWidgetWorker.refreshSoon(context)
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        DealWidgetWorker.cancel(context)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        DealWidgetWorker.schedule(context)
        val feed = DealWidgetWorker.feedFile(context)
        if (!feed.exists() || System.currentTimeMillis() - feed.lastModified() > STALE_MS) {
            DealWidgetWorker.refreshSoon(context)
        }
        val deal = pick(context, widgetData)
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, render(context, deal))
        }
    }

    private fun pick(context: Context, data: SharedPreferences): JSONObject? {
        val brands = strings(data.getString("brands", null))
        val payments = strings(data.getString("payments", null))
        val onlyUsable = data.getString("onlyUsable", "true") != "false"
        val feed = DealWidgetWorker.feedFile(context)
        if (feed.exists()) {
            val deals = runCatching { JSONObject(feed.readText()).getJSONArray("deals") }.getOrNull()
            if (deals != null) return DealPicker.pick(deals, brands, payments, onlyUsable)
        }
        val fallback = data.getString("fallback", null)
        return if (fallback.isNullOrEmpty()) null else runCatching { JSONObject(fallback) }.getOrNull()
    }

    private fun strings(json: String?): Set<String> {
        val a = runCatching { JSONArray(json ?: "[]") }.getOrNull() ?: return emptySet()
        return (0 until a.length()).map { a.optString(it) }.toSet()
    }

    private fun render(context: Context, deal: JSONObject?): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.deal_widget)
        val uri = deal?.let { Uri.parse("sandeal://deal/${Uri.encode(it.optString("id"))}?homeWidget") }
        views.setOnClickPendingIntent(
            R.id.widget_root,
            HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, uri),
        )
        if (deal == null) {
            views.setViewVisibility(R.id.widget_deal, View.GONE)
            views.setViewVisibility(R.id.widget_empty, View.VISIBLE)
            views.setInt(R.id.widget_strip, "setBackgroundColor", 0xFF9E9E9E.toInt())
            return views
        }
        val brand = deal.optString("brand")
        views.setViewVisibility(R.id.widget_deal, View.VISIBLE)
        views.setViewVisibility(R.id.widget_empty, View.GONE)
        views.setInt(R.id.widget_strip, "setBackgroundColor", BrandInfo.color(brand))
        views.setTextViewText(R.id.widget_brand, BrandInfo.name(brand).uppercase())
        views.setTextColor(R.id.widget_brand, BrandInfo.color(brand))
        views.setTextViewText(R.id.widget_headline, DealPicker.headline(deal))
        views.setTextViewText(R.id.widget_title, deal.optString("title"))
        val end = deal.optString("validTo").takeIf { it.length >= 10 }
            ?.let { runCatching { LocalDate.parse(it.substring(0, 10)) }.getOrNull() }
        views.setTextViewText(
            R.id.widget_until,
            end?.let { "HSD " + it.format(DateTimeFormatter.ofPattern("dd/MM")) } ?: "",
        )
        return views
    }

    companion object {
        private const val STALE_MS = 3 * 60 * 60 * 1000L
    }
}
