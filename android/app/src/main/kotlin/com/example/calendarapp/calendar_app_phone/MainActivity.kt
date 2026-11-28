package com.example.calendarapp.calendar_app_phone

import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Adds a small channel that asks for Android's "Nearby devices" (local network) permission. */
class MainActivity : FlutterActivity() {
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "calendar_app/permissions")
            .setMethodCallHandler { call, result ->
                if (call.method != "requestLocalNetwork") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val needed = when {
                    Build.VERSION.SDK_INT >= 37 -> listOf("android.permission.ACCESS_LOCAL_NETWORK")
                    Build.VERSION.SDK_INT == 36 -> listOf("android.permission.NEARBY_WIFI_DEVICES")
                    else -> emptyList()
                }
                val missing = needed.filter {
                    checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED
                }
                when {
                    missing.isEmpty() -> result.success(true)
                    pendingResult != null -> result.success(false)
                    else -> {
                        pendingResult = result
                        requestPermissions(missing.toTypedArray(), REQUEST_CODE)
                    }
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_CODE) {
            pendingResult?.success(grantResults.all { it == PackageManager.PERMISSION_GRANTED })
            pendingResult = null
        }
    }

    companion object {
        private const val REQUEST_CODE = 4711
    }
}
