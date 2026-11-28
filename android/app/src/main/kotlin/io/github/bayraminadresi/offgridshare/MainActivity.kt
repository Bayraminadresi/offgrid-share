package io.github.bayraminadresi.offgridshare

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private lateinit var hotspot: HotspotHelper
    private lateinit var files: FileHelper
    private var pendingPick: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        files = FileHelper(this)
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
                    "pickFiles" -> pickFiles(call.argument<Boolean>("media") ?: false, result)
                    "openRead" -> result.success(files.openRead(Uri.parse(call.argument<String>("uri"))))
                    "closeFd" -> {
                        files.closeFd(call.argument<Int>("fd") ?: -1)
                        result.success(null)
                    }
                    "createDownload" -> result.success(files.createDownload(call.argument<String>("name") ?: "file"))
                    "finishDownload" -> result.success(
                        files.finishDownload(Uri.parse(call.argument<String>("uri")), call.argument<Int>("fd") ?: -1)
                    )
                    "deleteDownload" -> {
                        files.deleteDownload(Uri.parse(call.argument<String>("uri")), call.argument<Int>("fd") ?: -1)
                        result.success(null)
                    }
                    "startKeepAlive" -> {
                        TransferService.start(
                            this,
                            call.argument<String>("title") ?: "",
                            call.argument<String>("text") ?: "",
                            call.argument<String>("channel") ?: "",
                        )
                        result.success(null)
                    }
                    "updateKeepAlive" -> {
                        TransferService.instance?.update(
                            call.argument<String>("text") ?: "",
                            call.argument<Int>("percent") ?: 0,
                        )
                        result.success(null)
                    }
                    "stopKeepAlive" -> {
                        TransferService.stop(this)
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

    private fun pickFiles(media: Boolean, result: MethodChannel.Result) {
        pendingPick?.success(emptyList<Any>())
        pendingPick = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
            type = "*/*"
            if (media) putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/*", "video/*"))
        }
        @Suppress("DEPRECATION")
        startActivityForResult(intent, PICK_REQUEST)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == PICK_REQUEST) {
            val result = pendingPick ?: return
            pendingPick = null
            val uris = mutableListOf<Uri>()
            if (resultCode == Activity.RESULT_OK && data != null) {
                val clip = data.clipData
                if (clip != null) {
                    for (i in 0 until clip.itemCount) uris.add(clip.getItemAt(i).uri)
                } else {
                    data.data?.let { uris.add(it) }
                }
            }
            result.success(uris.mapNotNull { u -> try { files.info(u) } catch (_: Exception) { null } })
        }
    }

    override fun onDestroy() {
        if (::hotspot.isInitialized) {
            hotspot.stopHotspot()
            hotspot.leaveNetwork()
        }
        super.onDestroy()
    }

    companion object {
        private const val PICK_REQUEST = 5101
    }
}
