package dev.pomodoro.pomodoro_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder
import io.flutter.plugin.common.MethodChannel
import kotlin.math.max

/**
 * Foreground service that keeps the Pomodoro countdown visible in the status
 * bar with a native chronometer (so the digits stay on time even while the
 * Flutter isolate is throttled) and exposes pause / resume / skip actions.
 *
 * The Dart timer remains the single source of truth: this service only renders
 * what Dart pushes via [ACTION_UPDATE] and forwards notification taps back over
 * the `dev.pomodoro/events` method channel.
 */
class TimerService : Service() {
    companion object {
        private const val CHANNEL_TIMER = "pomodoro_timer"
        private const val NOTIF_TIMER = 4201

        const val ACTION_UPDATE = "dev.pomodoro.action.UPDATE_TIMER"
        const val ACTION_PAUSE = "dev.pomodoro.action.PAUSE_TIMER"
        const val ACTION_RESUME = "dev.pomodoro.action.RESUME_TIMER"
        const val ACTION_SKIP = "dev.pomodoro.action.SKIP_TIMER"
        const val ACTION_STOP = "dev.pomodoro.action.STOP_TIMER"

        const val EXTRA_TITLE = "title"
        const val EXTRA_PHASE_LABEL = "phaseLabel"
        const val EXTRA_RUNNING = "running"
        const val EXTRA_END_AT = "endAtMs"
        const val EXTRA_REMAINING = "remainingMs"

        /** Events channel shared with MainActivity; native -> Dart actions. */
        var channel: MethodChannel? = null

        fun start(context: Context, intent: Intent) {
            if (Build.VERSION.SDK_INT >= 26) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun signal(context: Context, action: String, running: Boolean = false, title: String? = null) {
            val intent = Intent(context, TimerService::class.java).setAction(action)
            if (title != null) {
                intent.putExtra(EXTRA_TITLE, title)
                intent.putExtra(EXTRA_PHASE_LABEL, title)
                intent.putExtra(EXTRA_RUNNING, running)
            }
            if (Build.VERSION.SDK_INT >= 26) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }
    }

    private var running = false
    private var title = "保持专注"
    private var phaseLabel = "专注"
    private var endAtMs = 0L
    private var remainingMs = 0L
    private var hasSession = false
    private var started = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createChannel()
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= 26) {
            val nm = getSystemService(NotificationManager::class.java)
            val channel = NotificationChannel(
                CHANNEL_TIMER,
                "番茄钟计时",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                setShowBadge(false)
                setSound(null, null)
                enableVibration(false)
            }
            nm.createNotificationChannel(channel)
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_UPDATE -> {
                title = intent.getStringExtra(EXTRA_TITLE) ?: title
                phaseLabel = intent.getStringExtra(EXTRA_PHASE_LABEL) ?: phaseLabel
                running = intent.getBooleanExtra(EXTRA_RUNNING, false)
                endAtMs = intent.getLongExtra(EXTRA_END_AT, 0L)
                remainingMs = intent.getLongExtra(EXTRA_REMAINING, 0L)
                hasSession = true
                showForeground()
            }
            ACTION_PAUSE -> {
                if (hasSession) {
                    running = false
                    remainingMs = max(0L, endAtMs - System.currentTimeMillis())
                    showForeground()
                    channel?.invokeMethod("onTimerAction", "pause")
                }
            }
            ACTION_RESUME -> {
                if (hasSession && !running) {
                    running = true
                    endAtMs = System.currentTimeMillis() + remainingMs
                    showForeground()
                    channel?.invokeMethod("onTimerAction", "resume")
                }
            }
            ACTION_SKIP -> channel?.invokeMethod("onTimerAction", "skip")
            ACTION_STOP -> {
                stopForegroundCompat()
                hasSession = false
                started = false
                stopSelf()
                return START_NOT_STICKY
            }
            null -> if (hasSession) showForeground()
            else -> {}
        }
        return START_STICKY
    }

    private fun showForeground() {
        val notification = buildNotification()
        if (!started) {
            startForeground(NOTIF_TIMER, notification)
            started = true
        } else {
            getSystemService(NotificationManager::class.java).notify(NOTIF_TIMER, notification)
        }
    }

    private fun stopForegroundCompat() {
        if (Build.VERSION.SDK_INT >= 24) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }

    private fun buildNotification(): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentPi = PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val toggleAction = if (running) ACTION_PAUSE else ACTION_RESUME
        val toggleLabel = if (running) "暂停" else "继续"
        val toggleIcon = if (running) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play
        val togglePi = PendingIntent.getService(
            this,
            1,
            Intent(this, TimerService::class.java).setAction(toggleAction),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val skipPi = PendingIntent.getService(
            this,
            2,
            Intent(this, TimerService::class.java).setAction(ACTION_SKIP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(this, CHANNEL_TIMER)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        builder.setSmallIcon(R.drawable.ic_stat_timer)
            .setContentTitle(title)
            .setContentIntent(contentPi)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setCategory(Notification.CATEGORY_STOPWATCH)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .addAction(
                Notification.Action.Builder(toggleIcon, toggleLabel, togglePi).build(),
            )
            .addAction(
                Notification.Action.Builder(android.R.drawable.ic_media_next, "跳过", skipPi).build(),
            )

        if (running && endAtMs > 0 && Build.VERSION.SDK_INT >= 24) {
            builder.setWhen(endAtMs)
                .setUsesChronometer(true)
                .setChronometerCountDown(true)
                .setContentText("$phaseLabel · 剩余")
        } else {
            builder.setContentText("已暂停 · ${formatRemaining(remainingMs)}")
        }
        return builder.build()
    }

    private fun formatRemaining(ms: Long): String {
        val totalSeconds = (max(0L, ms) + 999) / 1000
        val minutes = totalSeconds / 60
        val seconds = totalSeconds % 60
        return String.format("%02d:%02d", minutes, seconds)
    }

    override fun onDestroy() {
        if (started) stopForegroundCompat()
        super.onDestroy()
    }
}
