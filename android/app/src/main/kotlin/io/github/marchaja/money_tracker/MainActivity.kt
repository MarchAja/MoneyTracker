package io.github.marchaja.money_tracker

import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.view.WindowManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

// FragmentActivity: local_auth's system dialog needs it
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        setSecure(appPrefs().getString("lock", null) == "on")
        super.onCreate(savedInstanceState)
    }

    private fun appPrefs() = getSharedPreferences("app", MODE_PRIVATE)

    private fun setSecure(on: Boolean) {
        if (on) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "money_tracker/capture")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(
                        mapOf(
                            "enabled" to Capture.prefs(this).getBoolean("enabled", false),
                            "access" to hasAccess(),
                            "apps" to Capture.apps(this).toString(),
                            "last" to Capture.last(this),
                        ),
                    )
                    "setEnabled" -> {
                        val on = call.arguments as Boolean
                        Capture.prefs(this).edit().putBoolean("enabled", on).apply()
                        if (!on) Capture.forgetLast(this)
                        result.success(null)
                    }
                    "setApps" -> {
                        val apps = JSONObject(call.arguments as Map<*, *>).toString()
                        Capture.prefs(this).edit().putString("apps", apps).apply()
                        result.success(null)
                    }
                    "openAccessSettings" -> {
                        startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                        result.success(null)
                    }
                    "installedApps" -> result.success(installedApps())
                    "pending" -> result.success(Capture.pending(this))
                    "acknowledge" -> {
                        Capture.acknowledge(this, (call.arguments as List<*>).map { it as String })
                        result.success(null)
                    }
                    "getPref" -> result.success(appPrefs().getString(call.arguments as String, null))
                    "setPref" -> {
                        appPrefs().edit()
                            .putString(call.argument<String>("key"), call.argument<String>("value"))
                            .apply()
                        result.success(null)
                    }
                    "setSecure" -> {
                        setSecure(call.arguments as Boolean)
                        result.success(null)
                    }
                    "openUrl" -> {
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(call.arguments as String)))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasAccess(): Boolean {
        val enabled = Settings.Secure.getString(contentResolver, "enabled_notification_listeners") ?: ""
        return enabled.split(':').any { ComponentName.unflattenFromString(it)?.packageName == packageName }
    }

    private fun installedApps(): List<Map<String, String>> {
        val launcher = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return packageManager.queryIntentActivities(launcher, 0)
            .map { mapOf("package" to it.activityInfo.packageName, "label" to it.loadLabel(packageManager).toString()) }
            .filter { it["package"] != packageName }
            .distinctBy { it["package"] }
    }
}
