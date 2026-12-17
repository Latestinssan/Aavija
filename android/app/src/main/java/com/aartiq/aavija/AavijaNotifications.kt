package com.aartiq.aavija

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import java.util.concurrent.atomic.AtomicInteger

/**
 * Central notification helper for Aavija file transfers (sent, received, queued, failed).
 *
 * The channel is silent so it does not clash with [AavijaSounds.transferComplete].
 */
object AavijaNotifications {

    private const val TAG = "AavijaNotifications"
    private const val CHANNEL_ID = "aavija_transfers"
    private val nextId = AtomicInteger(5000)

    private fun ensureChannel(context: Context): NotificationManager {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            if (manager.getNotificationChannel(CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "File Transfers",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = "Notifications when files are sent, queued, or received"
                    setSound(null, null)
                    enableVibration(true)
                }
                manager.createNotificationChannel(channel)
            }
        }
        return manager
    }

    fun notifyFileReceived(
        context: Context,
        uri: Uri?,
        filename: String,
        fromDevice: String? = null,
    ) {
        runCatching {
            val manager = ensureChannel(context)
            val intent = Intent(context, MainActivity::class.java).apply {
                if (uri != null && ReceivedFiles.isImageFile(filename)) {
                    putExtra("show_image_uri", uri.toString())
                    putExtra("show_image_name", filename)
                }
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pending = PendingIntent.getActivity(
                context,
                nextId.incrementAndGet(),
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val subtitle = if (!fromDevice.isNullOrBlank()) {
                "Received $filename from $fromDevice"
            } else {
                "Received $filename • Saved to ${ReceivedFiles.DISPLAY_FOLDER}"
            }

            val builder = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_stat_gesture)
                .setContentTitle("Aavija • File Received")
                .setContentText(subtitle)
                .setContentIntent(pending)
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)

            if (uri != null && ReceivedFiles.isImageFile(filename)) {
                val bitmap = runCatching {
                    context.contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it) }
                }.getOrNull()
                if (bitmap != null) {
                    builder.setStyle(NotificationCompat.BigPictureStyle().bigPicture(bitmap))
                }
            }

            manager.notify(nextId.incrementAndGet(), builder.build())
        }.onFailure { e ->
            Log.w(TAG, "notifyFileReceived skipped: ${e.message}")
        }
    }

    fun notifyFileSent(context: Context, filename: String, toDevice: String) {
        runCatching {
            val manager = ensureChannel(context)
            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pending = PendingIntent.getActivity(
                context,
                nextId.incrementAndGet(),
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val builder = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_stat_gesture)
                .setContentTitle("Aavija • File Sent")
                .setContentText("Sent $filename to $toDevice")
                .setContentIntent(pending)
                .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                .setAutoCancel(true)

            manager.notify(nextId.incrementAndGet(), builder.build())
        }.onFailure { e ->
            Log.w(TAG, "notifyFileSent skipped: ${e.message}")
        }
    }

    fun notifyFileQueued(context: Context, filename: String, toDevice: String) {
        runCatching {
            val manager = ensureChannel(context)
            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pending = PendingIntent.getActivity(
                context,
                nextId.incrementAndGet(),
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val builder = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_stat_gesture)
                .setContentTitle("Aavija • Queued ($toDevice offline)")
                .setContentText("$filename will send automatically when $toDevice reconnects")
                .setContentIntent(pending)
                .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                .setAutoCancel(true)

            manager.notify(nextId.incrementAndGet(), builder.build())
        }.onFailure { e ->
            Log.w(TAG, "notifyFileQueued skipped: ${e.message}")
        }
    }

    fun notifyTransferFailed(context: Context, filename: String, reason: String) {
        runCatching {
            val manager = ensureChannel(context)
            val builder = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_stat_gesture)
                .setContentTitle("Aavija • Transfer Failed")
                .setContentText("$filename: $reason")
                .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                .setAutoCancel(true)

            manager.notify(nextId.incrementAndGet(), builder.build())
        }.onFailure { e ->
            Log.w(TAG, "notifyTransferFailed skipped: ${e.message}")
        }
    }
}
