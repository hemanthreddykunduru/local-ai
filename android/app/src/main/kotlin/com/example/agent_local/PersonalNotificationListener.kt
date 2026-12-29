package com.example.agent_local

import android.app.Notification
import android.content.Context
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Reads incoming and replied message notifications (SMS, WhatsApp, email,
 * social apps) while skipping promotional/marketing/ongoing notifications.
 *
 * Captured items are queued in private app storage and pulled by Flutter via
 * [MainActivity]'s MethodChannel, where Dart encrypts them with AES-256-GCM
 * into `PersonalAI/data/pending/`.
 */
class PersonalNotificationListener : NotificationListenerService() {

    private var lastSignature: String = ""
    private var lastTimestampMs: Long = 0L

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        val pkg = sbn.packageName ?: return
        if (pkg == applicationContext.packageName) return
        if (!isAllowedApp(pkg)) return

        val notification = sbn.notification ?: return
        // Skip ongoing / system / group summary notifications.
        if (sbn.isOngoing) return
        if ((notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0) return

        // Skip Android promotional category notifications immediately.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            if (notification.category == Notification.CATEGORY_PROMO) return
        }

        val extras: Bundle = notification.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim().orEmpty()
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim().orEmpty()
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim().orEmpty()
        val subText = extras.getCharSequence(Notification.EXTRA_SUB_TEXT)?.toString()?.trim().orEmpty()

        // Extract conversation messages (both incoming & user replies) from MessagingStyle.
        val messagesJson = JSONArray()
        val rawMessages = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            extras.getParcelableArray(Notification.EXTRA_MESSAGES)
        } else {
            null
        }
        val bodyBuilder = StringBuilder()
        if (rawMessages != null && rawMessages.isNotEmpty()) {
            for (parcel in rawMessages) {
                val msgBundle = parcel as? Bundle ?: continue
                val msgText = msgBundle.getCharSequence("text")?.toString()?.trim().orEmpty()
                if (msgText.isEmpty()) continue
                val sender = msgBundle.getCharSequence("sender")?.toString()?.trim().orEmpty()
                val msgTime = msgBundle.getLong("time", sbn.postTime)
                val line = if (sender.isNotEmpty()) "$sender: $msgText" else msgText
                messagesJson.put(
                    JSONObject()
                        .put("sender", sender)
                        .put("text", msgText)
                        .put("time", msgTime)
                )
                if (bodyBuilder.isNotEmpty()) bodyBuilder.append("\n")
                bodyBuilder.append(line)
            }
        }

        val finalBody = when {
            bodyBuilder.isNotEmpty() -> bodyBuilder.toString()
            bigText.isNotEmpty() -> bigText
            else -> text
        }

        if (title.isEmpty() && finalBody.isEmpty()) return
        if (isPromotional(title, finalBody, subText)) return

        val now = System.currentTimeMillis()
        val signature = "$pkg|$title|$finalBody"
        if (signature == lastSignature && (now - lastTimestampMs) < 3_000L) {
            return
        }
        lastSignature = signature
        lastTimestampMs = now

        val appLabel = try {
            val appInfo = packageManager.getApplicationInfo(pkg, 0)
            packageManager.getApplicationLabel(appInfo).toString()
        } catch (_: Exception) {
            pkg
        }

        val isoFormat = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ssXXX", Locale.US)
        val record = JSONObject()
            .put("package", pkg)
            .put("app", appLabel)
            .put("title", title)
            .put("body", finalBody)
            .put("timestamp", isoFormat.format(Date(sbn.postTime)))
            .put("messages", messagesJson)

        appendRecord(applicationContext, record)
    }

    private fun isAllowedApp(pkg: String): Boolean {
        val lower = pkg.lowercase(Locale.US)
        val exactPackages = setOf(
            "com.whatsapp",
            "com.whatsapp.w4b",
            "com.google.android.gm",
            "com.instagram.android",
            "com.google.android.apps.messaging",
            "com.android.mms",
            "com.samsung.android.messaging",
            "com.oneplus.mms",
            "com.coloros.mms",
            "com.miui.mms",
            "com.nothing.mms",
            // Payments / UPI apps (EDIT HERE to add more bank/UPI apps)
            "com.google.android.apps.nbu.paisa.user",
            "com.phonepe.app",
            "net.one97.paytm",
            "in.org.npci.upiapp",
            "com.dreamplug.androidapp"
        )
        if (lower in exactPackages) return true
        // Allow OEM SMS / messaging apps only, never system/hotspot/ecommerce.
        return lower.contains(".messaging") ||
            lower.endsWith(".mms") ||
            lower.contains("whatsapp") ||
            lower.contains("instagram") ||
            lower == "com.google.android.gm"
    }

    private fun isPromotional(title: String, body: String, subText: String): Boolean {
        val combined = "$title $body $subText".lowercase(Locale.US)
        val promoTerms = listOf(
            "unsubscribe",
            "% off",
            "flat rs",
            "cashback",
            "promo code",
            "coupon",
            "limited time offer",
            "flash sale",
            "mega sale",
            "shop now",
            "buy now",
            "order now",
            "claim now",
            "redeem now",
            "sponsored",
            "advertisement",
            "special offer",
            "exclusive deal",
            "discount",
            "free delivery",
            "newsletter",
            "big billion",
            "great indian festival",
            "pre-approved loan",
            "instant loan",
            "win cash",
            "lottery",
            "jackpot",
            "verify your otp",
            "one time password",
            "your otp is"
        )
        return promoTerms.any { combined.contains(it) }
    }

    companion object {
        private const val QUEUE_FILE = "captured_notifications.jsonl"
        private val fileLock = Any()
        private val mainHandler = Handler(Looper.getMainLooper())

        /** Optional listener invoked on the main thread whenever a new notification is queued. */
        @Volatile
        var onNotificationCaptured: (() -> Unit)? = null

        private fun queueFile(context: Context): File = File(context.filesDir, QUEUE_FILE)

        fun appendRecord(context: Context, record: JSONObject) {
            synchronized(fileLock) {
                try {
                    queueFile(context).appendText(record.toString() + "\n")
                } catch (_: Exception) {
                }
            }
            mainHandler.post {
                onNotificationCaptured?.invoke()
            }
        }

        fun drainCaptured(context: Context): List<Map<String, Any?>> {
            synchronized(fileLock) {
                val file = queueFile(context)
                if (!file.exists()) return emptyList()
                val lines = try {
                    file.readLines()
                } catch (_: Exception) {
                    return emptyList()
                }
                file.delete()

                val results = mutableListOf<Map<String, Any?>>()
                for (line in lines) {
                    val trimmed = line.trim()
                    if (trimmed.isEmpty()) continue
                    try {
                        val obj = JSONObject(trimmed)
                        results.add(
                            mapOf(
                                "package" to obj.optString("package", ""),
                                "app" to obj.optString("app", "Notification"),
                                "title" to obj.optString("title", ""),
                                "body" to obj.optString("body", ""),
                                "timestamp" to obj.optString("timestamp", "")
                            )
                        )
                    } catch (_: Exception) {
                    }
                }
                return results
            }
        }
    }
}
