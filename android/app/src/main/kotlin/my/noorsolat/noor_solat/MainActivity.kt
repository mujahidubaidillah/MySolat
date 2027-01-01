package my.noorsolat.noor_solat

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val WIDGET_CHANNEL = "my.noorsolat/home_widget"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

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

                "isPinWidgetSupported" -> {
                    val supported = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        AppWidgetManager.getInstance(applicationContext).isRequestPinAppWidgetSupported
                    } else {
                        false
                    }
                    result.success(supported)
                }

                "requestPinWidget" -> {
                    val size = call.argument<String>("size") ?: "medium"
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val manager = AppWidgetManager.getInstance(applicationContext)
                        if (manager.isRequestPinAppWidgetSupported) {
                            val providerClass = when (size) {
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
    }
}
