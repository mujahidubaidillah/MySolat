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
import androidx.core.content.ContextCompat
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin

enum class WidgetSize {
    STRIP,   // 4x1 Bar Nipis
    MINI,    // 2x2 Mini
    COMPACT, // 4x2 Kompak
    MEDIUM,  // 4x3 Sederhana
    LARGE,   // 4x4 Penuh + Puasa
}

enum class WidgetThemeMode(val key: String) {
    AUTO("auto"),           // Ikut warna telefon (Material You + Auto Dark/Light)
    DARK("dark"),           // Mod Gelap (Midnight Glass)
    LIGHT("light"),         // Mod Cerah (Frost Pearl)
    AMOLED("amoled"),       // Mod AMOLED (Hitam Tulen #000000)
    INVISIBLE("invisible"); // Mod Tembus Pandang (Lutsinar atas wallpaper)

    companion object {
        fun fromKey(raw: String?): WidgetThemeMode {
            return entries.firstOrNull { it.key == raw } ?: AUTO
        }
    }
}

/**
 * Enjin lukisan Canvas HD untuk kesemua 5 saiz Widget Skrin Utama MySolat
 * (4x1 Bar Nipis, 2x2 Mini, 4x2 Kompak, 4x3 Sederhana, 4x4 Penuh)
 * dan 5 Mod Visual (Auto Material You, Gelap, Cerah, AMOLED, Tembus Pandang / Invisible).
 *
 * Memaparkan lengkungan langit waktu solat (celestial arc), corak Islamik & Songket Melayu,
 * kesemua 8 waktu JAKIM termasuk Imsak & Dhuha, serta sorotan bercahaya (glowing reticle)
 * pada waktu solat semasa secara masa nyata.
 */
object NoorSolatWidgetRenderer {
    const val PREFS_NAME = "noor_solat_widget_prefs"
    const val ACTION_REFRESH_WIDGETS = "my.noorsolat.noor_solat.ACTION_REFRESH_WIDGETS"

    private data class SlotMeta(
        val key: String,
        val shortName: String,
        val fullName: String,
        val isDayOrb: Boolean,
    )

    private val allSlots = listOf(
        SlotMeta("imsak", "IMSAK", "Imsak", false),
        SlotMeta("fajr", "SUBUH", "Subuh", false),
        SlotMeta("syuruk", "SYURUK", "Syuruk", true),
        SlotMeta("dhuha", "DHUHA", "Dhuha", true),
        SlotMeta("dhuhr", "ZOHOR", "Zohor", true),
        SlotMeta("asr", "ASAR", "Asar", true),
        SlotMeta("maghrib", "MAGHRIB", "Maghrib", false),
        SlotMeta("isha", "ISYAK", "Isyak", false),
    )

    private data class Palette(
        val bgTop: Int,
        val bgBottom: Int,
        val cardSurface: Int,
        val borderColor: Int,
        val textPrimary: Int,
        val textSecondary: Int,
        val accentGlow: Int,
        val goldAccent: Int,
        val arcBase: Int,
        val patternTint: Int,
        val isInvisible: Boolean,
        val isDarkText: Boolean,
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
            NoorSolatStripWidgetProvider::class.java to WidgetSize.STRIP,
            NoorSolatMiniWidgetProvider::class.java to WidgetSize.MINI,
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
                    val options = manager.getAppWidgetOptions(id)
                    updateSingleWidget(context, manager, id, size, options)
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
            size.ordinal + 300,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

        manager.updateAppWidget(appWidgetId, views)
        scheduleNextTransitionAlarm(context)
    }

