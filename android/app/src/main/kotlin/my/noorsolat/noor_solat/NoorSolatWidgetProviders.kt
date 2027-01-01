package my.noorsolat.noor_solat

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.os.Bundle

/**
 * 1. Widget 4x1 Mini Pill (Kapsul Ultra-Padat) — Lengkungan 5 waktu fardhu, teks Imsak/Syuruk/Dhuha & tab Kiblat.
 */
class NoorSolatStripWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            val opts = appWidgetManager.getAppWidgetOptions(id)
            NoorSolatWidgetRenderer.updateSingleWidget(context, appWidgetManager, id, WidgetSize.MINI_PILL, opts)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        NoorSolatWidgetRenderer.updateSingleWidget(context, appWidgetManager, appWidgetId, WidgetSize.MINI_PILL, newOptions)
    }
}

/**
 * 2. Widget 2x2 Small (Segi Empat Padat) — Lengkungan 5 waktu fardhu, teks Imsak/Syuruk/Dhuha & kaki lengkap.
 */
class NoorSolatMiniWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            val opts = appWidgetManager.getAppWidgetOptions(id)
            NoorSolatWidgetRenderer.updateSingleWidget(context, appWidgetManager, id, WidgetSize.SMALL_2X2, opts)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        NoorSolatWidgetRenderer.updateSingleWidget(context, appWidgetManager, appWidgetId, WidgetSize.SMALL_2X2, newOptions)
    }
}

/**
 * 3. Widget 4x2 Medium (Paparan Lebar Utama) — Lengkungan 5 waktu fardhu lapang, pil Imsak/Syuruk/Dhuha & footer 3-bahagian.
 * Turut mengurus siaran kemas kini masa nyata untuk kesemua widget MySolat.
 */
class NoorSolatCompactWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            val opts = appWidgetManager.getAppWidgetOptions(id)
            NoorSolatWidgetRenderer.updateSingleWidget(context, appWidgetManager, id, WidgetSize.MEDIUM_4X2, opts)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        NoorSolatWidgetRenderer.updateSingleWidget(context, appWidgetManager, appWidgetId, WidgetSize.MEDIUM_4X2, newOptions)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val action = intent.action
        if (action == NoorSolatWidgetRenderer.ACTION_REFRESH_WIDGETS ||
            action == Intent.ACTION_TIME_CHANGED ||
            action == Intent.ACTION_TIMEZONE_CHANGED ||
            action == Intent.ACTION_DATE_CHANGED ||
            action == Intent.ACTION_BOOT_COMPLETED
        ) {
            NoorSolatWidgetRenderer.updateAllWidgets(context)
        }
    }
}

/**
 * 4. Widget 4x4 Large (Papan Pemuka Penuh) — Lengkungan 5 waktu fardhu, bar Imsak/Syuruk/Dhuha & grid 2x2 kad kaca.
 */
class NoorSolatLargeWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            val opts = appWidgetManager.getAppWidgetOptions(id)
            NoorSolatWidgetRenderer.updateSingleWidget(context, appWidgetManager, id, WidgetSize.LARGE_4X4, opts)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        NoorSolatWidgetRenderer.updateSingleWidget(context, appWidgetManager, appWidgetId, WidgetSize.LARGE_4X4, newOptions)
    }
}
