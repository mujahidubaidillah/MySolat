package my.noorsolat.noor_solat

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Build
import android.os.Bundle
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * 4 Saiz Widget Skrin Utama MySolat yang sepadan dengan rekaan rujukan:
 * - MINI_PILL (4x1): Kapsul ultra-padat dengan 5 waktu pada lengkungan & teks Imsak/Syuruk/Dhuha.
 * - SMALL_2X2 (2x2): Segi empat padat dengan lengkungan 5 waktu, teks Imsak/Syuruk/Dhuha & kaki lengkap.
 * - MEDIUM_4X2 (4x2): Paparan lebar utama dengan lengkungan 5 waktu, pil Imsak/Syuruk/Dhuha & footer 3-bahagian.
 * - LARGE_4X4 (4x4): Papan pemuka penuh dengan lengkungan 5 waktu, bar Imsak/Syuruk/Dhuha & grid 2x2 kad kaca.
 */
enum class WidgetSize {
    MINI_PILL,   // 4x1 Mini Pill
    SMALL_2X2,   // 2x2 Small
    MEDIUM_4X2,  // 4x2 Medium (Primary Widescreen)
    LARGE_4X4,   // 4x4 Large (Full Dashboard)
}

enum class WidgetThemeMode(val key: String) {
    AUTO("auto"),           // Ikut sistem Gelap/Cerah (Dark/Light Frosted Glass)
    DARK("dark"),           // Dark Frosted Glass (Lalai)
    LIGHT("light"),         // Light Frosted Glass
    INVISIBLE("invisible"), // Ultra-Transparent Glass (35%-45% scrim + shadow)
    AMOLED("amoled");       // AMOLED True Black (#000000)

    companion object {
        fun fromKey(raw: String?): WidgetThemeMode {
            return entries.firstOrNull { it.key == raw } ?: DARK
        }
    }
}

/**
 * Enjin lukisan Canvas beresolusi tinggi (HD) untuk kesemua 4 saiz Widget Skrin Utama MySolat.
 *
 * Peraturan reka bentuk ketat:
 * 1. Hanya 5 waktu fardhu (SUBUH, ZOHOR, ASAR, MAGHRIB, ISYAK) pada lengkungan orbit.
 * 2. Imsak, Syuruk & Dhuha dipaparkan sebagai teks sebaris sahaja tanpa ikon bulan.
 * 3. Jarak (padding) ketat di sekeliling sasaran reticle bercahaya supaya teks tidak bertindih.
 * 4. Gaya kaca beku lutsinar (frosted glassmorphism) dengan bingkai gradien sian-emas & corak
 *    geometri Islamik halus (5%-8% kelegapan) di penjuru.
 */
object NoorSolatWidgetRenderer {
    const val PREFS_NAME = "noor_solat_widget_prefs"
    const val ACTION_REFRESH_WIDGETS = "my.noorsolat.noor_solat.ACTION_REFRESH_WIDGETS"

    private enum class MoonPhaseStyle {
        COOL_LEFT,        // Subuh: sabit sejuk biru-perak di kiri
        WARM_BOTTOM_LEFT, // Zohor: sabit hangat krim-emas kiri-bawah
        WARM_CENTER,      // Asar: sabit hangat emas di tengah-bawah
        WARM_BOTTOM_RIGHT,// Maghrib: sabit hangat emas kanan-bawah
        COOL_RIGHT,       // Isyak: sabit sejuk perak-biru di kanan
    }

    private data class PrayerNode(
        val key: String,
        val upperLabel: String,
        val titleLabel: String,
        val moonStyle: MoonPhaseStyle,
    )

    // TEGAS: Hanya 5 waktu solat fardhu sahaja pada lengkungan orbit.
    private val fivePrayers = listOf(
        PrayerNode("fajr", "SUBUH", "Subuh", MoonPhaseStyle.COOL_LEFT),
        PrayerNode("dhuhr", "ZOHOR", "Zohor", MoonPhaseStyle.WARM_BOTTOM_LEFT),
        PrayerNode("asr", "ASAR", "Asar", MoonPhaseStyle.WARM_CENTER),
        PrayerNode("maghrib", "MAGHRIB", "Maghrib", MoonPhaseStyle.WARM_BOTTOM_RIGHT),
        PrayerNode("isha", "ISYAK", "Isyak", MoonPhaseStyle.COOL_RIGHT),
    )

    private data class GlassPalette(
        val bgTop: Int,
        val bgBottom: Int,
        val outerRimColor: Int,
        val topSheenAlpha: Int,
        val subCardFill: Int,
        val subCardStroke: Int,
        val pillFill: Int,
        val dividerColor: Int,
        val textPrimary: Int,
        val textSecondary: Int,
        val subtitleTint: Int,
        val accentLeft: Int,   // Sian (#67E8F9)
        val accentRight: Int,  // Emas (#FCD34D)
        val watermarkLeft: Int,
        val watermarkRight: Int,
        val isLightMode: Boolean,
        val needsTextShadow: Boolean,
    )

    private data class WidgetData(
        val zoneCode: String,
        val zoneLocation: String,
        val zoneLabel: String,
        val hijriDate: String,
        val dateMalayShort: String,
        val qiblaLabel: String,
        val imsakTime: String,
        val syurukTime: String,
        val dhuhaTime: String,
        val prayerTimes12h: List<String>,
        val prayerEpochMs: List<Long>,
        val tomorrowFajrMs: Long,
        val nowTime12h: String,
        val nextIndex: Int,
        val currentIndex: Int,
        val countdownLabel: String,
        val mode: WidgetThemeMode,
        val colorPreset: String,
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

    fun setWidgetStyle(context: Context, modeKey: String, colorKey: String) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putString("widget_theme_mode", modeKey)
            .putString("widget_color_preset", colorKey)
            .apply()
        updateAllWidgets(context)
    }

    fun updateAllWidgets(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val providers = listOf(
            NoorSolatStripWidgetProvider::class.java to WidgetSize.MINI_PILL,
            NoorSolatMiniWidgetProvider::class.java to WidgetSize.SMALL_2X2,
            NoorSolatCompactWidgetProvider::class.java to WidgetSize.MEDIUM_4X2,
            NoorSolatLargeWidgetProvider::class.java to WidgetSize.LARGE_4X4,
        )

        var hasAnyWidget = false
        for ((providerClass, size) in providers) {
            val component = ComponentName(context, providerClass)
            val ids = manager.getAppWidgetIds(component)
            if (ids.isNotEmpty()) {
                hasAnyWidget = true
                for (id in ids) {
                    val options = manager.getAppWidgetOptions(id)
                    updateSingleWidget(context, manager, id, size, options)
                }
            }
        }

        if (hasAnyWidget) {
            scheduleWidgetRefreshAlarms(context)
        }
    }

    fun updateSingleWidget(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        size: WidgetSize,
        options: Bundle? = null,
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_mysolat_canvas)
        val bitmap = renderWidgetBitmap(context, size, options)
        views.setImageViewBitmap(R.id.widget_canvas, bitmap)

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            context,
            size.ordinal + 410,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

