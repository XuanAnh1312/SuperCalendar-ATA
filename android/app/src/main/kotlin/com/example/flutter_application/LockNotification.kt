package com.example.flutter_application

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.text.SpannableString
import android.text.style.StrikethroughSpan
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import androidx.core.app.RemoteInput
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Builds and posts the lock screen notification with tappable task rows
 * (RemoteViews + NotificationCompat.DecoratedCustomViewStyle).
 *
 * Called from MainActivity over the `supercalendar/lock_notification` channel.
 * Each task row sends a `toggle_task` action to [LockTaskReceiver] which
 * spins up a headless FlutterEngine at the `lockScreenActionMain` entrypoint
 * to process the toggle and redraw the notification.
 *
 * Notification id = 1, channel = "lock_screen" (matches the existing channel
 * created by flutter_local_notifications so the user's channel settings are
 * preserved).
 */
object LockNotification {

    private const val CHANNEL_ID = "lock_screen"
    private const val NOTIFICATION_ID = 1
    const val EXTRA_ACTION_ID = "sc_action_id"
    const val EXTRA_PAYLOAD = "sc_payload"
    const val EXTRA_INPUT = "sc_input"
    const val REMOTE_INPUT_KEY = "sc_task_input"
    // Matches flutter_local_notifications so Dart's onDidReceiveNotificationResponse fires.
    private const val SELECT_NOTIFICATION = "SELECT_NOTIFICATION"
    private const val SELECT_FG_NOTIFICATION = "SELECT_FOREGROUND_NOTIFICATION"
    private const val EXTRA_NOTIFICATION_ID = "notification_id"

    /** Registers the MethodChannel on the main Flutter engine (called from MainActivity). */
    fun register(activity: MainActivity, messenger: io.flutter.plugin.common.BinaryMessenger) {
        MethodChannel(messenger, "supercalendar/lock_notification")
            .setMethodCallHandler { call, result ->
                if (!handle(activity, call, result)) result.notImplemented()
            }
    }

    /** Handles `show` / `hide`; shared by the app and the headless engine. */
    fun handle(context: Context, call: MethodCall, result: MethodChannel.Result): Boolean {
        when (call.method) {
            "show" -> try {
                show(
                    context = context,
                    title = call.argument<String>("title") ?: "",
                    summary = call.argument<String>("summary") ?: "",
                    eventLines = call.argument<List<String>>("eventLines") ?: emptyList(),
                    tasks = call.argument<List<Map<String, Any>>>("tasks") ?: emptyList(),
                    hideDetails = call.argument<Boolean>("hideDetails") ?: false,
                    scheduleLabel = call.argument<String>("scheduleLabel") ?: "Schedule",
                    addTaskLabel = call.argument<String>("addTaskLabel") ?: "Add task",
                    newTaskHint = call.argument<String>("newTaskHint") ?: "New task",
                    payload = call.argument<String>("payload") ?: "",
                )
                result.success(null)
            } catch (e: Exception) {
                result.error("lock_notification", e.message, null)
            }
            "hide" -> { hide(context); result.success(null) }
            else -> return false
        }
        return true
    }

    fun show(
        context: Context,
        title: String,
        summary: String,
        eventLines: List<String>,
        tasks: List<Map<String, Any>>,
        hideDetails: Boolean,
        scheduleLabel: String,
        addTaskLabel: String,
        newTaskHint: String,
        payload: String,
    ) {
        ensureChannel(context)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        // --- Build custom content view ---
        // Fall back gracefully if the layout is missing (should not happen in production).
        if (context.resources.getIdentifier("lock_notification", "layout", context.packageName) == 0) {
            android.util.Log.w("LockNotification", "layout/lock_notification not found")
            return
        }

        // Collapsed: Android's own title + summary (a custom view there is
        // clipped at ~48 dp). The rows live in the expanded (big) view.
        val big = buildContentViews(
            context, title, summary, eventLines, tasks, hideDetails,
        )

        // --- Action buttons ---
        // "Schedule": opens the app to the calendar tab (matches plugin format).
        val schedulePi = buildOpenPi(context, payload, SELECT_FG_NOTIFICATION, "schedule", 2001)
        // "Add task": RemoteInput inline reply.
        val addTaskFlags = if (Build.VERSION.SDK_INT >= 31)
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
        else PendingIntent.FLAG_UPDATE_CURRENT
        val addTaskIntent = Intent(context, LockTaskReceiver::class.java).apply {
            action = "com.supercalendar.ADD_TASK"
            putExtra(EXTRA_ACTION_ID, "add_task")
            putExtra(EXTRA_PAYLOAD, payload)
        }
        val addTaskPi = PendingIntent.getBroadcast(context, 2002, addTaskIntent, addTaskFlags)
        val remoteInput = RemoteInput.Builder(REMOTE_INPUT_KEY)
            .setLabel(newTaskHint)
            .build()

        // Tap body → open app.
        val bodyPi = buildOpenPi(context, payload, SELECT_NOTIFICATION, null, 2000)

        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(context.applicationInfo.icon)
            .setContentTitle(title)
            .setContentText(summary)
            .setStyle(NotificationCompat.DecoratedCustomViewStyle())
            .setCustomBigContentView(big)
            .setContentIntent(bodyPi)
            .setOngoing(true)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .addAction(
                NotificationCompat.Action.Builder(0, scheduleLabel, schedulePi).build()
            )
            .addAction(
                NotificationCompat.Action.Builder(0, addTaskLabel, addTaskPi)
                    .addRemoteInput(remoteInput)
                    .build()
            )
            .build()

        nm.notify(NOTIFICATION_ID, notification)
    }

