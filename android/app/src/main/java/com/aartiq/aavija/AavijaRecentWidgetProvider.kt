package com.aartiq.aavija

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/**
 * Translucent glassmorphic home-screen widget displaying the latest transfer
 * and its live file status (Available / Deleted / Moved / Queued).
 */
class AavijaRecentWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val runtime = AavijaRuntime.get(context)
        val latest = runtime.historyStore.records.value.firstOrNull()
        val queuedCount = runtime.pendingOutbox.items.value.size

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_recent)

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pending = PendingIntent.getActivity(
                context,
                appWidgetId + 100,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_recent_root, pending)

            if (queuedCount > 0) {
                views.setTextViewText(R.id.widget_badge, "$queuedCount Queued")
            } else {
                views.setTextViewText(R.id.widget_badge, "Wi-Fi Ready")
            }

            if (latest != null) {
                val status = runtime.historyStore.resolveStatus(latest).label
                val dir = if (latest.direction == TransferHistoryStore.Direction.SENT) "↑ Sent" else "↓ Received"
                views.setTextViewText(R.id.widget_recent_title, "$dir: ${latest.fileName}")
                views.setTextViewText(R.id.widget_recent_subtitle, "${latest.peerName} • $status")
            } else {
                views.setTextViewText(R.id.widget_recent_title, "No recent transfers")
                views.setTextViewText(R.id.widget_recent_subtitle, "Tap to open Aavija or share a file")
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
