package dev.pomodoro.pomodoro_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Brings the timer to the foreground after boot.
 *
 * The watch's stock activation flow otherwise leaves the device on the Huawei
 * ID screen; this receiver makes the app reachable without a USB cable. It is
 * deliberately best-effort: Android 10+ blocks background activity starts, so
 * the HOME intent-filter is the primary route on newer devices.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON" -> {
                val launch = Intent(context, MainActivity::class.java).apply {
                    addFlags(
                        Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_CLEAR_TOP
                    )
                }
                context.startActivity(launch)
            }
        }
    }
}
