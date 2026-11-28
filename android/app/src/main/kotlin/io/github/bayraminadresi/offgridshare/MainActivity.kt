package io.github.bayraminadresi.offgridshare

import android.content.Context
import android.content.Intent
import android.location.LocationManager
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private lateinit var hotspot: HotspotHelper

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        hotspot = HotspotHelper(this) { event -> channel?.invokeMethod(event, null) }
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "offgrid_share/native")
        ch.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "deviceModel" -> result.success(Build.MODEL)
                    "sdkInt" -> result.success(Build.VERSION.SDK_INT)
                    "isLocationEnabled" -> {
                        val lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
                        result.success(lm.isLocationEnabled)
                    }
                    "openLocationSettings" -> {
                        startActivity(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS))
                        result.success(null)
                    }
                    "startHotspot" -> hotspot.startHotspot(result)
                    "stopHotspot" -> {
                        hotspot.stopHotspot()
                        result.success(null)
                    }
                    "joinNetwork" -> hotspot.joinNetwork(
                        call.argument<String>("ssid") ?: "",
                        call.argument<String>("password") ?: "",
                        call.argument<Int>("security") ?: 1,
                        result,
                    )
                    "leaveNetwork" -> {
                        hotspot.leaveNetwork()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("native", e.message, null)
            }
        }
        channel = ch
    }

    override fun onDestroy() {
        if (::hotspot.isInitialized) {
            hotspot.stopHotspot()
            hotspot.leaveNetwork()
        }
        super.onDestroy()
    }
}