    private fun resolvePalette(
        context: Context,
        mode: WidgetThemeMode,
        colorKey: String,
    ): Palette {
        val isNight = (context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
            Configuration.UI_MODE_NIGHT_YES

        val base = when (mode) {
            WidgetThemeMode.DARK -> Palette(
                bgTop = Color.parseColor("#162632"),
                bgBottom = Color.parseColor("#0B141C"),
                cardSurface = Color.parseColor("#243949"),
                borderColor = Color.parseColor("#5538BDF8"),
                textPrimary = Color.parseColor("#F8FAFC"),
                textSecondary = Color.parseColor("#A6BAC9"),
                accentGlow = Color.parseColor("#38E8D6"),
                goldAccent = Color.parseColor("#F5C451"),
                arcBase = Color.parseColor("#55A6BAC9"),
                patternTint = Color.parseColor("#F5C451"),
                isInvisible = false,
                isDarkText = false,
            )

            WidgetThemeMode.LIGHT -> Palette(
                bgTop = Color.parseColor("#F8FBFE"),
                bgBottom = Color.parseColor("#E9F2F8"),
                cardSurface = Color.parseColor("#DCEBF5"),
                borderColor = Color.parseColor("#88D4A017"),
                textPrimary = Color.parseColor("#0F2537"),
                textSecondary = Color.parseColor("#4D6578"),
                accentGlow = Color.parseColor("#0D9488"),
                goldAccent = Color.parseColor("#D49B1A"),
                arcBase = Color.parseColor("#5564748B"),
                patternTint = Color.parseColor("#0B6E53"),
                isInvisible = false,
                isDarkText = true,
            )

            WidgetThemeMode.AMOLED -> Palette(
                bgTop = Color.parseColor("#000000"),
                bgBottom = Color.parseColor("#04080B"),
                cardSurface = Color.parseColor("#121A20"),
                borderColor = Color.parseColor("#6638E8D6"),
                textPrimary = Color.parseColor("#FFFFFF"),
                textSecondary = Color.parseColor("#9DB0BE"),
                accentGlow = Color.parseColor("#38E8D6"),
                goldAccent = Color.parseColor("#FCD34D"),
                arcBase = Color.parseColor("#558FA4B3"),
                patternTint = Color.parseColor("#38E8D6"),
                isInvisible = false,
                isDarkText = false,
            )

            WidgetThemeMode.INVISIBLE -> Palette(
                bgTop = Color.TRANSPARENT,
                bgBottom = Color.TRANSPARENT,
                cardSurface = Color.parseColor("#2BFFFFFF"),
                borderColor = Color.parseColor("#55FFFFFF"),
                textPrimary = Color.parseColor("#FFFFFF"),
                textSecondary = Color.parseColor("#E6F2F8"),
                accentGlow = Color.parseColor("#38F2DF"),
                goldAccent = Color.parseColor("#FFE082"),
                arcBase = Color.parseColor("#88FFFFFF"),
                patternTint = Color.parseColor("#FFFFFF"),
                isInvisible = true,
                isDarkText = false,
            )

            WidgetThemeMode.AUTO -> {
                val bg = ContextCompat.getColor(context, R.color.widget_bg)
                val card = ContextCompat.getColor(context, R.color.widget_card_bg)
                val primaryText = ContextCompat.getColor(context, R.color.widget_text_primary)
                val secondaryText = ContextCompat.getColor(context, R.color.widget_text_secondary)
                val activeAccent = ContextCompat.getColor(context, R.color.widget_active_bg)
                val pattern = ContextCompat.getColor(context, R.color.widget_pattern_tint)
                Palette(
                    bgTop = bg,
                    bgBottom = shiftColor(bg, if (isNight) -8 else -10),
                    cardSurface = card,
                    borderColor = withAlpha(activeAccent, 110),
                    textPrimary = primaryText,
                    textSecondary = secondaryText,
                    accentGlow = activeAccent,
                    goldAccent = Color.parseColor(if (isNight) "#FCD34D" else "#C99312"),
                    arcBase = withAlpha(secondaryText, 95),
                    patternTint = pattern,
                    isInvisible = false,
                    isDarkText = !isNight,
                )
            }
        }

        // Jika pengguna memilih palet warna khusus (bukan 'auto'), sesuaikan warna aksen & kilauan!
        if (colorKey == "auto" || colorKey.isBlank()) return base

        val darkSurface = !base.isDarkText
        val (accent, secondary) = when (colorKey) {
            "emerald" -> (if (darkSurface) "#34D399" else "#059669") to (if (darkSurface) "#FCD34D" else "#D97706")
            "cyan_gold" -> (if (darkSurface) "#38E8D6" else "#0284C7") to (if (darkSurface) "#F5C451" else "#CA8A04")
            "royal_gold" -> (if (darkSurface) "#FBBF24" else "#B45309") to (if (darkSurface) "#FDE68A" else "#D97706")
            "ocean_blue" -> (if (darkSurface) "#38BDF8" else "#0369A1") to (if (darkSurface) "#93C5FD" else "#2563EB")
            "madinah_teal" -> (if (darkSurface) "#2DD4BF" else "#0F766E") to (if (darkSurface) "#99F6E4" else "#0D9488")
            "plum_rose" -> (if (darkSurface) "#C084FC" else "#7E22CE") to (if (darkSurface) "#F9A8D4" else "#BE185D")
            "terracotta" -> (if (darkSurface) "#FB923C" else "#C2410C") to (if (darkSurface) "#FCD34D" else "#B45309")
            else -> return base
        }

        val accentInt = Color.parseColor(accent)
        val secondaryInt = Color.parseColor(secondary)
        return base.copy(
            accentGlow = accentInt,
            goldAccent = secondaryInt,
            borderColor = withAlpha(accentInt, if (base.isInvisible) 95 else 120),
            patternTint = accentInt,
        )
    }

    private fun renderWidgetBitmap(
        context: Context,
        size: WidgetSize,
        options: Bundle?,
    ): Bitmap {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val mode = WidgetThemeMode.fromKey(prefs.getString("widget_theme_mode", "auto"))
        val colorKey = prefs.getString("widget_color_preset", "auto") ?: "auto"
        val palette = resolvePalette(context, mode, colorKey)

        // Saiz kanvas HD mengikut saiz widget (hadkan supaya ringan & selamat di Binder Android)
        val (defaultW, defaultH) = when (size) {
            WidgetSize.STRIP -> 960 to 210
            WidgetSize.MINI -> 520 to 460
            WidgetSize.COMPACT -> 960 to 450
            WidgetSize.MEDIUM -> 960 to 620
            WidgetSize.LARGE -> 960 to 780
        }

        val minWdp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0) ?: 0
        val minHdp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0) ?: 0

        val widthPx: Int
        val heightPx: Int
        if (minWdp > 60 && minHdp > 40) {
            val aspect = minHdp.toFloat() / minWdp.toFloat()
            val targetW = if (size == WidgetSize.MINI) 560 else 960
            widthPx = targetW
            heightPx = (targetW * aspect).roundToInt().coerceIn(190, 960)
        } else {
            widthPx = defaultW
            heightPx = defaultH
        }

        val bitmap = Bitmap.createBitmap(widthPx, heightPx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)

        val nowMs = System.currentTimeMillis()
        val currentKey = resolveCurrentPrayerKey(prefs, nowMs)
        val (nextKey, nextTimeStr, remainingMin) = resolveNextPrayerInfo(prefs, nowMs)

        val zoneLabel = prefs.getString("zone_label", "WLY01 • Kuala Lumpur") ?: "WLY01 • Kuala Lumpur"
        val hijriLabel = prefs.getString("hijri_label", "Takwim JAKIM") ?: "Takwim JAKIM"
        val dateMalay = prefs.getString("date_malay", "") ?: ""
        val qiblaLabel = prefs.getString("qibla_label", "292° BL") ?: "292° BL"
        val fastingLabel = prefs.getString("fasting_summary", "Imsak & Berbuka JAKIM") ?: ""

