package vn.sandeal.san_deal

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createHotDealsChannel()
    }

    /**
     * "Deal hời" notification channel. Its id must match hotDealsChannelId in
     * packages/deal_core/lib/src/topics.dart (the scraper sends to it) and the
     * FCM default channel in AndroidManifest.xml. Creating an existing channel
     * is a no-op, so this is safe on every launch.
     */
    private fun createHotDealsChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            getString(R.string.hot_deals_channel_id),
            getString(R.string.hot_deals_channel_name),
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = getString(R.string.hot_deals_channel_description)
        }
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }
}
