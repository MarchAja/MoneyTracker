package io.github.marchaja.money_tracker

import android.app.Notification
import android.content.Context
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/** Settings and the queue of captured notifications, shared with the activity. */
object Capture {
    private const val MAX_QUEUE = 200
    private val secret = Regex("\\botp\\b|kode verifikasi|kode rahasia|verification code", RegexOption.IGNORE_CASE)

    fun prefs(context: Context) = context.getSharedPreferences("capture", Context.MODE_PRIVATE)

    /** JSON object: package name -> wallet id. */
    fun apps(context: Context) = JSONObject(prefs(context).getString("apps", "{}")!!)

    // noBackupFilesDir keeps raw notification text out of cloud backups.
    private fun queue(context: Context) = File(context.noBackupFilesDir, "pending.json")

    @Synchronized
    fun pending(context: Context): String =
        queue(context).takeIf { it.exists() }?.readText() ?: "[]"

    // The latest one from a chosen app, so Pengaturan can show why no draft appeared.
    private fun lastFile(context: Context) = File(context.noBackupFilesDir, "last.json")

    fun last(context: Context): String? = lastFile(context).takeIf { it.exists() }?.readText()

    fun forgetLast(context: Context) {
        lastFile(context).delete()
    }

    @Synchronized
    fun add(context: Context, item: JSONObject) {
        if (secret.containsMatchIn(item.getString("title") + " " + item.getString("text"))) return
        lastFile(context).writeText(item.toString())
        if (item.getString("text").isBlank()) return
        val list = JSONArray(pending(context))
        list.put(item)
        while (list.length() > MAX_QUEUE) list.remove(0)
        queue(context).writeText(list.toString())
    }

    /** Drops the entries Dart has stored; anything that arrived meanwhile stays. */
    @Synchronized
    fun acknowledge(context: Context, ids: List<String>) {
        val old = JSONArray(pending(context))
        val keep = JSONArray()
        for (i in 0 until old.length()) {
            if (old.getJSONObject(i).getString("id") !in ids) keep.put(old.getJSONObject(i))
        }
        queue(context).writeText(keep.toString())
    }
}

class TxNotificationService : NotificationListenerService() {
    override fun onNotificationPosted(sbn: StatusBarNotification) {
        // Check the app before touching the content: other apps are never read.
        if (!Capture.prefs(this).getBoolean("enabled", false)) return
        if (!Capture.apps(this).has(sbn.packageName)) return
        if (sbn.notification.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
        val extras = sbn.notification.extras
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString() ?: ""
        val text = (extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
            ?: extras.getCharSequence(Notification.EXTRA_TEXT))?.toString() ?: ""
        Capture.add(
            this,
            JSONObject()
                // an app updating the same notification within a minute is one event
                .put("id", "${sbn.packageName}|${sbn.postTime / 60000}|$title|$text")
                .put("app", sbn.packageName)
                .put("title", title)
                .put("text", text)
                .put("time", sbn.postTime),
        )
    }
}
