package my.noorsolat.noor_solat

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.widget.RemoteViews
import androidx.core.content.ContextCompat

/**
 * Enjin pemaparan Widget Skrin Utama NoorSolat (Kompak 4x2, Sederhana 4x3, Penuh 4x4).
 *
 * - Mengikut warna UI telefon pengguna secara automatik (Material You Dynamic Color pada Android 12+
 *   dan Mod Gelap/Cerah automatik pada semua versi Android).
 * - Memaparkan kesemua 8 waktu JAKIM: Imsak, Subuh, Syuruk, Dhuha, Zohor, Asar, Maghrib, Isyak.
 * - Menyorot (highlight) waktu solat semasa secara masa nyata dan menjadualkan kemas kini automatik
 *   tepat pada pertukaran waktu solat seterusnya.
 */
object NoorSolatWidgetRenderer {
    const val PREFS_NAME = "noor_solat_widget_prefs"
    const val ACTION_REFRESH_WIDGETS = "my.noorsolat.noor_solat.ACTION_REFRESH_WIDGETS"

    private data class SlotBinding(
        val key: String,
        val displayName: String,
        val largeLabel: String,
        val containerId: Int,
        val labelId: Int,
        val timeId: Int,
    )

    private val allSlots = listOf(
        SlotBinding("imsak", "Imsak", "Imsak (Puasa)", R.id.slot_imsak, R.id.label_imsak, R.id.time_imsak),
        SlotBinding("fajr", "Subuh", "Subuh (Mula Puasa)", R.id.slot_fajr, R.id.label_fajr, R.id.time_fajr),
        SlotBinding("syuruk", "Syuruk", "Syuruk", R.id.slot_syuruk, R.id.label_syuruk, R.id.time_syuruk),
        SlotBinding("dhuha", "Dhuha", "Dhuha", R.id.slot_dhuha, R.id.label_dhuha, R.id.time_dhuha),
        SlotBinding("dhuhr", "Zohor", "Zohor", R.id.slot_dhuhr, R.id.label_dhuhr, R.id.time_dhuhr),
        SlotBinding("asr", "Asar", "Asar", R.id.slot_asr, R.id.label_asr, R.id.time_asr),
        SlotBinding("maghrib", "Maghrib", "Maghrib (Berbuka)", R.id.slot_maghrib, R.id.label_maghrib, R.id.time_maghrib),
        SlotBinding("isha", "Isyak", "Isyak", R.id.slot_isha, R.id.label_isha, R.id.time_isha),
    )