        manager.updateAppWidget(appWidgetId, views)
        scheduleWidgetRefreshAlarms(context)
    }

    private fun readWidgetData(context: Context): WidgetData {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val nowMs = System.currentTimeMillis()

        val zoneLabel = prefs.getString("zone_label", "SGR01 • Cheras, Selangor")
            ?: "SGR01 • Cheras, Selangor"
        val storedCode = prefs.getString("zone_code", null)?.takeIf { it.isNotBlank() }
        val storedLoc = prefs.getString("zone_location", null)?.takeIf { it.isNotBlank() }
        val parts = zoneLabel.split("•").map { it.trim() }
        val zoneCode = storedCode ?: parts.firstOrNull().orEmpty().ifBlank { "WLY01" }
        val zoneLocation = storedLoc ?: if (parts.size > 1) parts.drop(1).joinToString(" • ") else "Kuala Lumpur"

        val rawHijri = prefs.getString("hijri_date", null)
            ?: prefs.getString("hijri_label", "22 Rejab 1448H")
            ?: "22 Rejab 1448H"
        val hijriDate = rawHijri.replace("• JAKIM", "").replace("JAKIM", "").trim().ifBlank { "22 Rejab 1448H" }

        val dateMalayShort = prefs.getString("date_malay_short", null)?.takeIf { it.isNotBlank() }
            ?: formatCurrentMalayShortDate(nowMs)

        val qiblaLabel = prefs.getString("qibla_label", "293° BL") ?: "293° BL"
        val imsakTime = prefs.getString("time_imsak", "5:56 AM") ?: "5:56 AM"
        val syurukTime = prefs.getString("time_syuruk", "7:18 AM") ?: "7:18 AM"
        val dhuhaTime = prefs.getString("time_dhuha", "7:43 AM") ?: "7:43 AM"

        val defaults = listOf("6:06 AM", "1:20 PM", "4:42 PM", "7:16 PM", "8:31 PM")
        val prayerTimes = fivePrayers.mapIndexed { idx, node ->
            prefs.getString("time_${node.key}", defaults[idx]) ?: defaults[idx]
        }
        val prayerMs = fivePrayers.map { node ->
            prefs.getLong("ms_${node.key}", 0L)
        }
        val tomorrowFajrMs = prefs.getLong("ms_fajr_tomorrow", 0L).let {
            if (it > 0L) it else if (prayerMs[0] > 0L) prayerMs[0] + 86_400_000L else 0L
        }

        // Tentukan solat seterusnya daripada 5 waktu fardhu
        var nextIdx = -1
        var targetMs = 0L
        for (i in fivePrayers.indices) {
            if (prayerMs[i] > nowMs) {
                nextIdx = i
                targetMs = prayerMs[i]
                break
            }
        }
        if (nextIdx == -1) {
            // Jika sudah melepasi Isyak atau tiada timestamp sah, sasarkan Subuh (esok)
            nextIdx = 0
            targetMs = if (tomorrowFajrMs > nowMs) tomorrowFajrMs else 0L
        }

        // Waktu solat semasa = waktu fardhu terakhir yang sudah masuk (selepas Isyak / sebelum Subuh => Isyak)
        var currentIdx = 4
        for (i in fivePrayers.indices.reversed()) {
            if (prayerMs[i] in 1..nowMs) { currentIdx = i; break }
        }

        val countdownLabel = if (targetMs > nowMs) {
            formatCountdownPill(targetMs - nowMs)
        } else {
            "(Waktu JAKIM)"
        }

        val mode = WidgetThemeMode.fromKey(prefs.getString("widget_theme_mode", "dark"))
        val colorPreset = prefs.getString("widget_color_preset", "cyan_gold") ?: "cyan_gold"

        return WidgetData(
            zoneCode = zoneCode,
            zoneLocation = zoneLocation,
            zoneLabel = zoneLabel,
            hijriDate = hijriDate,
            dateMalayShort = dateMalayShort,
            qiblaLabel = qiblaLabel,
            imsakTime = imsakTime,
            syurukTime = syurukTime,
            dhuhaTime = dhuhaTime,
            prayerTimes12h = prayerTimes,
            prayerEpochMs = prayerMs,
            tomorrowFajrMs = tomorrowFajrMs,
            nowTime12h = formatMalaysiaClock12h(nowMs),
            nextIndex = nextIdx,
            currentIndex = currentIdx,
            countdownLabel = countdownLabel,
            mode = mode,
            colorPreset = colorPreset,
        )
    }

    private fun resolvePalette(
        context: Context,
        mode: WidgetThemeMode,
        colorPreset: String,
    ): GlassPalette {
        val isSystemNight = (context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
            Configuration.UI_MODE_NIGHT_YES

        val effectiveMode = if (mode == WidgetThemeMode.AUTO) {
            if (isSystemNight) WidgetThemeMode.DARK else WidgetThemeMode.LIGHT
        } else {
            mode
        }

        val base = when (effectiveMode) {
            WidgetThemeMode.DARK -> GlassPalette(
                bgTop = Color.argb(214, 15, 25, 42),        // Deep navy-slate ~84% translucent glass
                bgBottom = Color.argb(204, 8, 14, 26),      // Midnight slate ~80%
                outerRimColor = Color.argb(220, 12, 20, 34),
                topSheenAlpha = 26,
                subCardFill = Color.argb(92, 30, 44, 66),
                subCardStroke = Color.argb(72, 148, 180, 210),
                pillFill = Color.argb(115, 19, 32, 50),
                dividerColor = Color.argb(58, 148, 178, 208),
                textPrimary = Color.parseColor("#F8FAFC"),
                textSecondary = Color.parseColor("#9FB4C8"),
                subtitleTint = Color.parseColor("#7DD3FC"),
                accentLeft = Color.parseColor("#67E8F9"),
                accentRight = Color.parseColor("#FCD34D"),
                watermarkLeft = Color.argb(22, 103, 232, 249),
                watermarkRight = Color.argb(24, 252, 211, 77),
                isLightMode = false,
                needsTextShadow = false,
            )

            WidgetThemeMode.LIGHT -> GlassPalette(
                bgTop = Color.argb(212, 248, 250, 252),     // Frosted white-ice ~83%
                bgBottom = Color.argb(200, 232, 241, 249),  // Soft cool ice ~78%
                outerRimColor = Color.argb(215, 224, 236, 246),
                topSheenAlpha = 110,
                subCardFill = Color.argb(145, 255, 255, 255),
                subCardStroke = Color.argb(65, 15, 23, 42),
                pillFill = Color.argb(165, 255, 255, 255),
                dividerColor = Color.argb(46, 15, 23, 42),
                textPrimary = Color.parseColor("#0F172A"),
                textSecondary = Color.parseColor("#475569"),
                subtitleTint = Color.parseColor("#0369A1"),
                accentLeft = Color.parseColor("#0891B2"),
                accentRight = Color.parseColor("#D97706"),
                watermarkLeft = Color.argb(18, 8, 145, 178),
                watermarkRight = Color.argb(20, 217, 119, 6),
                isLightMode = true,
                needsTextShadow = false,
            )

            WidgetThemeMode.INVISIBLE -> GlassPalette(
                bgTop = Color.argb(102, 11, 20, 36),        // Ultra-transparent ~40% dark-frosted scrim
                bgBottom = Color.argb(92, 8, 15, 28),       // ~36% translucent glass
                outerRimColor = Color.argb(85, 10, 18, 30),
                topSheenAlpha = 28,
                subCardFill = Color.argb(72, 12, 22, 38),
                subCardStroke = Color.argb(110, 210, 232, 248),
                pillFill = Color.argb(88, 10, 20, 36),
                dividerColor = Color.argb(88, 220, 238, 252),
                textPrimary = Color.parseColor("#FFFFFF"),
                textSecondary = Color.parseColor("#E2EEF8"),
                subtitleTint = Color.parseColor("#A5F3FC"),
                accentLeft = Color.parseColor("#67E8F9"),
                accentRight = Color.parseColor("#FDE047"),
                watermarkLeft = Color.argb(18, 255, 255, 255),
                watermarkRight = Color.argb(18, 253, 224, 71),
                isLightMode = false,
                needsTextShadow = true,
            )

            WidgetThemeMode.AMOLED -> GlassPalette(
                bgTop = Color.argb(242, 0, 0, 0),           // True AMOLED black 95%
                bgBottom = Color.argb(252, 0, 0, 0),        // 99% pure #000000
                outerRimColor = Color.argb(255, 0, 0, 0),
                topSheenAlpha = 14,
                subCardFill = Color.argb(220, 10, 14, 20),
                subCardStroke = Color.argb(76, 103, 232, 249),
                pillFill = Color.argb(235, 12, 18, 26),
                dividerColor = Color.argb(66, 103, 232, 249),
                textPrimary = Color.parseColor("#FFFFFF"),
                textSecondary = Color.parseColor("#9DB0C2"),
                subtitleTint = Color.parseColor("#67E8F9"),
                accentLeft = Color.parseColor("#67E8F9"),
                accentRight = Color.parseColor("#FCD34D"),
                watermarkLeft = Color.argb(20, 103, 232, 249),
                watermarkRight = Color.argb(22, 252, 211, 77),
                isLightMode = false,
                needsTextShadow = false,
            )

            WidgetThemeMode.AUTO -> throw IllegalStateException("AUTO already resolved")
        }

        return applyAccentPreset(base, colorPreset)
    }

    private fun applyAccentPreset(base: GlassPalette, presetKey: String): GlassPalette {
        if (presetKey == "auto" || presetKey == "cyan_gold") return base
        val light = base.isLightMode
        val (left, right) = when (presetKey) {
            "emerald" -> if (light) Color.parseColor("#059669") to Color.parseColor("#D97706")
            else Color.parseColor("#34D399") to Color.parseColor("#FCD34D")
            "royal_gold" -> if (light) Color.parseColor("#B45309") to Color.parseColor("#D97706")
            else Color.parseColor("#FDE047") to Color.parseColor("#F59E0B")
            "ocean_blue" -> if (light) Color.parseColor("#0284C7") to Color.parseColor("#2563EB")
            else Color.parseColor("#38BDF8") to Color.parseColor("#93C5FD")
            "madinah_teal" -> if (light) Color.parseColor("#0D9488") to Color.parseColor("#0891B2")
            else Color.parseColor("#2DD4BF") to Color.parseColor("#99F6E4")
            "plum_rose" -> if (light) Color.parseColor("#9333EA") to Color.parseColor("#DB2777")
            else Color.parseColor("#C084FC") to Color.parseColor("#F472B6")
            "terracotta" -> if (light) Color.parseColor("#EA580C") to Color.parseColor("#CA8A04")
            else Color.parseColor("#FB923C") to Color.parseColor("#FCD34D")
            else -> return base
        }
        return base.copy(
            accentLeft = left,
            accentRight = right,
            subtitleTint = left,
            watermarkLeft = Color.argb(if (light) 18 else 22, Color.red(left), Color.green(left), Color.blue(left)),
            watermarkRight = Color.argb(if (light) 20 else 24, Color.red(right), Color.green(right), Color.blue(right)),
        )
    }

    private fun renderWidgetBitmap(
        context: Context,
        size: WidgetSize,
        options: Bundle?,
    ): Bitmap {
        val dm = context.resources.displayMetrics
        val isLandscape = context.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE

        val (defaultWdp, defaultHdp) = when (size) {
            WidgetSize.MINI_PILL -> 360 to 88
            WidgetSize.SMALL_2X2 -> 220 to 220
            WidgetSize.MEDIUM_4X2 -> 356 to 188
            WidgetSize.LARGE_4X4 -> 356 to 356
        }

        val optW = options?.getInt(
            if (isLandscape) AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH else AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH,
            0,
        ) ?: 0
        val optH = options?.getInt(
            if (isLandscape) AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT,
            0,
        ) ?: 0

        val wDp = if (optW in 110..800) optW else defaultWdp
        val hDp = if (optH in 56..800) optH else defaultHdp

        // Skala DPI tinggi yang tajam tetapi selamat daripada had transaksi Binder RemoteViews
        val targetScale = dm.density.coerceIn(2.0f, 2.75f)
        val rawW = (wDp * targetScale).roundToInt().coerceAtLeast(360)
        val rawH = (hDp * targetScale).roundToInt().coerceAtLeast(160)
        val maxEdge = max(rawW, rawH)
        val clampFactor = if (maxEdge > 1080) 1080f / maxEdge.toFloat() else 1f
        val bmpW = (rawW * clampFactor).roundToInt().coerceAtLeast(320)
        val bmpH = (rawH * clampFactor).roundToInt().coerceAtLeast(150)

        // Faktor ketumpatan berkesan untuk ukiran DP sebenar dalam ruang lukisan bitmap
        val dp = bmpW.toFloat() / wDp.toFloat()

        val bitmap = Bitmap.createBitmap(bmpW, bmpH, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val data = readWidgetData(context)
        val palette = resolvePalette(context, data.mode, data.colorPreset)

        when (size) {
            WidgetSize.MINI_PILL -> drawMiniPill4x1(canvas, bmpW.toFloat(), bmpH.toFloat(), dp, data, palette)
            WidgetSize.SMALL_2X2 -> drawSmall2x2(canvas, bmpW.toFloat(), bmpH.toFloat(), dp, data, palette)
            WidgetSize.MEDIUM_4X2 -> drawMedium4x2(canvas, bmpW.toFloat(), bmpH.toFloat(), dp, data, palette)
            WidgetSize.LARGE_4X4 -> drawLarge4x4(canvas, bmpW.toFloat(), bmpH.toFloat(), dp, data, palette)
        }

        return bitmap
    }

    // =========================================================================
    // 1. 4x1 MINI PILL (Ultra-Compact Capsule — Rujukan Imej 2)
    // =========================================================================
    private fun drawMiniPill4x1(
        canvas: Canvas,
        w: Float,
        h: Float,
        dp: Float,
        data: WidgetData,
        palette: GlassPalette,
    ) {
        val outerR = h * 0.5f
        val inset = min(3.4f * dp, h * 0.055f)
        drawGlassContainer(
            canvas = canvas,
            w = w,
            h = h,
            dp = dp,
            outerRadius = outerR,
            innerInset = inset,
            palette = palette,
            watermarkScale = 0.72f,
        )

        val padX = h * 0.24f

        // --- KIRI: Lencana Bulan Sabit + WAKTU SOLAT + Zon • Hijrah ---
        val iconRadius = (h * 0.19f).coerceIn(9f * dp, 16f * dp)
        val iconCx = padX + iconRadius + 2f * dp
        val iconCy = h * 0.49f

        // Bulatan kaca lembut di sekeliling ikon bulan
        val badgePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = palette.subCardFill
            style = Paint.Style.FILL
        }
        canvas.drawCircle(iconCx, iconCy, iconRadius * 1.18f, badgePaint)
        val badgeRing = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 0.9f * dp
            shader = LinearGradient(
                iconCx - iconRadius,
                iconCy,
                iconCx + iconRadius,
                iconCy,
                palette.accentLeft,
                palette.accentRight,
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawCircle(iconCx, iconCy, iconRadius * 1.18f, badgeRing)
        drawCrescentStarEmblem(canvas, iconCx, iconCy, iconRadius * 0.74f, palette)

        val leftTextX = iconCx + iconRadius * 1.48f
        val leftMaxW = w * 0.295f - leftTextX

        val titlePaint = makeTextPaint(
            sizePx = (h * 0.165f).coerceIn(9.5f * dp, 14f * dp),
            color = palette.textPrimary,
            bold = true,
            palette = palette,
        )
        fitTextSize(titlePaint, "WAKTU SOLAT", leftMaxW, 8.2f * dp)
        canvas.drawText("WAKTU SOLAT", leftTextX, h * 0.46f, titlePaint)

        val subText = "${data.zoneCode} • ${data.hijriDate}"
        val subPaint = makeTextPaint(
            sizePx = (h * 0.105f).coerceIn(6.8f * dp, 9.2f * dp),
            color = palette.subtitleTint,
            bold = false,
            palette = palette,
        )
        fitTextSize(subPaint, subText, leftMaxW, 6.2f * dp)
        canvas.drawText(ellipsize(subText, subPaint, leftMaxW), leftTextX, h * 0.61f, subPaint)

        // --- TENGAH: Lengkungan 5 Waktu Solat Padat (Subuh → Isyak) ---
        val arcLeft = w * 0.315f
        val arcRight = w * 0.665f
        drawFivePrayerOrbitalArc(
            canvas = canvas,
            leftX = arcLeft,
            rightX = arcRight,
            topBoundY = h * 0.085f,
            bottomBoundY = h * 0.855f,
            arcLiftRatio = 0.30f,
            orbRadius = (h * 0.068f).coerceIn(4.4f * dp, 6.8f * dp),
            dp = dp,
            data = data,
            palette = palette,
            compactTimes = true,
            titleCaseNonActive = true,
            isUltraCompact = true,
        )

        // --- KANAN: Pil Seterusnya + Pil Countdown + Teks Imsak/Syuruk/Dhuha ---
        val rightEdge = w - padX * 0.88f
        val rightZoneMaxW = (w * 0.30f).coerceAtLeast(86f * dp)

        val nextNode = fivePrayers[data.nextIndex]
        val nextTime = data.prayerTimes12h[data.nextIndex]
        val pillH = (h * 0.255f).coerceIn(14f * dp, 23f * dp)
        val pillTop = h * 0.155f
        drawNextPrayerPill(
            canvas = canvas,
            rightX = rightEdge,
            topY = pillTop,
            height = pillH,
            maxWidth = rightZoneMaxW,
            prefix = "Seterusnya: ",
            prayerAndTime = "${nextNode.upperLabel} • $nextTime",
            dp = dp,
            palette = palette,
        )

        // Pil countdown kecil di bawah pil Seterusnya
        val cdH = (h * 0.185f).coerceIn(10.5f * dp, 16.5f * dp)
        val cdTop = pillTop + pillH + 3.2f * dp
        drawCountdownPill(
            canvas = canvas,
            rightX = rightEdge,
            topY = cdTop,
            height = cdH,
            text = data.countdownLabel,
            dp = dp,
            palette = palette,
        )

        // Baris teks ringkas Imsak • Syuruk • Dhuha (TEKS SAHAJA, tiada ikon bulan)
        val suppY = h * 0.80f
        drawSupplementaryTimesLine(
            canvas = canvas,
            centerX = rightEdge - rightZoneMaxW * 0.50f,
            baselineY = suppY,
            maxWidth = rightZoneMaxW * 1.06f,
            imsak = stripAmPm(data.imsakTime),
            syuruk = stripAmPm(data.syurukTime),
            dhuha = stripAmPm(data.dhuhaTime),
            preferredSize = (h * 0.095f).coerceIn(6.2f * dp, 8.2f * dp),
            dp = dp,
            palette = palette,
            alignRightAt = rightEdge,
        )

        // --- TAB MIKRO BAWAH-TENGAH: Kiblat • Waktu Semasa ---
        val tabH = (h * 0.185f).coerceIn(11f * dp, 17f * dp)
        val tabBottom = h - inset - 0.6f * dp
        val tabTop = tabBottom - tabH
        val tabW = (w * 0.28f).coerceIn(102f * dp, 154f * dp)
        val tabLeft = (w - tabW) * 0.5f
        val tabRight = tabLeft + tabW
        val tabPath = Path().apply {
            val r = tabH * 0.45f
            moveTo(tabLeft - 5f * dp, tabBottom)
            quadTo(tabLeft, tabBottom, tabLeft + 3f * dp, tabTop + r * 0.4f)
            quadTo(tabLeft + 5f * dp, tabTop, tabLeft + 10f * dp, tabTop)
            lineTo(tabRight - 10f * dp, tabTop)
            quadTo(tabRight - 5f * dp, tabTop, tabRight - 3f * dp, tabTop + r * 0.4f)
            quadTo(tabRight, tabBottom, tabRight + 5f * dp, tabBottom)
            close()
        }
        canvas.drawPath(
            tabPath,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.pillFill
                style = Paint.Style.FILL
            },
        )
        canvas.drawPath(
            tabPath,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.subCardStroke
                style = Paint.Style.STROKE
                strokeWidth = 0.85f * dp
            },
        )

        val microText = "Kiblat ${data.qiblaLabel} • Waktu Semasa: ${data.nowTime12h}"
        val microPaint = makeTextPaint(
            sizePx = (tabH * 0.52f).coerceIn(6.0f * dp, 8.0f * dp),
            color = palette.textSecondary,
            bold = false,
            palette = palette,
        )
        fitTextSize(microPaint, microText, tabW - 14f * dp, 5.4f * dp)
        val microY = tabTop + tabH * 0.67f
        drawStyledMicroTabText(
            canvas = canvas,
            centerX = w * 0.5f,
            baselineY = microY,
            qibla = data.qiblaLabel,
            nowTime = data.nowTime12h,
            textSize = microPaint.textSize,
            palette = palette,
        )
    }

    // =========================================================================
    // 2. 2x2 SMALL (Compact Square — Rujukan Imej 3)
    // =========================================================================
    private fun drawSmall2x2(
        canvas: Canvas,
        w: Float,
        h: Float,
        dp: Float,
        data: WidgetData,
        palette: GlassPalette,
    ) {
        val outerR = min(22f * dp, min(w, h) * 0.11f)
        val inset = 3.8f * dp
        drawGlassContainer(
            canvas = canvas,
            w = w,
            h = h,
            dp = dp,
            outerRadius = outerR,
            innerInset = inset,
            palette = palette,
            watermarkScale = 0.92f,
        )

        val padX = w * 0.068f

        // --- BARIS ATAS: Ikon + WAKTU SOLAT + Zon • Hijrah (Kiri) | Pil Solat + Countdown (Kanan) ---
        val iconR = (min(w, h) * 0.056f).coerceIn(8.5f * dp, 13f * dp)
        val iconCx = padX + iconR
        val iconCy = h * 0.145f
        drawCrescentStarEmblem(canvas, iconCx, iconCy, iconR, palette)

        val nextNode = fivePrayers[data.nextIndex]
        val nextTime = data.prayerTimes12h[data.nextIndex]

        val pillMaxW = w * 0.42f
        val pillH = (h * 0.095f).coerceIn(15.5f * dp, 22f * dp)
        val pillTop = h * 0.088f
        val pillRect = drawNextPrayerPill(
            canvas = canvas,
            rightX = w - padX,
            topY = pillTop,
            height = pillH,
            maxWidth = pillMaxW,
            prefix = "",
            prayerAndTime = "${nextNode.upperLabel} • $nextTime",
            dp = dp,
            palette = palette,
            highlightFirstPart = true,
        )

        val cdH = (h * 0.070f).coerceIn(11.5f * dp, 16f * dp)
        drawCountdownPill(
            canvas = canvas,
            rightX = w - padX,
            topY = pillRect.bottom + 3.5f * dp,
            height = cdH,
            text = data.countdownLabel,
            dp = dp,
            palette = palette,
        )

        val headerLeftX = iconCx + iconR + 6f * dp
        val headerMaxW = (pillRect.left - headerLeftX - 6f * dp).coerceAtLeast(50f * dp)
        val titlePaint = makeTextPaint(
            sizePx = (h * 0.064f).coerceIn(10.5f * dp, 15.5f * dp),
            color = palette.textPrimary,
            bold = true,
            palette = palette,
        )
        fitTextSize(titlePaint, "WAKTU SOLAT", headerMaxW, 8.8f * dp)
        canvas.drawText("WAKTU SOLAT", headerLeftX, h * 0.138f, titlePaint)

        val subLine = "${data.zoneCode} • ${data.hijriDate}"
        val subPaint = makeTextPaint(
            sizePx = (h * 0.040f).coerceIn(7.0f * dp, 10f * dp),
            color = palette.subtitleTint,
            bold = false,
            palette = palette,
        )
        fitTextSize(subPaint, subLine, headerMaxW + 14f * dp, 6.2f * dp)
        canvas.drawText(ellipsize(subLine, subPaint, headerMaxW + 14f * dp), headerLeftX, h * 0.195f, subPaint)

        // --- TENGAH: Lengkungan Orbit 5 Waktu (SUBUH → ISYAK) ---
        drawFivePrayerOrbitalArc(
            canvas = canvas,
            leftX = w * 0.125f,
            rightX = w * 0.875f,
            topBoundY = h * 0.275f,
            bottomBoundY = h * 0.695f,
            arcLiftRatio = 0.42f,
            orbRadius = (min(w, h) * 0.052f).coerceIn(7.5f * dp, 12.5f * dp),
            dp = dp,
            data = data,
            palette = palette,
            compactTimes = true,
            titleCaseNonActive = false,
        )

        // --- TENGAH BAWAH: Teks Tunggal Imsak • Syuruk • Dhuha (TEKS SAHAJA) ---
        drawSupplementaryTimesLine(
            canvas = canvas,
            centerX = w * 0.5f,
            baselineY = h * 0.768f,
            maxWidth = w - padX * 1.9f,
            imsak = stripAmPm(data.imsakTime),
            syuruk = stripAmPm(data.syurukTime),
            dhuha = stripAmPm(data.dhuhaTime),
            preferredSize = (h * 0.040f).coerceIn(7.2f * dp, 9.8f * dp),
            dp = dp,
            palette = palette,
        )

        // --- GARIS PEMISAH HALUS ---
        val divY = h * 0.812f
        canvas.drawLine(
            inset + 2f * dp,
            divY,
            w - inset - 2f * dp,
            divY,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.dividerColor
                strokeWidth = 0.85f * dp
            },
        )

        // --- KAKI BAWAH: Kiblat (Kiri) + Waktu Semasa (Kanan) + Tarikh Masihi • Hijrah (Tengah Bawah) ---
        val metaRowY = h * 0.876f
        val metaIconR = (h * 0.026f).coerceIn(4.5f * dp, 6.8f * dp)
        val metaSize = (h * 0.036f).coerceIn(6.6f * dp, 8.8f * dp)

        // Kiri: Kiblat
        val qIconCx = padX + metaIconR
        drawQiblaMiniIcon(canvas, qIconCx, metaRowY - metaSize * 0.34f, metaIconR, dp, palette)
        drawLabelValueInline(
            canvas = canvas,
            startX = qIconCx + metaIconR + 3.5f * dp,
            baselineY = metaRowY,
            label = "KIBLAT: ",
            value = data.qiblaLabel,
            textSize = metaSize,
            maxWidth = w * 0.44f,
            palette = palette,
        )

        // Kanan: Waktu Semasa
        val rightVal = data.nowTime12h
        val rightLbl = "Waktu Semasa: "
        val clockSize = fitCombinedTextSize(rightLbl, rightVal, metaSize, w * 0.43f - metaIconR * 2.5f, 5.8f * dp, palette)
        val combinedW = measureCombinedWidth(rightLbl, rightVal, clockSize)
        val rightStartX = (w - padX) - combinedW
        drawClockMiniIcon(canvas, rightStartX - metaIconR - 3.5f * dp, metaRowY - clockSize * 0.34f, metaIconR, dp, palette)
        drawLabelValueInline(
            canvas = canvas,
            startX = rightStartX,
            baselineY = metaRowY,
            label = rightLbl,
            value = rightVal,
            textSize = clockSize,
            maxWidth = w * 0.44f,
            palette = palette,
        )

        // Baris Paling Bawah: Tarikh Masihi • Tarikh Hijrah
        val dateFull = "${data.dateMalayShort} • ${data.hijriDate}"
        val datePaint = makeTextPaint(
            sizePx = (h * 0.034f).coerceIn(6.4f * dp, 8.4f * dp),
            color = palette.textSecondary,
            bold = false,
            palette = palette,
        )
        fitTextSize(datePaint, dateFull, w - padX * 2f, 5.8f * dp)
        datePaint.textAlign = Paint.Align.CENTER
        canvas.drawText(dateFull, w * 0.5f, h * 0.942f, datePaint)
    }

    // =========================================================================
    // 3. 4x2 MEDIUM (Standard Widescreen — Primary Layout, Rujukan Imej 1)
    // =========================================================================
    private fun drawMedium4x2(
        canvas: Canvas,
        w: Float,
        h: Float,
        dp: Float,
        data: WidgetData,
        palette: GlassPalette,
    ) {
        val outerR = min(22f * dp, h * 0.13f)
        val inset = 3.8f * dp
        drawGlassContainer(
            canvas = canvas,
            w = w,
            h = h,
            dp = dp,
            outerRadius = outerR,
            innerInset = inset,
            palette = palette,
            watermarkScale = 1.0f,
        )

        val padX = w * 0.048f

        // --- BARIS ATAS: Ikon + WAKTU SOLAT + Zon • Lokasi • Hijrah (Kiri) | SETERUSNYA + Countdown (Kanan) ---
        val iconR = (h * 0.095f).coerceIn(11f * dp, 18f * dp)
        val iconCx = padX + iconR
        val iconCy = h * 0.185f
        drawCrescentStarEmblem(canvas, iconCx, iconCy, iconR, palette)

        val nextNode = fivePrayers[data.nextIndex]
        val nextTime = data.prayerTimes12h[data.nextIndex]

        val pillMaxW = w * 0.44f
        val pillH = (h * 0.140f).coerceIn(19f * dp, 28f * dp)
        val pillTop = h * 0.098f
        val pillRect = drawNextPrayerPill(
            canvas = canvas,
            rightX = w - padX,
            topY = pillTop,
            height = pillH,
            maxWidth = pillMaxW,
            prefix = "SETERUSNYA: ",
            prayerAndTime = "${nextNode.upperLabel} • $nextTime",
            dp = dp,
            palette = palette,
        )

        val cdH = (h * 0.098f).coerceIn(13f * dp, 19.5f * dp)
        drawCountdownPill(
            canvas = canvas,
            rightX = w - padX,
            topY = pillRect.bottom + 4f * dp,
            height = cdH,
            text = data.countdownLabel,
            dp = dp,
            palette = palette,
        )

        val headerLeftX = iconCx + iconR + 8f * dp
        val headerMaxW = (pillRect.left - headerLeftX - 8f * dp).coerceAtLeast(80f * dp)
        val titlePaint = makeTextPaint(
            sizePx = (h * 0.098f).coerceIn(12.5f * dp, 19f * dp),
            color = palette.textPrimary,
            bold = true,
            palette = palette,
        )
        fitTextSize(titlePaint, "WAKTU SOLAT", headerMaxW, 10f * dp)
        canvas.drawText("WAKTU SOLAT", headerLeftX, h * 0.182f, titlePaint)

        val subText = "${data.zoneCode} • ${data.zoneLocation} • ${data.hijriDate}"
        val subPaint = makeTextPaint(
            sizePx = (h * 0.056f).coerceIn(7.8f * dp, 11.2f * dp),
            color = palette.subtitleTint,
            bold = false,
            palette = palette,
        )
        val subDisplay = if (subPaint.measureText(subText) <= headerMaxW + 18f * dp) {
            subText
        } else {
            val shortSub = "${data.zoneLocation} • ${data.hijriDate}"
            if (subPaint.measureText(shortSub) <= headerMaxW + 18f * dp) shortSub
            else ellipsize("${data.zoneCode} • ${data.hijriDate}", subPaint, headerMaxW + 18f * dp)
        }
        canvas.drawText(subDisplay, headerLeftX, h * 0.262f, subPaint)

        // --- TENGAH: Lengkungan Orbit 5 Waktu Lapang (SUBUH → ISYAK) ---
        drawFivePrayerOrbitalArc(
            canvas = canvas,
            leftX = w * 0.115f,
            rightX = w * 0.885f,
            topBoundY = h * 0.275f,
            bottomBoundY = h * 0.728f,
            arcLiftRatio = 0.42f,
            orbRadius = (h * 0.058f).coerceIn(8.5f * dp, 12.8f * dp),
            dp = dp,
            data = data,
            palette = palette,
            compactTimes = false,
            titleCaseNonActive = false,
        )

        // --- BAWAH LENGKUNGAN: Pil Lutsinar Halus Teks Imsak • Syuruk • Dhuha (TEKS SAHAJA) ---
        val suppCenterY = h * 0.778f
        val suppBarH = (h * 0.088f).coerceIn(13f * dp, 18.5f * dp)
        val suppBarW = w * 0.56f
        val suppRect = RectF(
            (w - suppBarW) * 0.5f,
            suppCenterY - suppBarH * 0.5f,
            (w + suppBarW) * 0.5f,
            suppCenterY + suppBarH * 0.5f,
        )
        canvas.drawRoundRect(
            suppRect,
            suppBarH * 0.5f,
            suppBarH * 0.5f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(if (palette.isLightMode) 95 else 54, Color.red(palette.subCardFill), Color.green(palette.subCardFill), Color.blue(palette.subCardFill))
                style = Paint.Style.FILL
            },
        )
        drawSupplementaryTimesLine(
            canvas = canvas,
            centerX = w * 0.5f,
            baselineY = suppCenterY + suppBarH * 0.22f,
            maxWidth = w * 0.72f,
            imsak = data.imsakTime,
            syuruk = data.syurukTime,
            dhuha = data.dhuhaTime,
            preferredSize = (h * 0.052f).coerceIn(7.5f * dp, 10.6f * dp),
            dp = dp,
            palette = palette,
        )

        // --- GARIS PEMISAH HALUS FOOTER ---
        val divY = h * 0.840f
        canvas.drawLine(
            inset + 2f * dp,
            divY,
            w - inset - 2f * dp,
            divY,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.dividerColor
                strokeWidth = 0.85f * dp
            },
        )

        // --- BARIS FOOTER 3-BAHAGIAN ---
        val footerCenterY = (divY + (h - inset)) * 0.5f
        val footerTextSize = (h * 0.051f).coerceIn(7.2f * dp, 10.2f * dp)
        val footerBaselineY = footerCenterY + footerTextSize * 0.35f
        val footerIconR = (h * 0.036f).coerceIn(5.2f * dp, 7.6f * dp)

        // Kiri: Kiblat
        val qCx = padX + footerIconR
        drawQiblaMiniIcon(canvas, qCx, footerCenterY, footerIconR, dp, palette)
        drawLabelValueInline(
            canvas = canvas,
            startX = qCx + footerIconR + 4.5f * dp,
            baselineY = footerBaselineY,
            label = "KIBLAT: ",
            value = data.qiblaLabel,
            textSize = footerTextSize,
            maxWidth = w * 0.25f,
            palette = palette,
        )

        // Tengah: Pil Tarikh Masihi • Hijrah
        val gregUpper = data.dateMalayShort.uppercase(Locale.ROOT)
        val hijriUpper = data.hijriDate.uppercase(Locale.ROOT)
        val pillDateH = (h * 0.095f).coerceIn(14f * dp, 19.5f * dp)
        val maxDatePillW = w * 0.42f
        val dateFontSize = fitCombinedTextSize("$gregUpper • ", hijriUpper, footerTextSize * 0.94f, maxDatePillW - 18f * dp, 6.0f * dp, palette)
        val dateTextW = measureCombinedWidth("$gregUpper • ", hijriUpper, dateFontSize)
        val datePillW = (dateTextW + 18f * dp).coerceAtMost(maxDatePillW)
        val datePillRect = RectF(
            (w - datePillW) * 0.5f,
            footerCenterY - pillDateH * 0.5f,
            (w + datePillW) * 0.5f,
            footerCenterY + pillDateH * 0.5f,
        )
        canvas.drawRoundRect(
            datePillRect,
            pillDateH * 0.5f,
            pillDateH * 0.5f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.pillFill
                style = Paint.Style.FILL
            },
        )
        canvas.drawRoundRect(
            datePillRect,
            pillDateH * 0.5f,
            pillDateH * 0.5f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.subCardStroke
                style = Paint.Style.STROKE
                strokeWidth = 0.8f * dp
            },
        )
        val dpStartX = w * 0.5f - dateTextW * 0.5f
        val pGreg = makeTextPaint(dateFontSize, palette.textPrimary, bold = true, palette = palette)
        val pHijri = makeTextPaint(dateFontSize, palette.accentRight, bold = true, palette = palette)
        canvas.drawText("$gregUpper • ", dpStartX, footerCenterY + dateFontSize * 0.35f, pGreg)
        canvas.drawText(hijriUpper, dpStartX + pGreg.measureText("$gregUpper • "), footerCenterY + dateFontSize * 0.35f, pHijri)

        // Kanan: Waktu Semasa
        val curLbl = "Waktu Semasa: "
        val curVal = data.nowTime12h
        val curSize = fitCombinedTextSize(curLbl, curVal, footerTextSize, w * 0.26f - footerIconR * 2.5f, 6.2f * dp, palette)
        val curW = measureCombinedWidth(curLbl, curVal, curSize)
        val curStartX = (w - padX) - curW
        drawClockMiniIcon(canvas, curStartX - footerIconR - 4.5f * dp, footerCenterY, footerIconR, dp, palette)
        drawLabelValueInline(
            canvas = canvas,
            startX = curStartX,
            baselineY = footerCenterY + curSize * 0.35f,
            label = curLbl,
            value = curVal,
            textSize = curSize,
            maxWidth = w * 0.27f,
            palette = palette,
        )
    }

    // =========================================================================
    // 4. 4x4 LARGE (Full Dashboard — Rujukan Imej 4)
    // =========================================================================
    private fun drawLarge4x4(
        canvas: Canvas,
        w: Float,
        h: Float,
        dp: Float,
        data: WidgetData,
        palette: GlassPalette,
    ) {
        val outerR = min(24f * dp, min(w, h) * 0.08f)
        val inset = 4.2f * dp
        drawGlassContainer(
            canvas = canvas,
            w = w,
            h = h,
            dp = dp,
            outerRadius = outerR,
            innerInset = inset,
            palette = palette,
            watermarkScale = 1.15f,
        )

        val padX = w * 0.056f

        // --- BARIS ATAS: Ikon + WAKTU SOLAT + Zon • Lokasi • Tarikh (Kiri) | SETERUSNYA + Countdown (Kanan) ---
        val iconR = (min(w, h) * 0.048f).coerceIn(11f * dp, 18f * dp)
        val iconCx = padX + iconR
        val iconCy = h * 0.118f
        drawCrescentStarEmblem(canvas, iconCx, iconCy, iconR, palette)

        val nextNode = fivePrayers[data.nextIndex]
        val nextTime = data.prayerTimes12h[data.nextIndex]

        val pillMaxW = w * 0.44f
        val pillH = (h * 0.072f).coerceIn(19f * dp, 28f * dp)
        val pillTop = h * 0.072f
        val pillRect = drawNextPrayerPill(
            canvas = canvas,
            rightX = w - padX,
            topY = pillTop,
            height = pillH,
            maxWidth = pillMaxW,
            prefix = "SETERUSNYA: ",
            prayerAndTime = "${nextNode.upperLabel} • $nextTime",
            dp = dp,
            palette = palette,
        )

        val cdH = (h * 0.052f).coerceIn(13.5f * dp, 19.5f * dp)
        drawCountdownPill(
            canvas = canvas,
            rightX = w - padX,
            topY = pillRect.bottom + 4.5f * dp,
            height = cdH,
            text = data.countdownLabel,
            dp = dp,
            palette = palette,
        )

        val headerLeftX = iconCx + iconR + 8f * dp
        val headerMaxW = (pillRect.left - headerLeftX - 8f * dp).coerceAtLeast(80f * dp)
        val titlePaint = makeTextPaint(
            sizePx = (h * 0.052f).coerceIn(13f * dp, 20f * dp),
            color = palette.textPrimary,
            bold = true,
            palette = palette,
        )
        fitTextSize(titlePaint, "WAKTU SOLAT", headerMaxW, 10.5f * dp)
        canvas.drawText("WAKTU SOLAT", headerLeftX, h * 0.114f, titlePaint)

        val subText = "${data.zoneCode} • ${data.zoneLocation} • ${data.hijriDate}"
        val subPaint = makeTextPaint(
            sizePx = (h * 0.030f).coerceIn(8.0f * dp, 11.4f * dp),
            color = palette.subtitleTint,
            bold = false,
            palette = palette,
        )
        fitTextSize(subPaint, subText, headerMaxW + 24f * dp, 7.0f * dp)
        canvas.drawText(ellipsize(subText, subPaint, headerMaxW + 24f * dp), headerLeftX, h * 0.156f, subPaint)

        // --- TENGAH ATAS: Lengkungan Orbit 5 Waktu Lebar & Lapang ---
        drawFivePrayerOrbitalArc(
            canvas = canvas,
            leftX = w * 0.115f,
            rightX = w * 0.885f,
            topBoundY = h * 0.225f,
            bottomBoundY = h * 0.595f,
            arcLiftRatio = 0.48f,
            orbRadius = (min(w, h) * 0.044f).coerceIn(10f * dp, 16.5f * dp),
            dp = dp,
            data = data,
            palette = palette,
            compactTimes = false,
            titleCaseNonActive = false,
        )

        // --- TENGAH: Bar Kaca Penuh Imsak • Syuruk • Dhuha (TEKS SAHAJA, tiada ikon bulan) ---
        val suppTop = h * 0.625f
        val suppH = h * 0.072f
        val suppRect = RectF(padX, suppTop, w - padX, suppTop + suppH)
        drawGlassSubCard(canvas, suppRect, 11f * dp, dp, palette)
        drawSupplementaryTimesLine(
            canvas = canvas,
            centerX = w * 0.5f,
            baselineY = suppRect.centerY() + (h * 0.011f),
            maxWidth = suppRect.width() - 18f * dp,
            imsak = data.imsakTime,
            syuruk = data.syurukTime,
            dhuha = data.dhuhaTime,
            preferredSize = (h * 0.031f).coerceIn(8.2f * dp, 11.6f * dp),
            dp = dp,
            palette = palette,
        )

        // --- BAWAH: Grid 2x2 daripada 4 Kad Kaca Beku ---
        val gridTop = suppRect.bottom + h * 0.025f
        val gridBottom = h - inset - h * 0.036f
        val colGap = w * 0.026f
        val rowGap = h * 0.022f
        val cardW = (w - padX * 2f - colGap) * 0.5f
        val cardH = (gridBottom - gridTop - rowGap) * 0.5f
        val cardRadius = 11f * dp

        val card1 = RectF(padX, gridTop, padX + cardW, gridTop + cardH)
        val card2 = RectF(padX + cardW + colGap, gridTop, w - padX, gridTop + cardH)
        val card3 = RectF(padX, gridTop + cardH + rowGap, padX + cardW, gridBottom)
        val card4 = RectF(padX + cardW + colGap, gridTop + cardH + rowGap, w - padX, gridBottom)

        val lblSize = (cardH * 0.21f).coerceIn(7.0f * dp, 9.6f * dp)
        val valSize = (cardH * 0.27f).coerceIn(8.8f * dp, 12.6f * dp)
        val cardIconR = (cardH * 0.22f).coerceIn(7.5f * dp, 11.5f * dp)

        // Kad 1: KIBLAT
        drawGlassSubCard(canvas, card1, cardRadius, dp, palette)
        val c1IconCx = card1.left + 12f * dp + cardIconR
        drawQiblaMiniIcon(canvas, c1IconCx, card1.centerY(), cardIconR, dp, palette)
        val c1TextX = c1IconCx + cardIconR + 9f * dp
        drawCardTwoLineText(
            canvas = canvas,
            startX = c1TextX,
            centerY = card1.centerY(),
            maxWidth = card1.right - c1TextX - 8f * dp,
            label = "KIBLAT",
            valuePrimary = data.qiblaLabel,
            valueSecondary = null,
            lblSize = lblSize,
            valSize = valSize,
            palette = palette,
        )

        // Kad 2: TARIKH (Masihi • Hijrah)
        drawGlassSubCard(canvas, card2, cardRadius, dp, palette)
        val c2TextX = card2.left + 12f * dp
        drawCardTwoLineText(
            canvas = canvas,
            startX = c2TextX,
            centerY = card2.centerY(),
            maxWidth = card2.width() - 22f * dp,
            label = "TARIKH",
            valuePrimary = "${data.dateMalayShort} • ${data.hijriDate}",
            valueSecondary = null,
            lblSize = lblSize,
            valSize = valSize * 0.94f,
            palette = palette,
        )

        // Kad 3: WAKTU SEMASA
        drawGlassSubCard(canvas, card3, cardRadius, dp, palette)
        val c3IconCx = card3.left + 12f * dp + cardIconR
        drawClockMiniIcon(canvas, c3IconCx, card3.centerY(), cardIconR, dp, palette)
        val c3TextX = c3IconCx + cardIconR + 9f * dp
        drawCardTwoLineText(
            canvas = canvas,
            startX = c3TextX,
            centerY = card3.centerY(),
            maxWidth = card3.right - c3TextX - 8f * dp,
            label = "WAKTU SEMASA",
            valuePrimary = data.nowTime12h,
            valueSecondary = null,
            lblSize = lblSize,
            valSize = valSize,
            palette = palette,
        )

        // Kad 4: SOLAT SETERUSNYA
        drawGlassSubCard(canvas, card4, cardRadius, dp, palette)
        val c4TextX = card4.left + 12f * dp
        drawCardTwoLineText(
            canvas = canvas,
            startX = c4TextX,
            centerY = card4.centerY(),
            maxWidth = card4.width() - 22f * dp,
            label = "SOLAT SETERUSNYA",
            valuePrimary = "${nextNode.upperLabel} • $nextTime",
            valueSecondary = " ${data.countdownLabel}",
            lblSize = lblSize,
            valSize = valSize * 0.95f,
            palette = palette,
        )
    }

    // =========================================================================
    // KOMPONEN TERAS: LENGKUNGAN ORBIT 5 WAKTU + BULAN SABIT + RETICLE BERCAYA
    // =========================================================================
    private fun drawFivePrayerOrbitalArc(
        canvas: Canvas,
        leftX: Float,
        rightX: Float,
        topBoundY: Float,
        bottomBoundY: Float,
        arcLiftRatio: Float,
        orbRadius: Float,
        dp: Float,
        data: WidgetData,
        palette: GlassPalette,
        compactTimes: Boolean,
        titleCaseNonActive: Boolean,
        isUltraCompact: Boolean = false,
    ) {
        val availableH = (bottomBoundY - topBoundY).coerceAtLeast(orbRadius * 4f)
        val reticleScale = if (isUltraCompact) 1.50f else 1.60f
        val tickScale = if (isUltraCompact) 0.24f else 0.28f
        val reticleOuterR = orbRadius * reticleScale
        val tickOut = orbRadius * tickScale
        val reticleReach = reticleOuterR + tickOut

        val nameFontSize = if (isUltraCompact) {
            (orbRadius * 0.96f).coerceIn(5.8f * dp, 7.8f * dp)
        } else {
            (orbRadius * 0.84f).coerceIn(6.6f * dp, 11.4f * dp)
        }
        val timeFontSize = if (isUltraCompact) {
            (orbRadius * 0.92f).coerceIn(5.6f * dp, 7.6f * dp)
        } else {
            (orbRadius * 0.82f).coerceIn(6.4f * dp, 11.0f * dp)
        }
        val labelGap = if (isUltraCompact) max(2.2f * dp, orbRadius * 0.30f) else max(3.6f * dp, orbRadius * 0.36f)
        val timeGap = if (isUltraCompact) max(2.2f * dp, orbRadius * 0.30f) else max(3.6f * dp, orbRadius * 0.36f)

        // Ruang tegak yang dijamin di atas nod puncak & di bawah nod sisi supaya SIFAR pertindihan
        val topClearance = reticleReach + labelGap + nameFontSize * 1.15f
        val bottomClearance = reticleReach + timeGap + timeFontSize * 1.15f

        val maxLift = (availableH - topClearance - bottomClearance).coerceAtLeast(orbRadius * 0.55f)
        val arcLift = min(availableH * arcLiftRatio, maxLift)
        val apexY = topBoundY + topClearance
        val baseY = apexY + arcLift

        // Titik kawalan Bezier kuadratik supaya lengkungan melalui tepat ke pusat 5 nod
        val midX = (leftX + rightX) * 0.5f
        val ctrlY = baseY - 2f * arcLift

        // 1. Lengkungan Orbit Gradien Sian (#67E8F9) → Emas (#FCD34D)
        val arcPath = Path().apply {
            moveTo(leftX, baseY)
            quadTo(midX, ctrlY, rightX, baseY)
        }
        val glowArcPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = max(2.8f * dp, orbRadius * 0.34f)
            strokeCap = Paint.Cap.ROUND
            shader = LinearGradient(
                leftX,
                baseY,
                rightX,
                baseY,
                intArrayOf(
                    Color.TRANSPARENT,
                    withAlpha(palette.accentLeft, if (palette.isLightMode) 80 else 110),
                    withAlpha(palette.accentRight, if (palette.isLightMode) 80 else 110),
                    Color.TRANSPARENT,
                ),
                floatArrayOf(0f, 0.22f, 0.78f, 1f),
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawPath(arcPath, glowArcPaint)

        val coreArcPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = max(1.25f * dp, orbRadius * 0.14f)
            strokeCap = Paint.Cap.ROUND
            shader = LinearGradient(
                leftX,
                baseY,
                rightX,
                baseY,
                intArrayOf(
                    withAlpha(palette.accentLeft, 40),
                    palette.accentLeft,
                    blendColors(palette.accentLeft, palette.accentRight, 0.5f),
                    palette.accentRight,
                    withAlpha(palette.accentRight, 40),
                ),
                floatArrayOf(0f, 0.18f, 0.50f, 0.82f, 1f),
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawPath(arcPath, coreArcPaint)

        // 2. Lukis 5 Nod Solat + Reticle + Label Berjarak Ketat
        val slotWidth = (rightX - leftX) / 4f
        for (i in fivePrayers.indices) {
            val t = i / 4f
            val oneMinusT = 1f - t
            val cx = leftX + (rightX - leftX) * t
            val cy = (oneMinusT * oneMinusT * baseY) + (2f * oneMinusT * t * ctrlY) + (t * t * baseY)

            val node = fivePrayers[i]
            val isActive = i == data.currentIndex
            val r = if (isActive) orbRadius * 1.08f else orbRadius

            // Reticle bercahaya di sekeliling waktu solat semasa/seterusnya
            if (isActive) {
                drawActiveReticle(canvas, cx, cy, r, dp, palette, reticleScale, tickScale)
            }

            // Sfera bulan sabit 3D
            drawMoonPhaseOrb(canvas, cx, cy, r, node.moonStyle, isActive, dp, palette)

            // Pengiraan kedudukan label atas & masa bawah dengan jarak anti-pertindihan ketat
            val upperEdge = if (isActive) (r * reticleScale + r * tickScale + labelGap) else (r + labelGap * 1.25f)
            val lowerEdge = if (isActive) (r * reticleScale + r * tickScale + timeGap) else (r + timeGap * 1.25f)

            val labelText = if (titleCaseNonActive && !isActive) node.titleLabel else node.upperLabel
            val namePaint = makeTextPaint(
                sizePx = if (isActive) nameFontSize * 1.06f else nameFontSize,
                color = if (isActive) {
                    if (palette.isLightMode) palette.textPrimary else Color.WHITE
                } else {
                    palette.textPrimary
                },
                bold = true,
                palette = palette,
            )
            fitTextSize(namePaint, labelText, slotWidth * 0.96f, 5.4f * dp)
            namePaint.textAlign = Paint.Align.CENTER
            val nameBaselineY = cy - upperEdge - namePaint.descent()
            canvas.drawText(labelText, cx, nameBaselineY, namePaint)

            val rawTime = data.prayerTimes12h[i]
            val displayTime = if (compactTimes) stripAmPm(rawTime) else rawTime
            val timePaint = makeTextPaint(
                sizePx = if (isActive) timeFontSize * 1.06f else timeFontSize,
                color = if (isActive) {
                    if (palette.isLightMode) palette.accentLeft else Color.WHITE
                } else {
                    palette.textPrimary
                },
                bold = isActive || !compactTimes,
                palette = palette,
            )
            fitTextSize(timePaint, displayTime, slotWidth * 0.98f, 5.4f * dp)
            timePaint.textAlign = Paint.Align.CENTER
            val timeBaselineY = cy + lowerEdge - timePaint.ascent()
            canvas.drawText(displayTime, cx, timeBaselineY, timePaint)
        }
    }

    private fun drawActiveReticle(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        orbR: Float,
        dp: Float,
        palette: GlassPalette,
        reticleScale: Float = 1.60f,
        tickScale: Float = 0.28f,
    ) {
        val outerR = orbR * reticleScale
        val innerR = orbR * (reticleScale - 0.28f)
        val tickOut = orbR * tickScale
        val tickIn = orbR * 0.16f

        // Halo bercahaya lembut di luar
        val haloPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            shader = RadialGradient(
                cx,
                cy,
                outerR * 1.50f,
                intArrayOf(
                    withAlpha(palette.accentRight, if (palette.isLightMode) 55 else 95),
                    withAlpha(palette.accentLeft, if (palette.isLightMode) 36 else 65),
                    Color.TRANSPARENT,
                ),
                floatArrayOf(0.28f, 0.68f, 1f),
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawCircle(cx, cy, outerR * 1.50f, haloPaint)

        // Cincin luar gradien sian → emas
        val outerStroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = max(1.9f * dp, orbR * 0.18f)
            shader = LinearGradient(
                cx - outerR,
                cy,
                cx + outerR,
                cy,
                palette.accentLeft,
                palette.accentRight,
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawCircle(cx, cy, outerR, outerStroke)

        // Cincin dalam halus
        val innerStroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = max(0.85f * dp, orbR * 0.08f)
            shader = LinearGradient(
                cx - innerR,
                cy,
                cx + innerR,
                cy,
                withAlpha(palette.accentLeft, 150),
                withAlpha(palette.accentRight, 150),
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawCircle(cx, cy, innerR, innerStroke)

        // 4 tanda silang (crosshair ticks) pada 12, 3, 6, 9
        val tickPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = max(1.35f * dp, orbR * 0.13f)
            strokeCap = Paint.Cap.ROUND
        }
        val midColor = blendColors(palette.accentLeft, palette.accentRight, 0.5f)
        // Atas & Bawah
        tickPaint.color = midColor
        canvas.drawLine(cx, cy - outerR - tickOut, cx, cy - innerR + tickIn, tickPaint)
        canvas.drawLine(cx, cy + innerR - tickIn, cx, cy + outerR + tickOut, tickPaint)
        // Kiri (Sian)
        tickPaint.color = palette.accentLeft
        canvas.drawLine(cx - outerR - tickOut, cy, cx - innerR + tickIn, cy, tickPaint)
        // Kanan (Emas)
        tickPaint.color = palette.accentRight
        canvas.drawLine(cx + innerR - tickIn, cy, cx + outerR + tickOut, cy, tickPaint)
    }

    private fun drawMoonPhaseOrb(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        r: Float,
        moonStyle: MoonPhaseStyle,
        isActive: Boolean,
        dp: Float,
        palette: GlassPalette,
    ) {
        val isCool = moonStyle == MoonPhaseStyle.COOL_LEFT || moonStyle == MoonPhaseStyle.COOL_RIGHT

        // Cahaya lembut di sekeliling sfera bulan
        val glowColor = if (isCool) {
            Color.parseColor("#93C5FD")
        } else {
            Color.parseColor("#FDE68A")
        }
        val glowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            shader = RadialGradient(
                cx,
                cy,
                r * 1.55f,
                intArrayOf(
                    withAlpha(glowColor, if (isActive) 115 else 68),
                    Color.TRANSPARENT,
                ),
                floatArrayOf(0.45f, 1f),
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawCircle(cx, cy, r * 1.55f, glowPaint)

        // Badan gelap sfera bulan
        val darkBodyPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            shader = RadialGradient(
                cx,
                cy - r * 0.2f,
                r * 1.25f,
                if (isCool) {
                    intArrayOf(Color.parseColor("#334863"), Color.parseColor("#182538"))
                } else {
                    intArrayOf(Color.parseColor("#544632"), Color.parseColor("#2A2218"))
                },
                floatArrayOf(0f, 1f),
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawCircle(cx, cy, r, darkBodyPaint)

        // Sabit bercahaya (Path.Op.DIFFERENCE untuk ketajaman vektor sempurna)
        val mainCircle = Path().apply { addCircle(cx, cy, r * 0.99f, Path.Direction.CW) }
        val (dx, dy) = when (moonStyle) {
            MoonPhaseStyle.COOL_LEFT -> 0.44f * r to -0.24f * r
            MoonPhaseStyle.WARM_BOTTOM_LEFT -> 0.46f * r to -0.34f * r
            MoonPhaseStyle.WARM_CENTER -> 0.42f * r to -0.38f * r
            MoonPhaseStyle.WARM_BOTTOM_RIGHT -> -0.44f * r to -0.34f * r
            MoonPhaseStyle.COOL_RIGHT -> -0.42f * r to -0.26f * r
        }
        val cutoutCircle = Path().apply { addCircle(cx + dx, cy + dy, r * 0.92f, Path.Direction.CW) }
        val crescentPath = Path()
        crescentPath.op(mainCircle, cutoutCircle, Path.Op.DIFFERENCE)

        val crescentPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            shader = LinearGradient(
                cx - r,
                cy - r,
                cx + r,
                cy + r,
                if (isCool) Color.parseColor("#F1F5F9") else Color.parseColor("#FFFBEB"),
                if (isCool) Color.parseColor("#94A3B8") else Color.parseColor("#F59E0B"),
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawPath(crescentPath, crescentPaint)

        // Rim halus sfera
        val rimPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 0.75f * dp
            color = if (isCool) Color.argb(120, 203, 213, 225) else Color.argb(150, 253, 224, 71)
        }
        canvas.drawCircle(cx, cy, r, rimPaint)
    }

    // =========================================================================
    // BEKAS KACA BEKU, BINGKAI GRADIEN SIAN-EMAS & CORAK GEOMETRI ISLAMIK HALUS
    // =========================================================================
    private fun drawGlassContainer(
        canvas: Canvas,
        w: Float,
        h: Float,
        dp: Float,
        outerRadius: Float,
        innerInset: Float,
        palette: GlassPalette,
        watermarkScale: Float,
    ) {
        val outerRect = RectF(0.6f * dp, 0.6f * dp, w - 0.6f * dp, h - 0.6f * dp)
        val innerRect = RectF(innerInset, innerInset, w - innerInset, h - innerInset)
        val innerRadius = (outerRadius - innerInset).coerceAtLeast(8f * dp)

        // 1. Latar kaca lutsinar dengan gradien tegak
        val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            shader = LinearGradient(
                0f,
                0f,
                w * 0.25f,
                h,
                palette.bgTop,
                palette.bgBottom,
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawRoundRect(outerRect, outerRadius, outerRadius, bgPaint)

        // 2. Klip dalaman untuk kilauan kaca atas & corak geometri Islamik penjuru
        val innerClip = Path().apply {
            addRoundRect(innerRect, innerRadius, innerRadius, Path.Direction.CW)
        }
        canvas.save()
        canvas.clipPath(innerClip)

        // Kilauan kaca lembut di bahagian atas (inner top sheen)
        if (palette.topSheenAlpha > 0) {
            val sheenPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.FILL
                shader = LinearGradient(
                    0f,
                    innerRect.top,
                    0f,
                    innerRect.top + innerRect.height() * 0.32f,
                    Color.argb(palette.topSheenAlpha, 255, 255, 255),
                    Color.TRANSPARENT,
                    Shader.TileMode.CLAMP,
                )
            }
            canvas.drawRect(innerRect.left, innerRect.top, innerRect.right, innerRect.top + innerRect.height() * 0.32f, sheenPaint)
        }

        // Cahaya atmosfera sangat halus di sudut kiri-atas (sian) & kanan-bawah (emas)
        val bloomPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            shader = RadialGradient(
                w * 0.14f,
                h * 0.18f,
                max(w, h) * 0.45f,
                withAlpha(palette.accentLeft, if (palette.isLightMode) 22 else 26),
                Color.TRANSPARENT,
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawRect(innerRect, bloomPaint)

        // Corak bintang geometri Islamik (5%-8% kelegapan) di penjuru bawah-kiri & atas-kanan
        val rosetteRadius = min(w, h) * 0.32f * watermarkScale
        drawIslamicGeometricRosette(
            canvas = canvas,
            cx = innerRect.left + rosetteRadius * 0.38f,
            cy = innerRect.bottom - rosetteRadius * 0.25f,
            radius = rosetteRadius,
            color = palette.watermarkLeft,
            strokeW = 0.85f * dp,
        )
        drawIslamicGeometricRosette(
            canvas = canvas,
            cx = innerRect.right - rosetteRadius * 0.30f,
            cy = innerRect.top + rosetteRadius * 0.30f,
            radius = rosetteRadius * 1.06f,
            color = palette.watermarkRight,
            strokeW = 0.85f * dp,
        )

        canvas.restore()

        // 3. Bingkai luar gelap/lembut + Bingkai dalam 1dp gradien sian → emas yang tajam
        val outerStroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 1.0f * dp
            color = withAlpha(palette.subCardStroke, if (palette.isLightMode) 110 else 95)
        }
        canvas.drawRoundRect(outerRect, outerRadius, outerRadius, outerStroke)

        val borderAlpha = if (palette.needsTextShadow) 185 else 215
        val innerBorderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 1.15f * dp
            shader = LinearGradient(
                innerRect.left,
                innerRect.top,
                innerRect.right,
                innerRect.bottom,
                intArrayOf(
                    withAlpha(palette.accentRight, borderAlpha),
                    withAlpha(palette.accentLeft, borderAlpha),
                    withAlpha(palette.accentRight, borderAlpha),
                ),
                floatArrayOf(0f, 0.50f, 1f),
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawRoundRect(innerRect, innerRadius, innerRadius, innerBorderPaint)
    }

    /**
     * Melukis corak bunga geometri Islamik 8-penjuru / 16-penjuru (Rub el Hizb + kelopak bintang)
     * yang halus pada kelegapan 5%–8% di penjuru widget.
     */
    private fun drawIslamicGeometricRosette(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        radius: Float,
        color: Int,
        strokeW: Float,
    ) {
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = color
            style = Paint.Style.STROKE
            strokeWidth = strokeW
        }

        // Bintang 8-penjuru dalaman & luaran
        drawStarPolygon(canvas, cx, cy, radius * 0.42f, radius * 0.24f, 8, paint)
        drawStarPolygon(canvas, cx, cy, radius * 0.72f, radius * 0.48f, 8, paint)
        drawStarPolygon(canvas, cx, cy, radius * 1.00f, radius * 0.74f, 16, paint)

        // Jejari geometri bersilang halus
        for (k in 0 until 8) {
            val angle = Math.toRadians(k * 45.0)
            val x1 = cx + (cos(angle) * radius * 0.24f).toFloat()
            val y1 = cy + (sin(angle) * radius * 0.24f).toFloat()
            val x2 = cx + (cos(angle) * radius * 0.98f).toFloat()
            val y2 = cy + (sin(angle) * radius * 0.98f).toFloat()
            canvas.drawLine(x1, y1, x2, y2, paint)
        }
    }

    private fun drawStarPolygon(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        outerR: Float,
        innerR: Float,
        points: Int,
        paint: Paint,
    ) {
        val path = Path()
        val total = points * 2
        for (i in 0 until total) {
            val angle = Math.toRadians(i * (360.0 / total) - 90.0)
            val r = if (i % 2 == 0) outerR else innerR
            val px = cx + (cos(angle) * r).toFloat()
            val py = cy + (sin(angle) * r).toFloat()
            if (i == 0) path.moveTo(px, py) else path.lineTo(px, py)
        }
        path.close()
        canvas.drawPath(path, paint)
    }

    // =========================================================================
    // KOMPONEN UI HALUS: IKON BULAN-BINTANG, PIL SETERUSNYA, KAD KACA & TEKS
    // =========================================================================
    private fun drawCrescentStarEmblem(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        r: Float,
        palette: GlassPalette,
    ) {
        // Cahaya belakang halus
        val halo = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                cx,
                cy,
                r * 1.65f,
                withAlpha(palette.accentLeft, if (palette.isLightMode) 50 else 85),
                Color.TRANSPARENT,
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawCircle(cx, cy, r * 1.65f, halo)

        // Bulan sabit vektor
        val outer = Path().apply { addCircle(cx, cy, r, Path.Direction.CW) }
        val inner = Path().apply { addCircle(cx + r * 0.42f, cy - r * 0.24f, r * 0.84f, Path.Direction.CW) }
        val crescent = Path()
        crescent.op(outer, inner, Path.Op.DIFFERENCE)

        val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            shader = LinearGradient(
                cx - r,
                cy + r,
                cx + r,
                cy - r,
                palette.accentLeft,
                palette.accentRight,
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawPath(crescent, fill)

        // Bintang 5-penjuru kecil di dalam lengkung sabit
        val starPath = Path()
        val sx = cx + r * 0.34f
        val sy = cy - r * 0.26f
        val srOuter = r * 0.36f
        val srInner = r * 0.15f
        for (i in 0 until 10) {
            val angle = Math.toRadians(i * 36.0 - 90.0)
            val rad = if (i % 2 == 0) srOuter else srInner
            val px = sx + (cos(angle) * rad).toFloat()
            val py = sy + (sin(angle) * rad).toFloat()
            if (i == 0) starPath.moveTo(px, py) else starPath.lineTo(px, py)
        }
        starPath.close()
        canvas.drawPath(starPath, fill)
    }

    private fun drawNextPrayerPill(
        canvas: Canvas,
        rightX: Float,
        topY: Float,
        height: Float,
        maxWidth: Float,
        prefix: String,
        prayerAndTime: String,
        dp: Float,
        palette: GlassPalette,
        highlightFirstPart: Boolean = false,
    ): RectF {
        val padH = 10f * dp
        val targetSize = (height * 0.46f).coerceIn(7.2f * dp, 11.4f * dp)
        val fullText = "$prefix$prayerAndTime"
        val measurePaint = makeTextPaint(targetSize, palette.textPrimary, bold = true, palette = palette)
        fitTextSize(measurePaint, fullText, maxWidth - padH * 2f, 6.2f * dp)

        val textW = measurePaint.measureText(fullText)
        val pillW = (textW + padH * 2f).coerceAtMost(maxWidth)
        val rect = RectF(rightX - pillW, topY, rightX, topY + height)
        val radius = height * 0.5f

        // Cahaya luar halus
        val glowRect = RectF(rect.left - 1.5f * dp, rect.top - 1.5f * dp, rect.right + 1.5f * dp, rect.bottom + 1.5f * dp)
        canvas.drawRoundRect(
            glowRect,
            radius + 1.5f * dp,
            radius + 1.5f * dp,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 2.6f * dp
                shader = LinearGradient(
                    rect.left,
                    rect.top,
                    rect.right,
                    rect.top,
                    withAlpha(palette.accentLeft, 48),
                    withAlpha(palette.accentRight, 48),
                    Shader.TileMode.CLAMP,
                )
            },
        )

        // Isi kaca pil
        canvas.drawRoundRect(
            rect,
            radius,
            radius,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.FILL
                shader = LinearGradient(
                    rect.left,
                    rect.top,
                    rect.right,
                    rect.bottom,
                    withAlpha(palette.accentLeft, if (palette.isLightMode) 30 else 44),
                    withAlpha(palette.accentRight, if (palette.isLightMode) 28 else 42),
                    Shader.TileMode.CLAMP,
                )
            },
        )
        canvas.drawRoundRect(
            rect,
            radius,
            radius,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = withAlpha(palette.pillFill, if (palette.isLightMode) 175 else 135)
                style = Paint.Style.FILL
            },
        )

        // Bingkai gradien sian → emas
        canvas.drawRoundRect(
            rect,
            radius,
            radius,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 1.15f * dp
                shader = LinearGradient(
                    rect.left,
                    rect.top,
                    rect.right,
                    rect.top,
                    palette.accentLeft,
                    palette.accentRight,
                    Shader.TileMode.CLAMP,
                )
            },
        )

        val baselineY = rect.centerY() - (measurePaint.ascent() + measurePaint.descent()) * 0.5f
        val startX = rect.centerX() - textW * 0.5f
        if (prefix.isNotEmpty()) {
            val pPrefix = makeTextPaint(measurePaint.textSize, palette.subtitleTint, bold = true, palette = palette)
            val pMain = makeTextPaint(measurePaint.textSize, palette.textPrimary, bold = true, palette = palette)
            canvas.drawText(prefix, startX, baselineY, pPrefix)
            canvas.drawText(prayerAndTime, startX + pPrefix.measureText(prefix), baselineY, pMain)
        } else if (highlightFirstPart && prayerAndTime.contains("•")) {
            val idx = prayerAndTime.indexOf("•")
            val first = prayerAndTime.substring(0, idx)
            val rest = prayerAndTime.substring(idx)
            val pFirst = makeTextPaint(measurePaint.textSize, palette.subtitleTint, bold = true, palette = palette)
            val pRest = makeTextPaint(measurePaint.textSize, palette.textPrimary, bold = true, palette = palette)
            canvas.drawText(first, startX, baselineY, pFirst)
            canvas.drawText(rest, startX + pFirst.measureText(first), baselineY, pRest)
        } else {
            canvas.drawText(fullText, startX, baselineY, measurePaint)
        }
        return rect
    }

    private fun drawCountdownPill(
        canvas: Canvas,
        rightX: Float,
        topY: Float,
        height: Float,
        text: String,
        dp: Float,
        palette: GlassPalette,
    ): RectF {
        val textSize = (height * 0.54f).coerceIn(6.2f * dp, 9.4f * dp)
        val textPaint = makeTextPaint(textSize, palette.textSecondary, bold = false, palette = palette)
        val dotR = (height * 0.16f).coerceIn(1.8f * dp, 3.0f * dp)
        val padH = 7.5f * dp
        val gap = 4.5f * dp
        val textW = textPaint.measureText(text)
        val pillW = padH * 2f + dotR * 2f + gap + textW
        val rect = RectF(rightX - pillW, topY, rightX, topY + height)
        val r = height * 0.5f

        canvas.drawRoundRect(
            rect,
            r,
            r,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.pillFill
                style = Paint.Style.FILL
            },
        )
        canvas.drawRoundRect(
            rect,
            r,
            r,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.subCardStroke
                style = Paint.Style.STROKE
                strokeWidth = 0.8f * dp
            },
        )

        // Titik emas bercahaya kecil
        val dotCx = rect.left + padH + dotR
        val dotCy = rect.centerY()
        canvas.drawCircle(
            dotCx,
            dotCy,
            dotR * 1.9f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = withAlpha(palette.accentRight, 75)
                style = Paint.Style.FILL
            },
        )
        canvas.drawCircle(
            dotCx,
            dotCy,
            dotR,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.accentRight
                style = Paint.Style.FILL
            },
        )

        val baselineY = rect.centerY() - (textPaint.ascent() + textPaint.descent()) * 0.5f
        canvas.drawText(text, dotCx + dotR + gap, baselineY, textPaint)
        return rect
    }

    /**
     * Memaparkan baris teks tunggal `Imsak: [masa] • Syuruk: [masa] • Dhuha: [masa]`
     * TANPA sebarang ikon bulan.
     */
    private fun drawSupplementaryTimesLine(
        canvas: Canvas,
        centerX: Float,
        baselineY: Float,
        maxWidth: Float,
        imsak: String,
        syuruk: String,
        dhuha: String,
        preferredSize: Float,
        dp: Float,
        palette: GlassPalette,
        alignRightAt: Float? = null,
    ) {
        val segments = listOf(
            "Imsak: " to false,
            imsak to true,
            "  •  Syuruk: " to false,
            syuruk to true,
            "  •  Dhuha: " to false,
            dhuha to true,
        )
        val compactSegments = listOf(
            "Imsak: " to false,
            imsak to true,
            " • Syuruk: " to false,
            syuruk to true,
            " • Dhuha: " to false,
            dhuha to true,
        )

        var chosen = segments
        var fontSize = preferredSize
        var totalW = measureSegmentedWidth(chosen, fontSize)
        if (totalW > maxWidth) {
            chosen = compactSegments
            totalW = measureSegmentedWidth(chosen, fontSize)
        }
        while (totalW > maxWidth && fontSize > 5.6f * dp) {
            fontSize -= 0.4f * dp
            totalW = measureSegmentedWidth(chosen, fontSize)
        }

        val pLabel = makeTextPaint(fontSize, palette.textSecondary, bold = false, palette = palette)
        val pValue = makeTextPaint(fontSize, palette.textPrimary, bold = true, palette = palette)

        var x = if (alignRightAt != null) {
            alignRightAt - totalW
        } else {
            centerX - totalW * 0.5f
        }
        for ((seg, isBold) in chosen) {
            val paint = if (isBold) pValue else pLabel
            canvas.drawText(seg, x, baselineY, paint)
            x += paint.measureText(seg)
        }
    }

    private fun drawGlassSubCard(
        canvas: Canvas,
        rect: RectF,
        radius: Float,
        dp: Float,
        palette: GlassPalette,
    ) {
        canvas.drawRoundRect(
            rect,
            radius,
            radius,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.subCardFill
                style = Paint.Style.FILL
            },
        )
        canvas.drawRoundRect(
            rect,
            radius,
            radius,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.subCardStroke
                style = Paint.Style.STROKE
                strokeWidth = 0.9f * dp
            },
        )
    }

    private fun drawCardTwoLineText(
        canvas: Canvas,
        startX: Float,
        centerY: Float,
        maxWidth: Float,
        label: String,
        valuePrimary: String,
        valueSecondary: String?,
        lblSize: Float,
        valSize: Float,
        palette: GlassPalette,
    ) {
        val pLbl = makeTextPaint(lblSize, palette.textSecondary, bold = true, palette = palette)
        val pVal = makeTextPaint(valSize, palette.textPrimary, bold = true, palette = palette)
        val combined = valuePrimary + (valueSecondary ?: "")
        fitTextSize(pVal, combined, maxWidth, lblSize * 0.85f)

        val lblY = centerY - pVal.textSize * 0.28f
        val valY = centerY + pVal.textSize * 0.86f
        canvas.drawText(label, startX, lblY, pLbl)
        canvas.drawText(valuePrimary, startX, valY, pVal)
        if (!valueSecondary.isNullOrEmpty()) {
            val pSec = makeTextPaint(pVal.textSize * 0.92f, palette.textSecondary, bold = false, palette = palette)
            canvas.drawText(valueSecondary, startX + pVal.measureText(valuePrimary), valY, pSec)
        }
    }

    private fun drawQiblaMiniIcon(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        r: Float,
        dp: Float,
        palette: GlassPalette,
    ) {
        val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = palette.accentLeft
            style = Paint.Style.STROKE
            strokeWidth = max(1.1f * dp, r * 0.16f)
        }
        canvas.drawCircle(cx, cy, r, ring)

        // Anak panah kompas kecil mengarah kanan-atas
        val arrow = Path().apply {
            moveTo(cx + r * 0.48f, cy - r * 0.48f)
            lineTo(cx - r * 0.44f, cy - r * 0.04f)
            lineTo(cx - r * 0.04f, cy + r * 0.04f)
            lineTo(cx + r * 0.04f, cy + r * 0.44f)
            close()
        }
        canvas.drawPath(
            arrow,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.accentLeft
                style = Paint.Style.FILL
            },
        )
    }

    private fun drawClockMiniIcon(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        r: Float,
        dp: Float,
        palette: GlassPalette,
    ) {
        val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = palette.accentRight
            style = Paint.Style.STROKE
            strokeWidth = max(1.1f * dp, r * 0.16f)
            strokeCap = Paint.Cap.ROUND
        }
        canvas.drawCircle(cx, cy, r, stroke)
        canvas.drawLine(cx, cy, cx, cy - r * 0.52f, stroke)
        canvas.drawLine(cx, cy, cx + r * 0.42f, cy + r * 0.24f, stroke)
    }

    private fun drawLabelValueInline(
        canvas: Canvas,
        startX: Float,
        baselineY: Float,
        label: String,
        value: String,
        textSize: Float,
        maxWidth: Float,
        palette: GlassPalette,
    ) {
        val fitted = fitCombinedTextSize(label, value, textSize, maxWidth, textSize * 0.72f, palette)
        val pLbl = makeTextPaint(fitted, palette.textSecondary, bold = false, palette = palette)
        val pVal = makeTextPaint(fitted, palette.textPrimary, bold = true, palette = palette)
        canvas.drawText(label, startX, baselineY, pLbl)
        canvas.drawText(value, startX + pLbl.measureText(label), baselineY, pVal)
    }

    private fun drawStyledMicroTabText(
        canvas: Canvas,
        centerX: Float,
        baselineY: Float,
        qibla: String,
        nowTime: String,
        textSize: Float,
        palette: GlassPalette,
    ) {
        val segs = listOf(
            "Kiblat " to false,
            qibla to true,
            " • Waktu Semasa: " to false,
            nowTime to true,
        )
        val pLbl = makeTextPaint(textSize, palette.textSecondary, bold = false, palette = palette)
        val pVal = makeTextPaint(textSize, palette.textPrimary, bold = true, palette = palette)
        var x = centerX - measureSegmentedWidth(segs, textSize) * 0.5f
        for ((txt, isBold) in segs) {
            val p = if (isBold) pVal else pLbl
            canvas.drawText(txt, x, baselineY, p)
            x += p.measureText(txt)
        }
    }

    // =========================================================================
    // UTILITI TIPOGRAFI, WARNA & MASA MALAYSIA (UTC+8)
    // =========================================================================
    private fun makeTextPaint(
        sizePx: Float,
        color: Int,
        bold: Boolean,
        palette: GlassPalette,
    ): Paint {
        return Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = sizePx
            this.color = color
            typeface = Typeface.create(Typeface.SANS_SERIF, if (bold) Typeface.BOLD else Typeface.NORMAL)
            if (palette.needsTextShadow) {
                setShadowLayer(4.2f, 0f, 1.5f, Color.argb(215, 0, 0, 0))
            }
        }
    }

    private fun fitTextSize(paint: Paint, text: String, maxWidth: Float, minSizePx: Float) {
        if (maxWidth <= 0f) return
        while (paint.measureText(text) > maxWidth && paint.textSize > minSizePx) {
            paint.textSize = (paint.textSize - 0.6f).coerceAtLeast(minSizePx)
        }
    }

    private fun fitCombinedTextSize(
        label: String,
        value: String,
        preferredSize: Float,
        maxWidth: Float,
        minSize: Float,
        palette: GlassPalette,
    ): Float {
        var sz = preferredSize
        while (measureCombinedWidth(label, value, sz) > maxWidth && sz > minSize) {
            sz = (sz - 0.5f).coerceAtLeast(minSize)
        }
        return sz
    }

    private fun measureCombinedWidth(label: String, value: String, sizePx: Float): Float {
        val p1 = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = sizePx
            typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.NORMAL)
        }
        val p2 = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = sizePx
            typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
        }
        return p1.measureText(label) + p2.measureText(value)
    }

    private fun measureSegmentedWidth(segments: List<Pair<String, Boolean>>, sizePx: Float): Float {
        val pNorm = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = sizePx
            typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.NORMAL)
        }
        val pBold = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = sizePx
            typeface = Typeface.create(Typeface.SANS_SERIF, Typeface.BOLD)
        }
        var total = 0f
        for ((txt, bold) in segments) {
            total += if (bold) pBold.measureText(txt) else pNorm.measureText(txt)
        }
        return total
    }

    private fun ellipsize(text: String, paint: Paint, maxWidth: Float): String {
        if (paint.measureText(text) <= maxWidth) return text
        var end = text.length
        while (end > 4 && paint.measureText(text.substring(0, end) + "…") > maxWidth) {
            end--
        }
        return text.substring(0, end).trimEnd() + "…"
    }

    private fun stripAmPm(time12h: String): String {
        return time12h.replace(" AM", "", ignoreCase = true)
            .replace(" PM", "", ignoreCase = true)
            .trim()
    }

    private fun withAlpha(color: Int, alpha: Int): Int {
        return Color.argb(alpha.coerceIn(0, 255), Color.red(color), Color.green(color), Color.blue(color))
    }

    private fun blendColors(c1: Int, c2: Int, ratio: Float): Int {
        val inv = 1f - ratio
        return Color.argb(
            (Color.alpha(c1) * inv + Color.alpha(c2) * ratio).roundToInt(),
            (Color.red(c1) * inv + Color.red(c2) * ratio).roundToInt(),
            (Color.green(c1) * inv + Color.green(c2) * ratio).roundToInt(),
            (Color.blue(c1) * inv + Color.blue(c2) * ratio).roundToInt(),
        )
    }

    private fun formatCountdownPill(diffMs: Long): String {
        val totalMin = ((diffMs + 30_000L) / 60_000L).coerceAtLeast(0L)
        if (totalMin <= 0L) return "(Masuk waktu)"
        val hours = totalMin / 60L
        val mins = totalMin % 60L
        return when {
            hours == 0L -> "(Lagi $mins min)"
            mins == 0L -> "(Lagi ${hours}j)"
            else -> "(Lagi ${hours}j ${mins}m)"
        }
    }

    private fun formatMalaysiaClock12h(nowMs: Long): String {
        val sdf = SimpleDateFormat("h:mm a", Locale.US).apply {
            timeZone = TimeZone.getTimeZone("Asia/Kuala_Lumpur")
        }
        return sdf.format(Date(nowMs))
    }

    private fun formatCurrentMalayShortDate(nowMs: Long): String {
        val cal = java.util.Calendar.getInstance(TimeZone.getTimeZone("Asia/Kuala_Lumpur")).apply {
            timeInMillis = nowMs
        }
        val days = arrayOf("", "Ahad", "Isnin", "Selasa", "Rabu", "Khamis", "Jumaat", "Sabtu")
        val months = arrayOf("Jan", "Feb", "Mac", "Apr", "Mei", "Jun", "Jul", "Ogo", "Sep", "Okt", "Nov", "Dis")
        val dow = days[cal.get(java.util.Calendar.DAY_OF_WEEK)]
        val day = cal.get(java.util.Calendar.DAY_OF_MONTH)
        val mon = months[cal.get(java.util.Calendar.MONTH)]
        val yr = cal.get(java.util.Calendar.YEAR)
        return "$dow, $day $mon $yr"
    }

    /**
     * Menjadualkan penggera ringan (AlarmManager.RTC tanpa membangunkan CPU tidur)
     * pada minit seterusnya & pada saat masuk waktu solat supaya `Waktu Semasa`,
     * baki masa `(Lagi XX min)`, dan reticle waktu semasa kekal segar dan jimat bateri.
     */
    private fun scheduleWidgetRefreshAlarms(context: Context) {
        try {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val nowMs = System.currentTimeMillis()

            // 1. Kemas kini minit berikutnya (non-wakeup RTC) supaya Waktu Semasa & countdown tepat
            val nextMinuteMs = ((nowMs / 60_000L) + 1L) * 60_000L + 500L
            // 2. Juga semak masa masuk waktu solat seterusnya
            var nextPrayerMs: Long? = null
            for (node in fivePrayers) {
                val ms = prefs.getLong("ms_${node.key}", 0L)
                if (ms > nowMs + 1_000L && (nextPrayerMs == null || ms < nextPrayerMs)) {
                    nextPrayerMs = ms
                }
            }

            val triggerAt = if (nextPrayerMs != null && nextPrayerMs < nextMinuteMs) {
                nextPrayerMs + 1_000L
            } else {
                nextMinuteMs
            }

            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            val intent = Intent(context, NoorSolatCompactWidgetProvider::class.java).apply {
                action = ACTION_REFRESH_WIDGETS
            }
            val pi = PendingIntent.getBroadcast(
                context,
                9102,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            alarmManager.set(AlarmManager.RTC, triggerAt, pi)
        } catch (_: Exception) {
            // Diabaikan jika sistem menyekat penggera latar belakang
        }
    }
}