        // 1. Latar Belakang + Sempadan Bercahaya + Corak Islamik & Melayu Tradisional
        drawWidgetBackground(canvas, widthPx.toFloat(), heightPx.toFloat(), size, palette)

        // 2. Lukis Susun Atur Mengikut Saiz Widget
        when (size) {
            WidgetSize.STRIP -> drawStripLayout(
                canvas, widthPx.toFloat(), heightPx.toFloat(),
                prefs, palette, currentKey, nextKey, nextTimeStr, remainingMin,
            )

            WidgetSize.MINI -> drawMiniLayout(
                canvas, widthPx.toFloat(), heightPx.toFloat(),
                prefs, palette, zoneLabel, hijriLabel, qiblaLabel, currentKey,
            )

            WidgetSize.COMPACT -> drawArcFull8Layout(
                canvas, widthPx.toFloat(), heightPx.toFloat(),
                prefs, palette, zoneLabel, hijriLabel, dateMalay, qiblaLabel,
                fastingLabel, currentKey, nextKey, nextTimeStr, remainingMin,
                showExtraCards = false, showFastingStrip = false,
            )

            WidgetSize.MEDIUM -> drawArcFull8Layout(
                canvas, widthPx.toFloat(), heightPx.toFloat(),
                prefs, palette, zoneLabel, hijriLabel, dateMalay, qiblaLabel,
                fastingLabel, currentKey, nextKey, nextTimeStr, remainingMin,
                showExtraCards = false, showFastingStrip = true,
            )

            WidgetSize.LARGE -> drawArcFull8Layout(
                canvas, widthPx.toFloat(), heightPx.toFloat(),
                prefs, palette, zoneLabel, hijriLabel, dateMalay, qiblaLabel,
                fastingLabel, currentKey, nextKey, nextTimeStr, remainingMin,
                showExtraCards = true, showFastingStrip = true,
            )
        }

