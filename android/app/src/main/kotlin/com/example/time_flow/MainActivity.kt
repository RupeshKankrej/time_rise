package com.example.time_flow

import android.os.Build
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "time_flow/system")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "keepAwake" -> {
                        val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                        if (call.arguments == true) window.addFlags(flag) else window.clearFlags(flag)
                        result.success(null)
                    }
                    // The wallpaper colour, on Android 12 and later.
                    "accent" -> result.success(
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S)
                            getColor(android.R.color.system_accent1_500)
                        else null
                    )
                    "rotation" -> result.success(
                        @Suppress("DEPRECATION") windowManager.defaultDisplay.rotation
                    )
                    else -> result.notImplemented()
                }
            }
    }
}
