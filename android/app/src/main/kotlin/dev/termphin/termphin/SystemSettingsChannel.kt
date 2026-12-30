package dev.termphin.termphin

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Says what the device is, and opens the system screens behind permissions
 * the app can only ask for once.
 * Android has no API to revoke or re-request a denied notification permission,
 * so the only honest thing an in-app row can do is take the user to where the
 * switch actually lives.
 */
class SystemSettingsChannel(private val activity: Activity) {

    companion object {
        private const val CHANNEL_NAME = "dev.termphin.termphin/system"
    }

    fun register(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openNotificationSettings" -> {
                        openNotificationSettings()
                        result.success(null)
                    }
                    "isFoldable" -> result.success(isFoldable())
                    "hideInRecents" -> {
                        hideInRecents(call.arguments as Boolean)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /** Keeps the app's last screen out of recents, leaving screenshots alone.
     *  Before Android 13 only blocking those too would do it. */
    private fun hideInRecents(hide: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            activity.setRecentsScreenshotEnabled(!hide)
        }
    }

    /** Whether the device has a hinge to fold on. Older Androids cannot say. */
    private fun isFoldable(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
            activity.packageManager.hasSystemFeature(
                PackageManager.FEATURE_SENSOR_HINGE_ANGLE
            )

    /** Falls back to the app details page if the OEM build has no dedicated
     *  notification settings screen, since that page always exists and holds
     *  the same switch one level down. */
    private fun openNotificationSettings() {
        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
            .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try {
            activity.startActivity(intent)
        } catch (_: Exception) {
            activity.startActivity(
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                    .setData(Uri.fromParts("package", activity.packageName, null))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        }
    }
}
