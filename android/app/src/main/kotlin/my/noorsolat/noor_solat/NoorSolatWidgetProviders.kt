package my.noorsolat.noor_solat

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent

/**
 * Widget Saiz Kompak (4x2) — Memaparkan kesemua 8 waktu JAKIM termasuk Imsak & Dhuha
 * dengan sorotan waktu semasa & warna automatik Material You.
 */
class NoorSolatCompactWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            NoorSolatWidgetRenderer.updateSingleWidget(
                context,
                appWidgetManager,
                id,
                WidgetSize.COMPACT,
            )
        }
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
 * Widget Saiz Sederhana (4x3) — Grid 2x4 kesemua 8 waktu JAKIM (Imsak, Subuh, Syuruk,
 * Dhuha, Zohor, Asar, Maghrib, Isyak) dengan sorotan waktu semasa & waktu seterusnya.
 */
class NoorSolatMediumWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            NoorSolatWidgetRenderer.updateSingleWidget(
                context,
                appWidgetManager,
                id,
                WidgetSize.MEDIUM,
            )
        }
    }
}

/**
 * Widget Saiz Penuh + Puasa (4x4) — Jalur waktu berpuasa (Imsak, Subuh, Berbuka)
 * serta senarai penuh 8 waktu JAKIM dengan sorotan waktu semasa.
 */
class NoorSolatLargeWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            NoorSolatWidgetRenderer.updateSingleWidget(
                context,
                appWidgetManager,
                id,
                WidgetSize.LARGE,
            )
        }
    }
}
