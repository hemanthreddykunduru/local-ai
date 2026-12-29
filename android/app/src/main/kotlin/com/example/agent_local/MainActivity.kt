package com.example.agent_local

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.os.Process
import android.os.SystemClock
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val notifChannelName = "agent_local/notifications"
    private val notifEventsChannelName = "agent_local/notifications_events"
    private val statsChannelName = "agent_local/system_stats"

    private var prevCpuTotal: Long = 0L
    private var prevCpuIdle: Long = 0L
    private var prevAppCpuMs: Long = 0L
    private var prevWallMs: Long = 0L

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, notifChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isPermissionGranted" -> {
                        val flat = Settings.Secure.getString(
                            contentResolver,
                            "enabled_notification_listeners"
                        ) ?: ""
                        result.success(flat.contains(packageName))
                    }

                    "openPermissionSettings" -> {
                        val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    }

                    "getPendingNotifications" -> {
                        val items = PersonalNotificationListener.drainCaptured(applicationContext)
                        result.success(items)
                    }

                    "getInstalledApps" -> {
                        val pm = packageManager
                        val intent = Intent(Intent.ACTION_MAIN, null).apply {
                            addCategory(Intent.CATEGORY_LAUNCHER)
                        }
                        val apps = pm.queryIntentActivities(intent, 0)
                            .mapNotNull { info ->
                                val pkg = info.activityInfo?.packageName ?: return@mapNotNull null
                                if (pkg == packageName) return@mapNotNull null
                                val label = info.loadLabel(pm)?.toString()?.trim().orEmpty()
                                mapOf(
                                    "package" to pkg,
                                    "label" to if (label.isNotEmpty()) label else pkg
                                )
                            }
                            .distinctBy { it["package"] }
                            .sortedBy { (it["label"] as String).lowercase() }
                        result.success(apps)
                    }

                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, notifEventsChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    PersonalNotificationListener.onNotificationCaptured = {
                        events?.success(true)
                    }
                }

                override fun onCancel(arguments: Any?) {
                    PersonalNotificationListener.onNotificationCaptured = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, statsChannelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "getUsage") {
                    result.success(readSystemUsage())
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun readSystemUsage(): Map<String, Any> {
        // RAM usage from ActivityManager.MemoryInfo.
        val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val memInfo = ActivityManager.MemoryInfo()
        am.getMemoryInfo(memInfo)
        val totalMb = memInfo.totalMem / (1024L * 1024L)
        val usedMb = (memInfo.totalMem - memInfo.availMem) / (1024L * 1024L)
        val ramPercent = if (memInfo.totalMem > 0) {
            ((memInfo.totalMem - memInfo.availMem).toDouble() / memInfo.totalMem.toDouble()) * 100.0
        } else {
            0.0
        }

        // CPU usage: prefer /proc/stat delta, fall back to process CPU time.
        val cpuPercent = readProcStatCpuPercent() ?: readAppCpuPercent()

        return mapOf(
            "ramPercent" to ramPercent.coerceIn(0.0, 100.0),
            "cpuPercent" to cpuPercent.coerceIn(0.0, 100.0),
            "ramUsedMb" to usedMb,
            "ramTotalMb" to totalMb
        )
    }

    private fun readProcStatCpuPercent(): Double? {
        return try {
            val line = File("/proc/stat").bufferedReader().use { it.readLine() } ?: return null
            val parts = line.trim().split(Regex("\\s+"))
            if (parts.size < 5 || parts[0] != "cpu") return null
            val user = parts[1].toLong()
            val nice = parts[2].toLong()
            val system = parts[3].toLong()
            val idle = parts[4].toLong()
            val iowait = if (parts.size > 5) parts[5].toLong() else 0L
            val irq = if (parts.size > 6) parts[6].toLong() else 0L
            val softirq = if (parts.size > 7) parts[7].toLong() else 0L

            val total = user + nice + system + idle + iowait + irq + softirq
            val idleAll = idle + iowait

            if (prevCpuTotal == 0L) {
                prevCpuTotal = total
                prevCpuIdle = idleAll
                return 0.0
            }

            val totalDiff = total - prevCpuTotal
            val idleDiff = idleAll - prevCpuIdle
            prevCpuTotal = total
            prevCpuIdle = idleAll

            if (totalDiff <= 0L) 0.0 else ((totalDiff - idleDiff).toDouble() / totalDiff.toDouble()) * 100.0
        } catch (_: Exception) {
            null
        }
    }

    private fun readAppCpuPercent(): Double {
        val nowWall = SystemClock.elapsedRealtime()
        val nowCpu = Process.getElapsedCpuTime()
        if (prevWallMs == 0L) {
            prevWallMs = nowWall
            prevAppCpuMs = nowCpu
            return 0.0
        }
        val wallDiff = nowWall - prevWallMs
        val cpuDiff = nowCpu - prevAppCpuMs
        prevWallMs = nowWall
        prevAppCpuMs = nowCpu
        if (wallDiff <= 0L) return 0.0
        val cores = Runtime.getRuntime().availableProcessors().coerceAtLeast(1)
        return ((cpuDiff.toDouble() / (wallDiff.toDouble() * cores.toDouble())) * 100.0)
            .coerceIn(0.0, 100.0)
    }
}