    /** Expanded view: header, event lines and tappable task rows. */
    private fun buildContentViews(
        context: Context,
        title: String,
        summary: String,
        eventLines: List<String>,
        tasks: List<Map<String, Any>>,
        hideDetails: Boolean,
    ): RemoteViews {
        val pkg = context.packageName
        val views = RemoteViews(pkg, context.resources.getIdentifier("lock_notification", "layout", pkg))
        val night = (context.resources.configuration.uiMode and
            android.content.res.Configuration.UI_MODE_NIGHT_MASK) ==
            android.content.res.Configuration.UI_MODE_NIGHT_YES
        val textColor = if (night) 0xFFF1F1F1.toInt() else 0xFF222222.toInt()
        val mutedColor = if (night) 0xFFB0B0B8.toInt() else 0xFF5F5F6A.toInt()

        // Header: the date and the counts stay visible with Hide details (AC-38).
        val titleId = context.resources.getIdentifier("lock_notif_title", "id", pkg)
        val summaryId = context.resources.getIdentifier("lock_notif_summary", "id", pkg)
        views.setTextViewText(titleId, title)
        views.setTextColor(titleId, textColor)
        views.setTextViewText(summaryId, summary)
        views.setTextColor(summaryId, mutedColor)

        val eventsContainerId = context.resources.getIdentifier("lock_notif_events", "id", pkg)
        val tasksContainerId = context.resources.getIdentifier("lock_notif_tasks", "id", pkg)
        val dividerId = context.resources.getIdentifier("lock_notif_divider", "id", pkg)
        views.removeAllViews(eventsContainerId)
        views.removeAllViews(tasksContainerId)

        if (hideDetails) {
            views.setViewVisibility(dividerId, android.view.View.GONE)
            return views
        }
        if (eventLines.isEmpty() && tasks.isEmpty()) {
            views.setViewVisibility(dividerId, android.view.View.GONE)
        }

        // Event lines
        for (line in eventLines) {
            val row = RemoteViews(pkg, context.resources.getIdentifier("lock_notification_event_row", "layout", pkg))
            val textId = context.resources.getIdentifier("lock_notif_event_text", "id", pkg)
            row.setTextViewText(textId, line)
            row.setTextColor(textId, textColor)
            views.addView(eventsContainerId, row)
        }

        // Task rows — each row is a tappable PendingIntent for toggle_task.
        for ((index, task) in tasks.withIndex()) {
            val taskId = task["id"] as? String ?: continue
            val taskTitle = task["title"] as? String ?: continue
            val completed = task["completed"] as? Boolean ?: false

            val row = RemoteViews(pkg, context.resources.getIdentifier("lock_notification_task_row", "layout", pkg))
            val checkId = context.resources.getIdentifier("lock_notif_task_check", "id", pkg)
            val textId = context.resources.getIdentifier("lock_notif_task_text", "id", pkg)

            // Checkbox symbol + optional strikethrough for completed tasks.
            row.setTextViewText(checkId, if (completed) "☑" else "☐")
            row.setTextColor(checkId, textColor)
            val spannable = SpannableString(taskTitle)
            if (completed) {
                spannable.setSpan(StrikethroughSpan(), 0, taskTitle.length, 0)
            }
            row.setTextViewText(textId, spannable)
            row.setTextColor(textId, mutedColor)

            // PendingIntent for tapping this row → LockTaskReceiver.
            val taskPayload = buildPayload(taskId)
            val toggleIntent = Intent(context, LockTaskReceiver::class.java).apply {
                action = "com.supercalendar.TOGGLE_TASK.$index"
                putExtra(EXTRA_ACTION_ID, "toggle_task")
                putExtra(EXTRA_PAYLOAD, taskPayload)
            }
            val flags = if (Build.VERSION.SDK_INT >= 31)
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            else PendingIntent.FLAG_UPDATE_CURRENT
            val pi = PendingIntent.getBroadcast(context, 1000 + index, toggleIntent, flags)
            row.setOnClickPendingIntent(
                context.resources.getIdentifier("lock_notif_task_row", "id", pkg), pi,
            )

            views.addView(tasksContainerId, row)
        }
        return views
    }

