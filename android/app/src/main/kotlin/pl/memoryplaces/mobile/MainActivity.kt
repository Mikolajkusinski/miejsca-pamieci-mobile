package pl.memoryplaces.mobile

import android.Manifest
import android.content.Context
import android.content.res.Configuration
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "memo_places/language")
            .setMethodCallHandler { call, result ->
                if (call.method == "set") {
                    setLanguage(call.arguments as String)
                    // A map created after this call already uses the language.
                    result.success(false)
                } else {
                    result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "memo_places/notifications")
            .setMethodCallHandler { call, result ->
                if (call.method == "request") {
                    // Recording works without it; only its notification stays hidden.
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 0)
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    /** Google Maps labels follow the process locale, not the Flutter one. */
    private fun setLanguage(code: String) {
        val locale = Locale.forLanguageTag(code)
        Locale.setDefault(locale)
        for (context in listOf<Context>(this, applicationContext)) {
            val configuration = Configuration(context.resources.configuration)
            configuration.setLocale(locale)
            @Suppress("DEPRECATION")
            context.resources.updateConfiguration(configuration, context.resources.displayMetrics)
        }
    }
}
