package com.jatranova.jatra_nova

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var notificationsChannel: MethodChannel? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingTapPayload: Map<String, String>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pendingTapPayload = extractTapPayload(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val payload = extractTapPayload(intent) ?: return
        val channel = notificationsChannel
        if (channel != null) {
            channel.invokeMethod(METHOD_ON_NOTIFICATION_TAPPED, payload)
        } else {
            pendingTapPayload = payload
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SCREEN_PROTECTION_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                METHOD_ENABLE_PROTECTION -> setScreenProtectionEnabled(true, result)
                METHOD_DISABLE_PROTECTION -> setScreenProtectionEnabled(false, result)
                else -> result.notImplemented()
            }
        }

        val notifChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            JOURNEY_NOTIFICATIONS_CHANNEL,
        )
        notificationsChannel = notifChannel
        notifChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                METHOD_IS_PERMISSION_GRANTED -> {
                    result.success(isNotificationPermissionGranted())
                }
                METHOD_REQUEST_PERMISSION -> {
                    requestNotificationPermission(result)
                }
                METHOD_SHOW_NOTIFICATION -> {
                    handleShowNotification(call.arguments, result)
                }
                METHOD_CONSUME_INITIAL_TAP -> {
                    val payload = pendingTapPayload
                    pendingTapPayload = null
                    result.success(payload)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun setScreenProtectionEnabled(
        enabled: Boolean,
        result: MethodChannel.Result,
    ) {
        val activityWindow = window
        if (activityWindow == null) {
            result.error("NO_WINDOW", "Activity window is unavailable", null)
            return
        }
        if (enabled) {
            activityWindow.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            activityWindow.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
        result.success(true)
    }

    private fun isNotificationPermissionGranted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            return true
        }
        return checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            isNotificationPermissionGranted()
        ) {
            result.success(true)
            return
        }
        pendingPermissionResult?.success(false)
        pendingPermissionResult = result
        requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQUEST_CODE_POST_NOTIFICATIONS,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_CODE_POST_NOTIFICATIONS) {
            val callback = pendingPermissionResult
            pendingPermissionResult = null
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            callback?.success(granted)
        }
    }

    private fun handleShowNotification(
        rawArgs: Any?,
        result: MethodChannel.Result,
    ) {
        if (!isNotificationPermissionGranted()) {
            result.success(false)
            return
        }
        val args = rawArgs as? Map<*, *>
        if (args == null) {
            result.error("INVALID_ARGS", "Notification arguments missing", null)
            return
        }
        val id = (args["id"] as? Number)?.toInt() ?: 0
        val ticketNumber = (args["ticketNumber"] as? String)?.trim().orEmpty()
        val tapId = (args["tapId"] as? String)?.trim().orEmpty()
        val title = (args["title"] as? String)?.trim().orEmpty()
        val body = (args["body"] as? String)?.trim().orEmpty()
        val channelName = (args["channelName"] as? String)?.trim()
            ?.takeIf { it.isNotEmpty() }
            ?: DEFAULT_CHANNEL_NAME
        val channelDescription = (args["channelDescription"] as? String)?.trim().orEmpty()

        if (ticketNumber.isEmpty() || title.isEmpty() || body.isEmpty()) {
            result.error("INVALID_ARGS", "Required notification fields missing", null)
            return
        }

        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        if (manager == null) {
            result.success(false)
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                JOURNEY_NOTIFICATION_CHANNEL_ID,
                channelName,
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = channelDescription
            }
            manager.createNotificationChannel(channel)
        }

        val tapIntent = Intent(this, MainActivity::class.java).apply {
            action = ACTION_OPEN_JOURNEY_TRACKING
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_TICKET_NUMBER, ticketNumber)
            putExtra(EXTRA_TAP_ID, tapId)
        }

        val pendingIntentFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            id,
            tapIntent,
            pendingIntentFlags,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, JOURNEY_NOTIFICATION_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        val notification = builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        manager.notify(id, notification)
        result.success(true)
    }

    private fun extractTapPayload(launchIntent: Intent?): Map<String, String>? {
        if (launchIntent?.action != ACTION_OPEN_JOURNEY_TRACKING) {
            return null
        }
        val ticketNumber = launchIntent.getStringExtra(EXTRA_TICKET_NUMBER)?.trim().orEmpty()
        if (ticketNumber.isEmpty()) {
            return null
        }
        val tapId = launchIntent.getStringExtra(EXTRA_TAP_ID)?.trim().orEmpty()
        launchIntent.removeExtra(EXTRA_TICKET_NUMBER)
        launchIntent.removeExtra(EXTRA_TAP_ID)
        launchIntent.action = null
        return mapOf(
            "ticketNumber" to ticketNumber,
            "tapId" to tapId.ifEmpty { "tap:$ticketNumber" },
        )
    }

    private companion object {
        const val SCREEN_PROTECTION_CHANNEL =
            "com.jatranova.jatra_nova/screen_protection"
        const val METHOD_ENABLE_PROTECTION = "enableProtection"
        const val METHOD_DISABLE_PROTECTION = "disableProtection"

        const val JOURNEY_NOTIFICATIONS_CHANNEL =
            "com.jatranova.jatra_nova/journey_notifications"
        const val METHOD_IS_PERMISSION_GRANTED = "isPermissionGranted"
        const val METHOD_REQUEST_PERMISSION = "requestPermission"
        const val METHOD_SHOW_NOTIFICATION = "showNotification"
        const val METHOD_CONSUME_INITIAL_TAP = "consumeInitialTapPayload"
        const val METHOD_ON_NOTIFICATION_TAPPED = "onNotificationTapped"

        const val JOURNEY_NOTIFICATION_CHANNEL_ID = "journey_tracking_updates"
        const val DEFAULT_CHANNEL_NAME = "Journey Tracking Alerts"
        const val ACTION_OPEN_JOURNEY_TRACKING =
            "com.jatranova.jatra_nova.OPEN_JOURNEY_TRACKING"
        const val EXTRA_TICKET_NUMBER = "journey_tracking_ticket_number"
        const val EXTRA_TAP_ID = "journey_tracking_tap_id"
        const val REQUEST_CODE_POST_NOTIFICATIONS = 9104
    }
}
