package io.github.bayraminadresi.offgridshare

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import com.journeyapps.barcodescanner.ScanIntentResult
import com.journeyapps.barcodescanner.ScanOptions
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private lateinit var hotspot: HotspotHelper
    private lateinit var files: FileHelper
    private var pendingPick: MethodChannel.Result? = null
    private var pendingScan: MethodChannel.Result? = null
    private var launchShared: List<Map<String, Any>> = emptyList()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        files = FileHelper(this)
        hotspot = HotspotHelper(this) { event -> channel?.invokeMethod(event, null) }
        launchShared = sharedFrom(intent)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "offgrid_share/native")
        ch.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "deviceModel" -> result.success(Build.MODEL)
                    "sdkInt" -> result.success(Build.VERSION.SDK_INT)
                    "apkPath" -> result.success(applicationInfo.sourceDir)
                    "appIcon" -> {
                        // The launcher icon as PNG, so the first-run tour shows exactly the home screen icon.
                        val size = call.argument<Int>("size") ?: 432
                        val icon = packageManager.getApplicationIcon(packageName)
                        val bmp = android.graphics.Bitmap.createBitmap(size, size, android.graphics.Bitmap.Config.ARGB_8888)
                        val canvas = android.graphics.Canvas(bmp)
                        icon.setBounds(0, 0, size, size)
                        icon.draw(canvas)
                        val out = java.io.ByteArrayOutputStream()
                        bmp.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, out)
                        result.success(out.toByteArray())
                    }
                    "openUrl" -> {
                        val ok = try {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(call.argument<String>("url"))))
                            true
                        } catch (_: Exception) {
                            false
                        }
                        result.success(ok)
                    }
                    "isLocationEnabled" -> {
                        val lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
                        result.success(lm.isLocationEnabled)
                    }
                    "isWifiEnabled" -> {
                        val wm = applicationContext.getSystemService(Context.WIFI_SERVICE) as android.net.wifi.WifiManager
                        result.success(wm.isWifiEnabled)
                    }
                    "openWifiPanel" -> {
                        // Apps cannot switch Wi-Fi on since Android 10; the panel lets the user do it in place.
                        try {
                            startActivity(Intent(Settings.Panel.ACTION_WIFI))
                        } catch (_: Exception) {
                            startActivity(Intent(Settings.ACTION_WIFI_SETTINGS))
                        }
                        result.success(null)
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
                    "readDigest" -> result.success(files.readDigest(call.argument<Int>("fd") ?: -1))
                    "closeDownload" -> result.success(files.closeDownload(call.argument<Int>("fd") ?: -1))
                    "wifiLink" -> result.success(hotspot.wifiLink())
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
                    "openUri" -> result.success(openUri(Uri.parse(call.argument<String>("uri"))))
                    "takeSharedFiles" -> {
                        result.success(launchShared)
                        launchShared = emptyList()
                    }
                    "scanQr" -> {
                        pendingScan?.success(null)
                        pendingScan = result
                        val options = ScanOptions()
                            .setDesiredBarcodeFormats(ScanOptions.QR_CODE)
                            .setPrompt(call.argument<String>("prompt") ?: "")
                            .setBeepEnabled(false)
                            .setOrientationLocked(false)
                        @Suppress("DEPRECATION")
                        startActivityForResult(options.createScanIntent(this), SCAN_REQUEST)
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

    /** Opens a sent or received file; false if it no longer exists or nothing can open it. */
    private fun openUri(uri: Uri): Boolean {
        val exists = try {
            contentResolver.query(uri, null, null, null, null)?.use { it.moveToFirst() } ?: false
        } catch (_: Exception) {
            false
        }
        if (!exists) return false
        val view = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, contentResolver.getType(uri) ?: "*/*")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        return try {
            startActivity(Intent.createChooser(view, null))
            true
        } catch (_: Exception) {
            false
        }
    }

    /** {uri, name, size} for each file in a SEND / SEND_MULTIPLE intent. */
    private fun sharedFrom(intent: Intent?): List<Map<String, Any>> {
        if (intent == null) return emptyList()
        val uris = mutableListOf<Uri>()
        when (intent.action) {
            Intent.ACTION_SEND -> {
                @Suppress("DEPRECATION")
                (intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM))?.let { uris.add(it) }
            }
            Intent.ACTION_SEND_MULTIPLE -> {
                @Suppress("DEPRECATION")
                intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)?.let { uris.addAll(it) }
            }
            else -> return emptyList()
        }
        return uris.mapNotNull { u -> try { files.info(u) } catch (_: Exception) { null } }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val shared = sharedFrom(intent)
        if (shared.isNotEmpty()) channel?.invokeMethod("sharedFiles", shared)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == SCAN_REQUEST) {
            val scan = pendingScan ?: return
            pendingScan = null
            scan.success(ScanIntentResult.parseActivityResult(resultCode, data).contents)
            return
        }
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
            for (u in uris) {
                // Keeps read access after a restart, so a sent file can be opened from history.
                try {
                    contentResolver.takePersistableUriPermission(u, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                } catch (_: Exception) {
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
        private const val SCAN_REQUEST = 5102
    }
}
