package dev.pomodoro.pomodoro_app

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors

/**
 * Hosts the Flutter UI inside audio_service's [AudioServiceActivity] (so the
 * media notification can bring the task back) and owns the app's native
 * platform channel:
 *
 *  - `updateTimer` / `stopTimer`  drive [TimerService]
 *  - `notifyPhaseComplete`        posts the high-priority phase alert
 *  - `requestNotificationPermission` asks for POST_NOTIFICATIONS on 13+
 *  - `pickMusicFolder`            opens the SAF tree picker and copies the
 *                                 chosen audio into app-private storage
 *
 * Timer notification actions are pushed back to Dart on the separate
 * `dev.pomodoro/events` channel so each side only needs one handler.
 */
class MainActivity : AudioServiceActivity() {
    companion object {
        const val CHANNEL = "dev.pomodoro/native"
        const val EVENTS_CHANNEL = "dev.pomodoro/events"
        private const val REQ_TREE = 4101
        private const val REQ_NOTIF = 4102
        private const val NOTIF_ALERT = 4202
        private const val CHANNEL_ALERT = "pomodoro_alert"
        private val AUDIO_EXTENSIONS = setOf(
            "mp3", "m4a", "aac", "flac", "ogg", "oga", "opus", "wav", "wma", "aiff", "alac",
        )
    }

    private var channel: MethodChannel? = null
    private var eventsChannel: MethodChannel? = null
    private var pendingPickResult: MethodChannel.Result? = null
    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        val events = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, EVENTS_CHANNEL)
        channel = ch
        eventsChannel = events
        TimerService.channel = events
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "updateTimer" -> {
                    updateTimer(call.arguments as? Map<*, *>)
                    result.success(null)
                }
                "stopTimer" -> {
                    TimerService.signal(applicationContext, TimerService.ACTION_STOP)
                    result.success(null)
                }
                "notifyPhaseComplete" -> {
                    val args = call.arguments as? Map<*, *>
                    postAlert(
                        args?.get("title") as? String ?: "番茄钟",
                        args?.get("body") as? String ?: "",
                    )
                    result.success(null)
                }
                "requestNotificationPermission" -> {
                    requestNotificationPermission()
                    result.success(null)
                }
                "pickMusicFolder" -> pickMusicFolder(result)
                else -> result.notImplemented()
            }
        }
    }

    private fun updateTimer(args: Map<*, *>?) {
        if (args == null) return
        val intent = Intent(this, TimerService::class.java).setAction(TimerService.ACTION_UPDATE)
        intent.putExtra(TimerService.EXTRA_TITLE, args["title"] as? String ?: "保持专注")
        intent.putExtra(TimerService.EXTRA_PHASE_LABEL, args["phaseLabel"] as? String ?: "专注")
        intent.putExtra(TimerService.EXTRA_RUNNING, args["running"] == true)
        intent.putExtra(TimerService.EXTRA_END_AT, (args["endAtMs"] as? Number)?.toLong() ?: 0L)
        intent.putExtra(TimerService.EXTRA_REMAINING, (args["remainingMs"] as? Number)?.toLong() ?: 0L)
        TimerService.start(applicationContext, intent)
    }

    private fun postAlert(title: String, body: String) {
        val nm = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ALERT,
                    "阶段提醒",
                    NotificationManager.IMPORTANCE_HIGH,
                ),
            )
        }
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentPi = PendingIntent.getActivity(
            this,
            3,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(this, CHANNEL_ALERT)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val notification = builder
            .setSmallIcon(R.drawable.ic_stat_timer)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(contentPi)
            .build()
        nm.notify(NOTIF_ALERT, notification)
    }

    private fun requestNotificationPermission() {
        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQ_NOTIF)
        }
    }

    private fun pickMusicFolder(result: MethodChannel.Result) {
        if (pendingPickResult != null) {
            result.error("busy", "已有文件夹选择正在进行", null)
            return
        }
        pendingPickResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
            )
        }
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQ_TREE)
        } catch (e: Exception) {
            pendingPickResult = null
            result.error("unavailable", e.message, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQ_TREE) return
        val result = pendingPickResult ?: return
        pendingPickResult = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        try {
            contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        } catch (_: Exception) {
            // Persistable grants are best-effort; the copy below needs no grant.
        }
        executor.execute {
            try {
                val path = importTree(uri)
                mainHandler.post { result.success(path) }
            } catch (e: Exception) {
                mainHandler.post { result.error("import_failed", e.message, null) }
            }
        }
    }

    private fun importTree(treeUri: Uri): String {
        val rootId = DocumentsContract.getTreeDocumentId(treeUri)
        val rootDocUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, rootId)
        val displayName = queryDisplayName(rootDocUri) ?: "music"
        val safeName = displayName
            .replace(Regex("[^A-Za-z0-9_\\-\\u4e00-\\u9fa5 ]"), "_")
            .trim()
            .ifBlank { "music" }
        val root = File(File(filesDir, "music"), safeName)
        if (!root.exists()) root.mkdirs()
        copyChildren(treeUri, rootId, root)
        return root.absolutePath
    }

    private fun queryDisplayName(docUri: Uri): String? {
        contentResolver
            .query(docUri, arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME), null, null, null)
            ?.use { cursor ->
                if (cursor.moveToFirst()) return cursor.getString(0)
            }
        return null
    }

    private fun copyChildren(treeUri: Uri, parentId: String, target: File) {
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentId)
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
        )
        val rows = ArrayList<Triple<String, String, String>>()
        contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            while (cursor.moveToNext()) {
                rows.add(
                    Triple(
                        cursor.getString(0),
                        cursor.getString(1) ?: "audio",
                        cursor.getString(2) ?: "",
                    ),
                )
            }
        }
        for ((docId, displayName, mime) in rows) {
            val safeChild = displayName.replace(Regex("[/\\\\]"), "_")
            if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                val sub = File(target, safeChild)
                if (!sub.exists()) sub.mkdirs()
                copyChildren(treeUri, docId, sub)
                continue
            }
            val ext = displayName.substringAfterLast('.', "").lowercase()
            if (ext !in AUDIO_EXTENSIONS && !mime.startsWith("audio/")) continue
            val outFile = File(target, safeChild)
            val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
            contentResolver.openInputStream(docUri)?.use { input ->
                FileOutputStream(outFile).use { output -> input.copyTo(output) }
            }
        }
    }
}