    fun hide(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(NOTIFICATION_ID)
    }

    private fun buildPayload(taskId: String): String =
        "{\"type\":\"lock\",\"id\":\"$taskId\"}"

    /**
     * Builds a PendingIntent.getActivity that matches flutter_local_notifications'
     * intent format so Dart's onDidReceiveNotificationResponse fires correctly.
     */
    private fun buildOpenPi(
        context: Context,
        payload: String,
        action: String,
        actionId: String?,
        requestCode: Int,
    ): PendingIntent {
        val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?: Intent(context, MainActivity::class.java)
        launchIntent.action = action
        launchIntent.putExtra(EXTRA_NOTIFICATION_ID, NOTIFICATION_ID)
        launchIntent.putExtra("payload", payload)
        if (actionId != null) launchIntent.putExtra("actionId", actionId)
        launchIntent.flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        val flags = if (Build.VERSION.SDK_INT >= 31)
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        else PendingIntent.FLAG_UPDATE_CURRENT
        return PendingIntent.getActivity(context, requestCode, launchIntent, flags)
    }

    private fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (nm.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Lock screen",
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = "Today's schedule and to-do on the lock screen"
            setSound(null, null)
            enableVibration(false)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        nm.createNotificationChannel(channel)
    }
}

/**
 * Receives toggle_task and add_task intents from the lock screen notification
 * rows and the Add task RemoteInput. Spins up a headless FlutterEngine at
 * `lockScreenActionMain` to process the action (similar to DailyWallpaperJob).
 *
 * Declared in AndroidManifest.xml with exported=false.
 */
class LockTaskReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val actionId = intent.getStringExtra(LockNotification.EXTRA_ACTION_ID) ?: return
        val payload = intent.getStringExtra(LockNotification.EXTRA_PAYLOAD) ?: ""
        // RemoteInput for add_task
        val inputBundle = RemoteInput.getResultsFromIntent(intent)
        val input = inputBundle?.getCharSequence(LockNotification.REMOTE_INPUT_KEY)?.toString()

        val pending = goAsync()
        val main = Handler(Looper.getMainLooper())

        main.post {
            var engine: FlutterEngine? = null
            var channel: MethodChannel? = null
            val timeout = Runnable {
                android.util.Log.w("LockTaskReceiver", "Timeout — destroying engine")
                engine?.destroy()
                engine = null
                pending.finish()
            }
            main.postDelayed(timeout, 9_000)

            try {
                val loader = FlutterInjector.instance().flutterLoader()
                loader.startInitialization(context.applicationContext)
                loader.ensureInitializationComplete(context.applicationContext, null)

                val flutter = FlutterEngine(context.applicationContext)
                engine = flutter

                channel = MethodChannel(flutter.dartExecutor.binaryMessenger, "supercalendar/lock_notification")
                channel!!.setMethodCallHandler { call, result ->
                    when (call.method) {
                        "request" -> result.success(mapOf(
                            "actionId" to actionId,
                            "payload" to payload,
                            "input" to input,
                        ))
                        "done" -> {
                            result.success(null)
                            main.removeCallbacks(timeout)
                            flutter.destroy()
                            engine = null
                            pending.finish()
                        }
                        // show/hide come from _refreshNotifications inside this engine.
                        else -> if (!LockNotification.handle(context, call, result)) result.notImplemented()
                    }
                }

                flutter.dartExecutor.executeDartEntrypoint(
                    DartExecutor.DartEntrypoint(
                        loader.findAppBundlePath(),
                        "lockScreenActionMain",
                    )
                )
            } catch (e: Exception) {
                android.util.Log.w("LockTaskReceiver", "Could not start engine", e)
                main.removeCallbacks(timeout)
                engine?.destroy()
                engine = null
                pending.finish()
            }
        }
    }
}
