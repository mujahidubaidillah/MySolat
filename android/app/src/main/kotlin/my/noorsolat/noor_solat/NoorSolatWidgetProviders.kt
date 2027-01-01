package my.noorsolat.noor_solat

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.os.Bundle

/**
 * Widget Saiz Bar Nipis (4x1) — Kapsul langsing dengan garis masa 8 waktu & sorotan semasa.
 */
class NoorSolatStripWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            val opts = appWidgetManager.getAppWidgetOptions(id)
            NoorSolatWidgetRenderer.updateSingleWidget(context, appWidgetManager, id, WidgetSize.STRIP, opts)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        NoorSolatWidgetRenderer.updateSingleWidget(context, appWidgetManager, appWidgetId, WidgetSize.STRIP, newOptions)
    }
}

/**
 * Widget Saiz Mini (2x2) — Lengkungan langit waktu solat + sorotan semasa + Imsak, Dhuha & Kiblat.
 */
class NoorSolatMiniWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            val opts = appWidgetManager.getAppWidgetOptions(id)
            NoorSolatWidgetRenderer.updateSingleWidget(context, appWidgetManager, id, WidgetSize.MINI, opts)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        NoorSolatWidgetRenderer.updateSingleWidget(context, appWidgetManager, appWidgetId, WidgetSize.MINI, newOptions)
    }
}

/**
 * Widget Saiz Kompak (4x2) — Lengkungan langit kesemua 8 waktu JAKIM termasuk Imsak & Dhuha.
 */
class NoorSolatCompactWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            val opts = appWidgetManager.getAppWidgetOptions(id)
            NoorSolatWidgetRenderer.updateSingleWidget(context, appWidgetManager, id, WidgetSize.COMPACT, opts)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        NoorSolatWidgetRenderer.updateSingleWidget(context, appWidgetManager, appWidgetId, WidgetSize.COMPACT, newOptions)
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
 * Widget Saiz Sederhana (4x3) — Lengkungan 8 waktu JAKIM + jalur waktu berpuasa (Imsak & Berbuka).
 */
class NoorSolatMediumWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            val opts = appWidgetManager.getAppWidgetOptions(id)
            NoorSolatWidgetRenderer.updateSingleWidget(context, appWidgetManager, id, WidgetSize.MEDIUM, opts)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        NoorSolatWidgetRenderer.updateSingleWidget(context, appWidgetManager, appWidgetId, WidgetSize.MEDIUM, newOptions)
    }
}

/**
 * Widget Saiz Penuh + Puasa (4x4) — Lengkungan 8 waktu, jalur puasa & kad maklumat lengkap.
 */
class NoorSolatLargeWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            val opts = appWidgetManager.getAppWidgetOptions(id)
            NoorSolatWidgetRenderer.updateSingleWidget(context, appWidgetManager, id, WidgetSize.LARGE, opts)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        NoorSolatWidgetRenderer.updateSingleWidget(context, appWidgetManager, appWidgetId, WidgetSize.LARGE, newOptions)
    }
}