        return bitmap
    }

    private fun drawWidgetBackground(
        canvas: Canvas,
        w: Float,
        h: Float,
        size: WidgetSize,
        palette: Palette,
    ) {
        val pad = 8f
        val rect = RectF(pad, pad, w - pad, h - pad)
        val radius = if (size == WidgetSize.STRIP) h * 0.46f else min(w, h) * 0.085f

        if (palette.isInvisible) {
            // Mod Tembus Pandang (Invisible): lutsinar tulen tanpa kotak legap,
            // hanya garisan kaca sangat halus di sekeliling kapsul/bingkai
            val glassFill = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(18, 255, 255, 255)
                style = Paint.Style.FILL
            }
            canvas.drawRoundRect(rect, radius, radius, glassFill)

            val rimPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(72, 255, 255, 255)
                style = Paint.Style.STROKE
                strokeWidth = 2.2f
            }
            canvas.drawRoundRect(rect, radius, radius, rimPaint)
            return
        }

        // Latar kecerunan penuh
        val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, 0f, w, h,
                palette.bgTop,
                palette.bgBottom,
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawRoundRect(rect, radius, radius, bgPaint)

        // Cahaya halus di bahagian atas & bawah bingkai (seperti reka bentuk rujukan)
        val topGlowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                w * 0.5f, pad, w * 0.45f,
                withAlpha(palette.accentGlow, if (palette.isDarkText) 35 else 55),
                Color.TRANSPARENT,
                Shader.TileMode.CLAMP,
            )
        }
        canvas.save()
        val clipPath = Path().apply { addRoundRect(rect, radius, radius, Path.Direction.CW) }
        canvas.clipPath(clipPath)
        canvas.drawRect(rect, topGlowPaint)

        // Corak Islamik (Bintang 8-Bucu Rub el Hizb) & Songket / Pucuk Rebung Melayu halus
        drawIslamicMalayMotif(canvas, rect, palette.patternTint, if (palette.isDarkText) 24 else 28)
        canvas.restore()

        // Garis sempadan kecerunan emas-cyan halus
        val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 2.5f
            shader = LinearGradient(
                0f, 0f, w, h,
                palette.borderColor,
                withAlpha(palette.goldAccent, 110),
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawRoundRect(rect, radius, radius, borderPaint)
    }

    private fun drawIslamicMalayMotif(
        canvas: Canvas,
        rect: RectF,
        tint: Int,
        alpha: Int,
    ) {
        val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = withAlpha(tint, alpha)
            style = Paint.Style.STROKE
            strokeWidth = 1.6f
        }
        val starR = min(rect.width(), rect.height()) * 0.14f
        // Bintang 8-Bucu di 4 sudut
        val corners = listOf(
            rect.left + starR * 0.9f to rect.top + starR * 0.9f,
            rect.right - starR * 0.9f to rect.top + starR * 0.9f,
            rect.left + starR * 0.9f to rect.bottom - starR * 0.9f,
            rect.right - starR * 0.9f to rect.bottom - starR * 0.9f,
        )
        for ((cx, cy) in corners) {
            drawEightPointStar(canvas, cx, cy, starR, strokePaint)
        }

        // Jalur Pucuk Rebung Melayu tradisional di tepi bawah
        val step = 26f
        val rebungH = 11f
        val path = Path()
        var x = rect.left + 36f
        while (x < rect.right - 56f) {
            path.moveTo(x, rect.bottom - 2f)
            path.lineTo(x + step * 0.5f, rect.bottom - rebungH)
            path.lineTo(x + step, rect.bottom - 2f)
            x += step
        }
        canvas.drawPath(path, strokePaint)
    }

    private fun drawEightPointStar(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        r: Float,
        paint: Paint,
    ) {
        val sq1 = Path()
        val sq2 = Path()
        for (i in 0 until 4) {
            val a1 = Math.toRadians((i * 90).toDouble())
            val a2 = Math.toRadians((i * 90 + 45).toDouble())
            val x1 = cx + (r * cos(a1)).toFloat()
            val y1 = cy + (r * sin(a1)).toFloat()
            val x2 = cx + (r * cos(a2)).toFloat()
            val y2 = cy + (r * sin(a2)).toFloat()
            if (i == 0) {
                sq1.moveTo(x1, y1)
                sq2.moveTo(x2, y2)
            } else {
                sq1.lineTo(x1, y1)
                sq2.lineTo(x2, y2)
            }
        }
        sq1.close()
        sq2.close()
        canvas.drawPath(sq1, paint)
        canvas.drawPath(sq2, paint)
    }

    /**
     * Susun atur 4x1 Bar Nipis (seperti MODE TEMBUS PANDANG • 4x1 pada gambar rujukan).
     */
    private fun drawStripLayout(
        canvas: Canvas,
        w: Float,
        h: Float,
        prefs: SharedPreferences,
        palette: Palette,
        currentKey: String,
        nextKey: String,
        nextTimeStr: String,
        remainingMin: Long,
    ) {
        val currentMeta = allSlots.firstOrNull { it.key == currentKey } ?: allSlots[4]
        val currentTime = compactTime(prefs.getString("time_$currentKey", "--:--") ?: "--:--")
        val nextMeta = allSlots.firstOrNull { it.key == nextKey } ?: allSlots[6]

        // Lencana bulan sabit bercahaya di kiri
        val badgeCx = h * 0.52f
        val badgeCy = h * 0.5f
        val badgeR = h * 0.30f
        drawGlowingOrb(canvas, badgeCx, badgeCy, badgeR, isDay = currentMeta.isDayOrb, isActive = true, palette = palette)

        // Bahagian tengah: Tajuk Waktu Semasa + Garis Masa 8 Titik (Imsak..Isyak)
        val midX = badgeCx + badgeR + 22f
        val dividerX = w * 0.62f

        val titlePaint = makeTextPaint(palette.textPrimary, h * 0.175f, bold = true, palette = palette)
        val subPaint = makeTextPaint(palette.textSecondary, h * 0.135f, bold = false, palette = palette)
        val highlightPaint = makeTextPaint(palette.accentGlow, h * 0.175f, bold = true, palette = palette)

        canvas.drawText("SEMASA: ${currentMeta.shortName}", midX, h * 0.35f, highlightPaint)
        canvas.drawText(
            "• $currentTime  |  Seterusnya ${nextMeta.fullName} (${formatRemaining(remainingMin)})",
            midX + highlightPaint.measureText("SEMASA: ${currentMeta.shortName}") + 8f,
            h * 0.35f,
            subPaint,
        )

        // Garis masa 8 titik (Imsak, Subuh, Syuruk, Dhuha, Zohor, Asar, Maghrib, Isyak)
        val lineY = h * 0.67f
        val lineStart = midX + 8f
        val lineEnd = dividerX - 24f
        val linePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = palette.arcBase
            strokeWidth = 3f
            strokeCap = Paint.Cap.ROUND
        }
        canvas.drawLine(lineStart, lineY, lineEnd, lineY, linePaint)

        val step = (lineEnd - lineStart) / (allSlots.size - 1)
        allSlots.forEachIndexed { idx, slot ->
            val ox = lineStart + idx * step
            val isCur = slot.key == currentKey
            val r = if (isCur) h * 0.085f else h * 0.052f
            drawGlowingOrb(canvas, ox, lineY, r, isDay = slot.isDayOrb, isActive = isCur, palette = palette)
            val lblPaint = makeTextPaint(
                if (isCur) palette.accentGlow else palette.textSecondary,
                h * 0.095f,
                bold = isCur,
                palette = palette,
                align = Paint.Align.CENTER,
            )
            canvas.drawText(slot.shortName.take(3), ox, h * 0.89f, lblPaint)
        }

        // Pemisah menegak
        canvas.drawLine(
            dividerX, h * 0.24f, dividerX, h * 0.76f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.arcBase
                strokeWidth = 2f
            },
        )

        // Bahagian kanan: Imsak, Dhuha & Waktu Seterusnya (ringkas & jelas)
        val rightX = dividerX + 20f
        val colW = (w - rightX - 22f) / 3f
        val quickItems = listOf(
            "Imsak" to compactTime(prefs.getString("time_imsak", "--:--") ?: "--:--"),
            "Dhuha" to compactTime(prefs.getString("time_dhuha", "--:--") ?: "--:--"),
            nextMeta.fullName to compactTime(nextTimeStr),
        )
        quickItems.forEachIndexed { i, (lbl, tm) ->
            val cx = rightX + colW * i + colW * 0.5f
            val isMatch = (i == 0 && currentKey == "imsak") || (i == 1 && currentKey == "dhuha")
            val lp = makeTextPaint(
                if (isMatch) palette.accentGlow else palette.textSecondary,
                h * 0.135f,
                bold = true,
                palette = palette,
                align = Paint.Align.CENTER,
            )
            val tp = makeTextPaint(
                if (isMatch) palette.accentGlow else palette.textPrimary,
                h * 0.175f,
                bold = true,
                palette = palette,
                align = Paint.Align.CENTER,
            )
            canvas.drawText(lbl, cx, h * 0.44f, lp)
            canvas.drawText(tm, cx, h * 0.70f, tp)
        }
    }

    /**
     * Susun atur 2x2 Mini (seperti MODE CERAH • 2x2 pada gambar rujukan).
     */
    private fun drawMiniLayout(
        canvas: Canvas,
        w: Float,
        h: Float,
        prefs: SharedPreferences,
        palette: Palette,
        zoneLabel: String,
        hijriLabel: String,
        qiblaLabel: String,
        currentKey: String,
    ) {
        val currentMeta = allSlots.firstOrNull { it.key == currentKey } ?: allSlots[4]
        val currentTime = prefs.getString("time_$currentKey", "--:--") ?: "--:--"

        // Header: Ikon bulan sabit + Tajuk + Pill Waktu Semasa
        drawCrescentIcon(canvas, 44f, 48f, 18f, palette.accentGlow, palette.goldAccent)
        val titleP = makeTextPaint(palette.textPrimary, 24f, bold = true, palette = palette)
        val subP = makeTextPaint(palette.textSecondary, 17f, bold = false, palette = palette)
        canvas.drawText("WAKTU SOLAT", 74f, 48f, titleP)
        canvas.drawText(hijriLabel.substringBefore(" •"), 74f, 72f, subP)

        // Pill zon di kanan atas
        val zoneCode = zoneLabel.substringBefore(" •")
        drawPill(canvas, w - 120f, 26f, w - 24f, 64f, zoneCode, palette, highlight = false)

        // Lengkungan Langit (Arc) dengan 8 titik waktu (termasuk Imsak & Dhuha)
        val arcStartX = 46f
        val arcEndX = w - 46f
        val arcBaseY = h * 0.56f
        val arcPeakY = h * 0.28f
        drawCelestialArcPath(canvas, arcStartX, arcEndX, arcBaseY, arcPeakY, palette)

        allSlots.forEachIndexed { idx, slot ->
            val t = idx.toFloat() / (allSlots.size - 1)
            val (ox, oy) = quadArcPoint(arcStartX, arcEndX, arcBaseY, arcPeakY, t)
            val isCur = slot.key == currentKey
            drawGlowingOrb(
                canvas, ox, oy,
                radius = if (isCur) 21f else 13f,
                isDay = slot.isDayOrb,
                isActive = isCur,
                palette = palette,
            )
        }

        // Nama & masa Waktu Solat Semasa besar di tengah bawah arc
        val activeNameP = makeTextPaint(
            palette.accentGlow,
            26f,
            bold = true,
            palette = palette,
            align = Paint.Align.CENTER,
        )
        val activeTimeP = makeTextPaint(
            palette.textPrimary,
            23f,
            bold = true,
            palette = palette,
            align = Paint.Align.CENTER,
        )
        canvas.drawText("SEMASA • ${currentMeta.shortName}", w * 0.5f, h * 0.67f, activeNameP)
        canvas.drawText(currentTime, w * 0.5f, h * 0.76f, activeTimeP)

        // Baris bawah: Imsak • Dhuha • Kiblat
        val imsakT = compactTime(prefs.getString("time_imsak", "--:--") ?: "--:--")
        val dhuhaT = compactTime(prefs.getString("time_dhuha", "--:--") ?: "--:--")
        val footP = makeTextPaint(
            palette.textSecondary,
            16.5f,
            bold = true,
            palette = palette,
            align = Paint.Align.CENTER,
        )
        canvas.drawText("Imsak $imsakT  •  Dhuha $dhuhaT  •  Kiblat $qiblaLabel", w * 0.5f, h - 26f, footP)
    }

    /**
     * Susun atur Lengkap 4x2 (Kompak), 4x3 (Sederhana), dan 4x4 (Penuh + Puasa)
     * dengan Lengkungan Langit (Celestial Arc) kesemua 8 waktu JAKIM termasuk Imsak & Dhuha,
     * sorotan reticle bercahaya pada waktu solat semasa, dan kad maklumat bawah.
     */
    private fun drawArcFull8Layout(
        canvas: Canvas,
        w: Float,
        h: Float,
        prefs: SharedPreferences,
        palette: Palette,
        zoneLabel: String,
        hijriLabel: String,
        dateMalay: String,
        qiblaLabel: String,
        fastingLabel: String,
        currentKey: String,
        nextKey: String,
        nextTimeStr: String,
        remainingMin: Long,
        showExtraCards: Boolean,
        showFastingStrip: Boolean,
    ) {
        val padX = 32f
        val topY = 34f

        // 1. Header Kiri: Bulan Sabit + WAKTU SOLAT + Zon • Hijri
        drawCrescentIcon(canvas, padX + 20f, topY + 22f, 20f, palette.accentGlow, palette.goldAccent)
        val headerTitleP = makeTextPaint(palette.textPrimary, 26f, bold = true, palette = palette)
        val headerSubP = makeTextPaint(palette.textSecondary, 18.5f, bold = false, palette = palette)
        canvas.drawText("WAKTU SOLAT", padX + 54f, topY + 22f, headerTitleP)
        canvas.drawText("$zoneLabel  •  ${hijriLabel.substringBefore(" •")}", padX + 54f, topY + 48f, headerSubP)

        // 2. Pill Kanan Atas: SETERUSNYA + Baki Minit
        val nextMeta = allSlots.firstOrNull { it.key == nextKey } ?: allSlots[6]
        val pillW = 315f
        val pillRect = RectF(w - padX - pillW, topY - 4f, w - padX, topY + 58f)
        val pillBg = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = if (palette.isInvisible) Color.argb(45, 0, 0, 0) else palette.cardSurface
        }
        canvas.drawRoundRect(pillRect, 16f, 16f, pillBg)
        canvas.drawRoundRect(
            pillRect, 16f, 16f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.borderColor
                style = Paint.Style.STROKE
                strokeWidth = 1.6f
            },
        )
        val pillTopP = makeTextPaint(palette.textPrimary, 17.5f, bold = true, palette = palette, align = Paint.Align.RIGHT)
        val pillBotP = makeTextPaint(palette.accentGlow, 15.5f, bold = true, palette = palette, align = Paint.Align.RIGHT)
        canvas.drawText("SETERUSNYA: ${nextMeta.shortName} • $nextTimeStr", pillRect.right - 14f, pillRect.top + 25f, pillTopP)
        canvas.drawText("(${formatRemaining(remainingMin)})", pillRect.right - 14f, pillRect.top + 48f, pillBotP)

        // 3. Lengkungan Langit (Celestial Arc) untuk SEMUA 8 WAKTU (Imsak..Isyak)
        val arcBaseY = when {
            showExtraCards -> h * 0.44f
            showFastingStrip -> h * 0.56f
            else -> h * 0.60f
        }
        val arcPeakY = when {
            showExtraCards -> h * 0.21f
            showFastingStrip -> h * 0.26f
            else -> h * 0.30f
        }
        val arcStartX = padX + 46f
        val arcEndX = w - padX - 46f

        drawCelestialArcPath(canvas, arcStartX, arcEndX, arcBaseY, arcPeakY, palette)

        allSlots.forEachIndexed { idx, slot ->
            val t = idx.toFloat() / (allSlots.size - 1)
            val (ox, oy) = quadArcPoint(arcStartX, arcEndX, arcBaseY, arcPeakY, t)
            val isCur = slot.key == currentKey

            val orbR = if (isCur) 25f else 17f
            drawGlowingOrb(canvas, ox, oy, orbR, isDay = slot.isDayOrb, isActive = isCur, palette = palette)

            val rawTime = prefs.getString("time_${slot.key}", "--:--") ?: "--:--"
            val shortTime = compactTime(rawTime)

            val nameP = makeTextPaint(
                if (isCur) palette.accentGlow else palette.textSecondary,
                if (isCur) 17.5f else 15.5f,
                bold = true,
                palette = palette,
                align = Paint.Align.CENTER,
            )
            val timeP = makeTextPaint(
                if (isCur) palette.textPrimary else palette.textPrimary,
                if (isCur) 20.5f else 18f,
                bold = isCur,
                palette = palette,
                align = Paint.Align.CENTER,
            )

            val textOffsetY = oy + orbR + (if (isCur) 24f else 22f)
            canvas.drawText(slot.shortName, ox, textOffsetY, nameP)
            canvas.drawText(shortTime, ox, textOffsetY + 23f, timeP)

            if (isCur) {
                val badgeP = makeTextPaint(
                    palette.goldAccent,
                    12.5f,
                    bold = true,
                    palette = palette,
                    align = Paint.Align.CENTER,
                )
                canvas.drawText("● SEMASA", ox, textOffsetY + 41f, badgeP)
            }
        }

        // 4. Jalur Puasa (4x3 & 4x4)
        if (showFastingStrip) {
            val stripTop = if (showExtraCards) h * 0.62f else h * 0.78f
            val stripBottom = stripTop + 56f
            val stripRect = RectF(padX, stripTop, w - padX, stripBottom)
            val stripBg = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = if (palette.isInvisible) {
                    Color.argb(45, 0, 0, 0)
                } else {
                    withAlpha(palette.goldAccent, if (palette.isDarkText) 35 else 28)
                }
            }
            canvas.drawRoundRect(stripRect, 14f, 14f, stripBg)
            canvas.drawRoundRect(
                stripRect, 14f, 14f,
                Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = withAlpha(palette.goldAccent, 110)
                    style = Paint.Style.STROKE
                    strokeWidth = 1.4f
                },
            )
            val fastP = makeTextPaint(
                if (palette.isDarkText) palette.textPrimary else palette.goldAccent,
                18f,
                bold = true,
                palette = palette,
                align = Paint.Align.CENTER,
            )
            canvas.drawText(fastingLabel, w * 0.5f, stripTop + 35f, fastP)
        }

        // 5. Kad Info 2x2 Bawah (4x4 AMOLED / Penuh — seperti gambar rujukan!)
        if (showExtraCards) {
            val currentMeta = allSlots.firstOrNull { it.key == currentKey } ?: allSlots[4]
            val currentTime = prefs.getString("time_$currentKey", "--:--") ?: "--:--"
            val gridTop = h * 0.725f
            val cardH = 74f
            val gap = 14f
            val halfW = (w - padX * 2 - gap) / 2f

            drawInfoTile(
                canvas, RectF(padX, gridTop, padX + halfW, gridTop + cardH),
                "KIBLAT", qiblaLabel, palette,
            )
            drawInfoTile(
                canvas, RectF(padX + halfW + gap, gridTop, w - padX, gridTop + cardH),
                "TARIKH", if (dateMalay.isNotEmpty()) dateMalay else hijriLabel.substringBefore(" •"), palette,
            )
            drawInfoTile(
                canvas, RectF(padX, gridTop + cardH + gap, padX + halfW, gridTop + cardH * 2 + gap),
                "WAKTU SEMASA", "${currentMeta.fullName} • $currentTime", palette, highlightValue = true,
            )
            drawInfoTile(
                canvas, RectF(padX + halfW + gap, gridTop + cardH + gap, w - padX, gridTop + cardH * 2 + gap),
                "SETERUSNYA", "${nextMeta.fullName} • $nextTimeStr", palette,
            )
        } else {
            // Baris footer ringkas (4x2 & 4x3)
            val footY = h - 24f
            if (!showFastingStrip) {
                canvas.drawLine(
                    padX, footY - 34f, w - padX, footY - 34f,
                    Paint(Paint.ANTI_ALIAS_FLAG).apply {
                        color = withAlpha(palette.textSecondary, 60)
                        strokeWidth = 1.2f
                    },
                )
            }
            val leftFootP = makeTextPaint(palette.textSecondary, 16.5f, bold = true, palette = palette)
            val rightFootP = makeTextPaint(palette.textSecondary, 16.5f, bold = true, palette = palette, align = Paint.Align.RIGHT)
            val currentMeta = allSlots.firstOrNull { it.key == currentKey } ?: allSlots[4]
            canvas.drawText("KIBLAT: $qiblaLabel", padX, footY, leftFootP)
            val rightText = if (dateMalay.isNotEmpty()) {
                "$dateMalay  •  Semasa: ${currentMeta.fullName}"
            } else {
                "Semasa: ${currentMeta.fullName}  •  MySolat JAKIM"
            }
            canvas.drawText(rightText, w - padX, footY, rightFootP)
        }
    }

    private fun drawInfoTile(
        canvas: Canvas,
        rect: RectF,
        title: String,
        value: String,
        palette: Palette,
        highlightValue: Boolean = false,
    ) {
        val bg = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = if (palette.isInvisible) Color.argb(46, 0, 0, 0) else palette.cardSurface
        }
        canvas.drawRoundRect(rect, 14f, 14f, bg)
        canvas.drawRoundRect(
            rect, 14f, 14f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = if (highlightValue) withAlpha(palette.accentGlow, 140) else palette.borderColor
                style = Paint.Style.STROKE
                strokeWidth = 1.5f
            },
        )
        val tp = makeTextPaint(palette.textSecondary, 14f, bold = true, palette = palette)
        val vp = makeTextPaint(
            if (highlightValue) palette.accentGlow else palette.textPrimary,
            19.5f,
            bold = true,
            palette = palette,
        )
        canvas.drawText(title, rect.left + 16f, rect.top + 26f, tp)
        canvas.drawText(value, rect.left + 16f, rect.top + 54f, vp)
    }

    private fun drawCelestialArcPath(
        canvas: Canvas,
        startX: Float,
        endX: Float,
        baseY: Float,
        peakY: Float,
        palette: Palette,
    ) {
        val ctrlX = (startX + endX) / 2f
        val ctrlY = peakY * 2f - baseY
        val arcPath = Path().apply {
            moveTo(startX, baseY)
            quadTo(ctrlX, ctrlY, endX, baseY)
        }
        val arcPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 4f
            strokeCap = Paint.Cap.ROUND
            shader = LinearGradient(
                startX, baseY, endX, baseY,
                intArrayOf(
                    withAlpha(palette.arcBase, 90),
                    palette.goldAccent,
                    palette.accentGlow,
                    withAlpha(palette.arcBase, 90),
                ),
                floatArrayOf(0f, 0.42f, 0.72f, 1f),
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawPath(arcPath, arcPaint)
    }

    private fun quadArcPoint(
        startX: Float,
        endX: Float,
        baseY: Float,
        peakY: Float,
        t: Float,
    ): Pair<Float, Float> {
        val ctrlX = (startX + endX) / 2f
        val ctrlY = peakY * 2f - baseY
        val u = 1f - t
        val x = u * u * startX + 2f * u * t * ctrlX + t * t * endX
        val y = u * u * baseY + 2f * u * t * ctrlY + t * t * baseY
        return x to y
    }

    /**
     * Melukis orb bulan/matahari pada lengkungan langit; apabila [isActive] == true,
     * melukis cahaya halo bercahaya + cincin reticle sasaran (crosshair) seperti gambar rujukan!
     */
    private fun drawGlowingOrb(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        radius: Float,
        isDay: Boolean,
        isActive: Boolean,
        palette: Palette,
    ) {
        if (isActive) {
            // Halo bercahaya cyan-emas di belakang waktu solat semasa
            val haloPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = RadialGradient(
                    cx, cy, radius * 2.15f,
                    intArrayOf(
                        withAlpha(palette.accentGlow, 175),
                        withAlpha(palette.goldAccent, 70),
                        Color.TRANSPARENT,
                    ),
                    floatArrayOf(0f, 0.55f, 1f),
                    Shader.TileMode.CLAMP,
                )
            }
            canvas.drawCircle(cx, cy, radius * 2.15f, haloPaint)

            // Cincin reticle + 4 tanda sasaran (N/E/S/W)
            val reticlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = palette.accentGlow
                style = Paint.Style.STROKE
                strokeWidth = 3f
            }
            val rRing = radius * 1.28f
            canvas.drawCircle(cx, cy, rRing, reticlePaint)
            val tick = radius * 0.36f
            canvas.drawLine(cx, cy - rRing - tick, cx, cy - rRing + tick * 0.4f, reticlePaint)
            canvas.drawLine(cx, cy + rRing - tick * 0.4f, cx, cy + rRing + tick, reticlePaint)
            canvas.drawLine(cx - rRing - tick, cy, cx - rRing + tick * 0.4f, cy, reticlePaint)
            canvas.drawLine(cx + rRing - tick * 0.4f, cy, cx + rRing + tick, cy, reticlePaint)
        }

        // Badan bulatan orb
        val orbFill = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                cx - radius * 0.25f, cy - radius * 0.25f, radius * 1.3f,
                if (isActive) {
                    Color.parseColor("#1D3B47")
                } else if (isDay) {
                    withAlpha(palette.goldAccent, if (palette.isDarkText) 75 else 55)
                } else {
                    if (palette.isDarkText) Color.parseColor("#DCE6EE") else Color.parseColor("#1C2C38")
                },
                if (palette.isDarkText && !isActive) Color.parseColor("#B8C9D8") else Color.parseColor("#0D1821"),
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawCircle(cx, cy, radius, orbFill)

        val orbStroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = when {
                isActive -> palette.goldAccent
                isDay -> withAlpha(palette.goldAccent, 180)
                else -> withAlpha(palette.textSecondary, 140)
            }
            style = Paint.Style.STROKE
            strokeWidth = if (isActive) 2.6f else 1.7f
        }
        canvas.drawCircle(cx, cy, radius, orbStroke)

        // Simbol dalam orb (bulan sabit emas / cahaya matahari)
        val innerColor = when {
            isActive -> palette.goldAccent
            isDay -> palette.goldAccent
            else -> palette.textSecondary
        }
        drawCrescentIcon(canvas, cx, cy, radius * 0.56f, innerColor, palette.goldAccent)
    }

    private fun drawCrescentIcon(
        canvas: Canvas,
        cx: Float,
        cy: Float,
        r: Float,
        color: Int,
        starColor: Int,
    ) {
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = color
            style = Paint.Style.FILL
        }
        val path = Path().apply {
            val outer = RectF(cx - r, cy - r, cx + r, cy + r)
            addArc(outer, 40f, 280f)
            val inner = RectF(cx - r * 0.35f, cy - r * 0.85f, cx + r * 1.15f, cy + r * 0.85f)
            arcTo(inner, 290f, -220f, false)
            close()
        }
        canvas.drawPath(path, paint)

        // Bintang kecil di sisi bulan sabit
        val starPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = starColor
            style = Paint.Style.FILL
        }
        canvas.drawCircle(cx + r * 0.45f, cy - r * 0.38f, max(2f, r * 0.16f), starPaint)
    }

    private fun drawPill(
        canvas: Canvas,
        left: Float,
        top: Float,
        right: Float,
        bottom: Float,
        text: String,
        palette: Palette,
        highlight: Boolean,
    ) {
        val rect = RectF(left, top, right, bottom)
        val r = (bottom - top) / 2f
        val bg = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = if (highlight) palette.accentGlow else palette.cardSurface
        }
        canvas.drawRoundRect(rect, r, r, bg)
        val tp = makeTextPaint(
            palette.textPrimary,
            16f,
            bold = true,
            palette = palette,
            align = Paint.Align.CENTER,
        )
        canvas.drawText(text, rect.centerX(), rect.centerY() + 6f, tp)
    }

    private fun makeTextPaint(
        color: Int,
        sizePx: Float,
        bold: Boolean,
        palette: Palette,
        align: Paint.Align = Paint.Align.LEFT,
    ): Paint {
        return Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = color
            textSize = sizePx
            textAlign = align
            typeface = if (bold) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
            if (palette.isInvisible) {
                setShadowLayer(4f, 0f, 1.5f, Color.argb(190, 0, 0, 0))
            }
        }
    }

    private fun compactTime(raw: String): String {
        return raw.replace(" AM", "").replace(" PM", "").trim()
    }

    private fun formatRemaining(minutes: Long): String {
        if (minutes <= 0) return "Sebentar lagi"
        val h = minutes / 60
        val m = minutes % 60
        return if (h > 0) "Lagi ${h}j ${m}m" else "Lagi $m min"
    }

    private fun withAlpha(color: Int, alpha: Int): Int {
        return Color.argb(alpha.coerceIn(0, 255), Color.red(color), Color.green(color), Color.blue(color))
    }

    private fun shiftColor(color: Int, delta: Int): Int {
        return Color.argb(
            Color.alpha(color),
            (Color.red(color) + delta).coerceIn(0, 255),
            (Color.green(color) + delta).coerceIn(0, 255),
            (Color.blue(color) + delta).coerceIn(0, 255),
        )
    }

    private fun resolveCurrentPrayerKey(prefs: SharedPreferences, nowMs: Long): String {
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

    private fun resolveNextPrayerInfo(
        prefs: SharedPreferences,
        nowMs: Long,
    ): Triple<String, String, Long> {
        for (slot in allSlots) {
            val ms = prefs.getLong("ms_${slot.key}", 0L)
            if (ms > nowMs) {
                val formatted = prefs.getString("time_${slot.key}", "--:--") ?: "--:--"
                val remMin = max(1L, (ms - nowMs) / 60_000L)
                return Triple(slot.key, formatted, remMin)
            }
        }
        val imsakStr = prefs.getString("time_imsak", "--:--") ?: "--:--"
        val imsakMs = prefs.getLong("ms_imsak", 0L)
        val remMin = if (imsakMs > 0L) {
            val tomorrowImsak = imsakMs + 24 * 60 * 60 * 1000L
            max(1L, (tomorrowImsak - nowMs) / 60_000L)
        } else {
            60L
        }
        return Triple("imsak", imsakStr, remMin)
    }

    private fun scheduleNextTransitionAlarm(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val nowMs = System.currentTimeMillis()

        var nextTriggerMs: Long? = null
        for (slot in allSlots) {
            val ms = prefs.getLong("ms_${slot.key}", 0L)
            if (ms > nowMs + 1000L) {
                nextTriggerMs = ms + 1500L
                break
            }
        }
        // Kemas kini setiap 15 minit atau tepat pada pertukaran waktu solat (yang mana lebih awal)
        val fifteenMin = nowMs + 15 * 60 * 1000L
        val triggerAt = if (nextTriggerMs != null) min(nextTriggerMs, fifteenMin) else fifteenMin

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
