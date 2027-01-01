package my.noorsolat.noor_solat

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.media.AudioManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.roundToInt

class MainActivity : FlutterActivity() {
    companion object {
        private const val WIDGET_CHANNEL = "my.noorsolat/home_widget"
        private const val AUDIO_CHANNEL = "my.noorsolat/audio_control"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // 1. Saluran Widget Skrin Utama (Material You Multi-Saiz)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            WIDGET_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWidgetData" -> {
                    @Suppress("UNCHECKED_CAST")
                    val args = call.arguments as? Map<String, Any?>
                    if (args != null) {
                        NoorSolatWidgetRenderer.saveWidgetData(applicationContext, args)
                        result.success(true)
                    } else {
                        result.error("INVALID_ARGS", "Data widget tidak sah", null)
                    }
                }

                "setWidgetStyle" -> {
                    val mode = call.argument<String>("mode") ?: "auto"
                    val colorPreset = call.argument<String>("colorPreset") ?: "auto"
                    NoorSolatWidgetRenderer.setWidgetStyle(applicationContext, mode, colorPreset)
                    result.success(true)
                }

                "isPinWidgetSupported" -> {
                    val supported = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        AppWidgetManager.getInstance(applicationContext).isRequestPinAppWidgetSupported
                    } else {
                        false
                    }
                    result.success(supported)
                }

                "requestPinWidget" -> {
                    val size = call.argument<String>("size") ?: "compact"
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val manager = AppWidgetManager.getInstance(applicationContext)
                        if (manager.isRequestPinAppWidgetSupported) {
                            val providerClass = when (size) {
                                "strip" -> NoorSolatStripWidgetProvider::class.java
                                "mini" -> NoorSolatMiniWidgetProvider::class.java
                                "compact" -> NoorSolatCompactWidgetProvider::class.java
                                "large" -> NoorSolatLargeWidgetProvider::class.java
                                else -> NoorSolatMediumWidgetProvider::class.java
                            }
                            val provider = ComponentName(applicationContext, providerClass)
                            val requested = manager.requestPinAppWidget(provider, null, null)
                            result.success(requested)
                        } else {
                            result.success(false)
                        }
                    } else {
                        result.success(false)
                    }
                }

                else -> result.notImplemented()
            }
        }

        // 2. Saluran Kawalan Volume Azan, Volume Notifikasi & Mod Telefon (Silent/Vibrate)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            AUDIO_CHANNEL,
        ).setMethodCallHandler { call, result ->
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            if (audioManager == null) {
                result.success(null)
                return@setMethodCallHandler
            }

            when (call.method) {
                "getAudioState" -> {
                    val ringerStr = when (audioManager.ringerMode) {
                        AudioManager.RINGER_MODE_SILENT -> "silent"
                        AudioManager.RINGER_MODE_VIBRATE -> "vibrate"
                        else -> "normal"
                    }
                    val notifMax = audioManager.getStreamMaxVolume(AudioManager.STREAM_NOTIFICATION).coerceAtLeast(1)
                    val notifCur = audioManager.getStreamVolume(AudioManager.STREAM_NOTIFICATION)
                    val alarmMax = audioManager.getStreamMaxVolume(AudioManager.STREAM_ALARM).coerceAtLeast(1)
                    val alarmCur = audioManager.getStreamVolume(AudioManager.STREAM_ALARM)
                    val mediaMax = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
                    val mediaCur = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)

                    result.success(
                        mapOf(
                            "ringerMode" to ringerStr,
                            "notificationVolume" to (notifCur.toDouble() / notifMax.toDouble()),
                            "alarmVolume" to (alarmCur.toDouble() / alarmMax.toDouble()),
                            "mediaVolume" to (mediaCur.toDouble() / mediaMax.toDouble()),
                        ),
                    )
                }

                "setNotificationVolume" -> {
                    val level = (call.argument<Double>("volume") ?: 0.75).coerceIn(0.0, 1.0)
                    val ringerMode = audioManager.ringerMode
                    // Jangan ubah aliran bunyi jika telefon dalam mod Silent/Vibrate
                    if (ringerMode == AudioManager.RINGER_MODE_NORMAL) {
                        try {
                            val max = audioManager.getStreamMaxVolume(AudioManager.STREAM_NOTIFICATION)
                            val target = (level * max).roundToInt().coerceIn(0, max)
                            audioManager.setStreamVolume(AudioManager.STREAM_NOTIFICATION, target, 0)
                        } catch (_: SecurityException) {
                            // Diabaikan jika mod Jangan Ganggu (DND) menyekat perubahan volume sistem
                        }
                    }
                    result.success(true)
                }

                "setAzanVolume" -> {
                    val level = (call.argument<Double>("volume") ?: 0.85).coerceIn(0.0, 1.0)
                    val respectSilent = call.argument<Boolean>("respectSilentMode") ?: true
                    val ringerMode = audioManager.ringerMode
                    try {
                        if (!respectSilent) {
                            val max = audioManager.getStreamMaxVolume(AudioManager.STREAM_ALARM)
                            val target = (level * max).roundToInt().coerceIn(0, max)
                            audioManager.setStreamVolume(AudioManager.STREAM_ALARM, target, 0)
                        } else if (ringerMode == AudioManager.RINGER_MODE_NORMAL) {
                            val max = audioManager.getStreamMaxVolume(AudioManager.STREAM_NOTIFICATION)
                            val target = (level * max).roundToInt().coerceIn(0, max)
                            audioManager.setStreamVolume(AudioManager.STREAM_NOTIFICATION, target, 0)
                        }
                    } catch (_: SecurityException) {
                        // Diabaikan jika mod DND aktif
                    }
                    result.success(true)
                }

                "vibrateOnce" -> {
                    triggerVibration()
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun triggerVibration() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                vm?.defaultVibrator?.vibrate(
                    VibrationEffect.createOneShot(320L, VibrationEffect.DEFAULT_AMPLITUDE),
                )
            } else {
                @Suppress("DEPRECATION")
                val v = getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    v?.vibrate(
                        VibrationEffect.createOneShot(320L, VibrationEffect.DEFAULT_AMPLITUDE),
                    )
                } else {
                    @Suppress("DEPRECATION")
                    v?.vibrate(320L)
                }
            }
        } catch (_: Exception) {
            // Abaikan jika peranti tidak mempunyai motor getar
        }
    }
}
