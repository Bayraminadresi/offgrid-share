package io.github.bayraminadresi.offgridshare

import android.annotation.SuppressLint
import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.wifi.WifiInfo
import android.net.wifi.WifiManager
import android.net.wifi.WifiNetworkSpecifier
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel
import java.net.Inet4Address
import java.net.NetworkInterface

/** LocalOnlyHotspot (host side) and WifiNetworkSpecifier (joiner side). */
class HotspotHelper(context: Context, private val onEvent: (String) -> Unit) {
    private val wifi = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
    private val cm = context.applicationContext.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
    private val main = Handler(Looper.getMainLooper())
    private var reservation: WifiManager.LocalOnlyHotspotReservation? = null
    private var netCallback: ConnectivityManager.NetworkCallback? = null

    @SuppressLint("MissingPermission")
    fun startHotspot(result: MethodChannel.Result) {
        stopHotspot()
        val before = ipv4Addresses().map { it.second }.toSet()
        var replied = false
        fun reply(block: () -> Unit) {
            if (!replied) {
                replied = true
                block()
            }
        }
        try {
            wifi.startLocalOnlyHotspot(object : WifiManager.LocalOnlyHotspotCallback() {
                override fun onStarted(res: WifiManager.LocalOnlyHotspotReservation) {
                    reservation = res
                    val cfg = res.softApConfiguration
                    val ssid = if (Build.VERSION.SDK_INT >= 33) {
                        cfg.wifiSsid?.toString()?.trim('"')
                    } else {
                        @Suppress("DEPRECATION")
                        cfg.ssid
                    }
                    val info = mapOf(
                        "ssid" to (ssid ?: ""),
                        "password" to (cfg.passphrase ?: ""),
                        "security" to cfg.securityType,
                    )
                    pollIp(before, 0) { ip -> reply { result.success(info + ("ip" to ip)) } }
                }

                override fun onStopped() {
                    reservation = null
                    onEvent("hotspotStopped")
                }

                override fun onFailed(reason: Int) {
                    reservation = null
                    reply { result.error("hotspot_failed", "hotspot_failed:$reason", null) }
                }
            }, main)
        } catch (e: Exception) {
            reply { result.error("hotspot_failed", "hotspot_failed:${e.message}", null) }
        }
    }

    /** Polls every 250 ms (max 3 s) for an IPv4 address that did not exist before start. */
    private fun pollIp(before: Set<String>, tries: Int, done: (String) -> Unit) {
        val now = ipv4Addresses()
        val fresh = now.firstOrNull { it.second !in before }
        if (fresh != null) {
            done(fresh.second)
            return
        }
        if (tries >= 12) {
            val guess = now.firstOrNull { (n, _) ->
                n.startsWith("swlan") || n.startsWith("ap") || n.startsWith("wlan1")
            }
            done(guess?.second ?: "")
            return
        }
        main.postDelayed({ pollIp(before, tries + 1, done) }, 250)
    }

    private fun ipv4Addresses(): List<Pair<String, String>> {
        val out = mutableListOf<Pair<String, String>>()
        try {
            for (ni in NetworkInterface.getNetworkInterfaces()) {
                if (!ni.isUp || ni.isLoopback) continue
                for (a in ni.inetAddresses) {
                    val host = a.hostAddress ?: continue
                    if (a is Inet4Address && a.isSiteLocalAddress) out.add(ni.name to host)
                }
            }
        } catch (_: Exception) {
        }
        return out
    }

    /**
     * Wi-Fi link this phone uses for transfers, e.g. "5 GHz · 866 Mbps"; "" if unknown.
     * Known on the phone that joined a network (or on a shared Wi-Fi), not on the phone
     * that hosts the hotspot (its band is not public API).
     */
    fun wifiLink(): String {
        if (reservation != null) return ""
        val net = cm.boundNetworkForProcess ?: cm.activeNetwork
        var info = net?.let { cm.getNetworkCapabilities(it)?.transportInfo as? WifiInfo }
        if (info == null) {
            @Suppress("DEPRECATION")
            info = wifi.connectionInfo
        }
        val f = info?.frequency ?: return ""
        val band = when (f) {
            in 2400..2500 -> "2.4 GHz"
            in 4900..5899 -> "5 GHz"
            in 5925..7125 -> "6 GHz"
            else -> return ""
        }
        val mbps = info.linkSpeed
        return if (mbps > 0) "$band · $mbps Mbps" else band
    }

    fun stopHotspot() {
        reservation?.close()
        reservation = null
    }

    fun joinNetwork(ssid: String, password: String, security: Int, result: MethodChannel.Result) {
        leaveNetwork()
        val builder = WifiNetworkSpecifier.Builder().setSsid(ssid)
        if (security == 3) builder.setWpa3Passphrase(password) else builder.setWpa2Passphrase(password)
        val req = NetworkRequest.Builder()
            .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
            .removeCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .setNetworkSpecifier(builder.build())
            .build()
        var replied = false
        val cb = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                cm.bindProcessToNetwork(network)
                main.post {
                    if (!replied) {
                        replied = true
                        result.success(true)
                    }
                }
            }

            override fun onUnavailable() {
                netCallback = null
                main.post {
                    if (!replied) {
                        replied = true
                        result.success(false)
                    }
                }
            }

            override fun onLost(network: Network) {
                cm.bindProcessToNetwork(null)
                main.post { onEvent("networkLost") }
            }
        }
        netCallback = cb
        try {
            cm.requestNetwork(req, cb, 60000)
        } catch (e: Exception) {
            netCallback = null
            if (!replied) {
                replied = true
                result.success(false)
            }
        }
    }

    fun leaveNetwork() {
        cm.bindProcessToNetwork(null)
        val cb = netCallback ?: return
        netCallback = null
        try {
            cm.unregisterNetworkCallback(cb)
        } catch (_: Exception) {
        }
    }
}