    fun saveWidgetData(context: Context, payload: Map<String, Any?>) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val editor = prefs.edit()
        for ((key, value) in payload) {
            when (value) {
                is String -> editor.putString(key, value)
                is Int -> editor.putLong(key, value.toLong())
                is Long -> editor.putLong(key, value)
                is Boolean -> editor.putBoolean(key, value)
            }
        }
        editor.apply()
        updateAllWidgets(context)
    }

    fun updateAllWidgets(context: Context) {
        val manager = AppWidgetManager.getInstance(context)

        val providers = listOf(
            NoorSolatCompactWidgetProvider::class.java to WidgetSize.COMPACT,
            NoorSolatMediumWidgetProvider::class.java to WidgetSize.MEDIUM,
            NoorSolatLargeWidgetProvider::class.java to WidgetSize.LARGE,
        )

        var hasAnyWidget = false
        for ((providerClass, size) in providers) {
            val component = ComponentName(context, providerClass)
            val ids = manager.getAppWidgetIds(component)
            if (ids.isNotEmpty()) {
                hasAnyWidget = true
                for (id in ids) {
                    val views = buildRemoteViews(context, size)
                    manager.updateAppWidget(id, views)
                }
            }
        }

        if (hasAnyWidget) {
            scheduleNextTransitionAlarm(context)
        }
    }

    fun updateSingleWidget(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        size: WidgetSize,
    ) {
        val views = buildRemoteViews(context, size)
        manager.updateAppWidget(appWidgetId, views)
        scheduleNextTransitionAlarm(context)
    }

    private fun buildRemoteViews(context: Context, size: WidgetSize): RemoteViews {
        val layoutRes = when (size) {
            WidgetSize.COMPACT -> R.layout.widget_noor_solat_compact
            WidgetSize.MEDIUM -> R.layout.widget_noor_solat_medium
            WidgetSize.LARGE -> R.layout.widget_noor_solat_large
        }

        val views = RemoteViews(context.packageName, layoutRes)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

        val zoneLabel = prefs.getString("zone_label", "WLY01 • Kuala Lumpur") ?: "WLY01 • Kuala Lumpur"
        val hijriLabel = prefs.getString("hijri_label", "Buka MySolat untuk segerak JAKIM") ?: ""
        val fastingLabel = prefs.getString("fasting_summary", "Imsak & Berbuka mengikut jadual rasmi JAKIM") ?: ""

        val nowMs = System.currentTimeMillis()
        val currentKey = resolveCurrentPrayerKey(prefs, nowMs)
        val nextInfo = resolveNextPrayerSummary(prefs, nowMs)
        val currentDisplay = allSlots.firstOrNull { it.key == currentKey }?.displayName ?: "Solat"

        views.setTextViewText(R.id.widget_zone, zoneLabel)
        views.setTextViewText(R.id.widget_hijri, hijriLabel)
        views.setTextViewText(R.id.widget_current_badge, "Semasa: $currentDisplay")

        if (size == WidgetSize.MEDIUM || size == WidgetSize.LARGE) {
            views.setTextViewText(R.id.widget_next_info, nextInfo)
        }
        if (size == WidgetSize.LARGE) {
            views.setTextViewText(R.id.widget_fasting_summary, fastingLabel)
        }

        val activeText = ContextCompat.getColor(context, R.color.widget_active_text)
        val activeSub = ContextCompat.getColor(context, R.color.widget_active_subtext)
        val normalPrimary = ContextCompat.getColor(context, R.color.widget_text_primary)
        val normalSecondary = ContextCompat.getColor(context, R.color.widget_text_secondary)

        for (slot in allSlots) {
            val isCurrent = slot.key == currentKey
            val rawTime = prefs.getString("time_${slot.key}", "--:--") ?: "--:--"
            val displayTime = if (size == WidgetSize.COMPACT) {
                rawTime.replace(" AM", "").replace(" PM", "")
            } else {
                rawTime
            }

            val labelText = when {
                size == WidgetSize.LARGE && isCurrent -> "${slot.largeLabel}  •  SEMASA"
                size == WidgetSize.LARGE -> slot.largeLabel
                else -> slot.displayName
            }

            views.setInt(
                slot.containerId,
                "setBackgroundResource",
                if (isCurrent) R.drawable.widget_tile_active else R.drawable.widget_tile_normal,
            )
            views.setTextViewText(slot.labelId, labelText)
            views.setTextViewText(slot.timeId, displayTime)
            views.setTextColor(slot.labelId, if (isCurrent) activeSub else normalSecondary)
            views.setTextColor(slot.timeId, if (isCurrent) activeText else normalPrimary)
        }

        // Ketik widget untuk terus membuka NoorSolat
        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            context,
            size.ordinal + 200,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

        return views
    }

    /**
     * Mengira waktu solat semasa berdasarkan timestamp rasmi JAKIM (epoch ms).
     * Merangkumi kesemua 8 waktu termasuk Imsak dan Dhuha.
     */
    private fun resolveCurrentPrayerKey(
        prefs: android.content.SharedPreferences,
        nowMs: Long,
    ): String {
        val imsak = prefs.getLong("ms_imsak", 0L)
        val fajr = prefs.getLong("ms_fajr", 0L)
        val syuruk = prefs.getLong("ms_syuruk", 0L)
        val dhuha = prefs.getLong("ms_dhuha", 0L)
        val dhuhr = prefs.getLong("ms_dhuhr", 0L)
        val asr = prefs.getLong("ms_asr", 0L)
        val maghrib = prefs.getLong("ms_maghrib", 0L)
        val isha = prefs.getLong("ms_isha", 0L)

        if (imsak == 0L || isha == 0L) {
            return prefs.getString("current_key", "dhuhr") ?: "dhuhr"
        }

        return when {
            nowMs < imsak -> "isha"
            nowMs < fajr -> "imsak"
            nowMs < syuruk -> "fajr"
            nowMs < dhuha -> "syuruk"
            nowMs < dhuhr -> "dhuha"
            nowMs < asr -> "dhuhr"
            nowMs < maghrib -> "asr"
            nowMs < isha -> "maghrib"
            else -> "isha"
        }
    }

    private fun resolveNextPrayerSummary(
        prefs: android.content.SharedPreferences,
        nowMs: Long,
    ): String {
        for (slot in allSlots) {
            val ms = prefs.getLong("ms_${slot.key}", 0L)
            if (ms > nowMs) {
                val formatted = prefs.getString("time_${slot.key}", "--:--") ?: "--:--"
                return "Seterusnya: ${slot.displayName} • $formatted"
            }
        }
        val tomorrowImsak = prefs.getString("time_imsak", "--:--") ?: "--:--"
        return "Seterusnya: Imsak Esok • $tomorrowImsak"
    }

    /**
     * Menjadualkan kemas kini automatik widget tepat pada waktu solat seterusnya
     * supaya sorotan waktu semasa bergerak secara masa nyata.
     */
    private fun scheduleNextTransitionAlarm(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val nowMs = System.currentTimeMillis()

        var nextTriggerMs: Long? = null
        for (slot in allSlots) {
            val ms = prefs.getLong("ms_${slot.key}", 0L)
            if (ms > nowMs + 1000L) {
                nextTriggerMs = ms + 1500L // 1.5s selepas masuk waktu
                break
            }
        }
        val triggerAt = nextTriggerMs ?: (nowMs + 30 * 60 * 1000L)

        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val intent = Intent(context, NoorSolatCompactWidgetProvider::class.java).apply {
            action = ACTION_REFRESH_WIDGETS
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            7701,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !alarmManager.canScheduleExactAlarms()) {
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC, triggerAt, pendingIntent)
            } else {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC, triggerAt, pendingIntent)
            }
        } catch (_: SecurityException) {
            alarmManager.set(AlarmManager.RTC, triggerAt, pendingIntent)
        }
    }
}

enum class WidgetSize {
    COMPACT,
    MEDIUM,
    LARGE,
}
