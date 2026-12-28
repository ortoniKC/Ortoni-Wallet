package com.letcode.`in`

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews

class OrtoniWalletWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateWidgetView(context, appWidgetManager, appWidgetId)
        }
    }

    companion object {
        const val PREFS_NAME = "ortoni_wallet_widget"
        const val KEY_MONTH = "month_label"
        const val KEY_BALANCE_LABEL = "balance_label"
        const val KEY_BALANCE = "balance_text"
        const val KEY_PENDING = "pending_text"
        const val KEY_NEXT_DUE = "next_due_text"
        const val EXTRA_LAUNCH_ACTION = "launch_action"

        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, OrtoniWalletWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            if (ids.isNotEmpty()) {
                for (id in ids) {
                    updateWidgetView(context, manager, id)
                }
            }
        }

        private fun updateWidgetView(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val month = prefs.getString(KEY_MONTH, "THIS MONTH") ?: "THIS MONTH"
            val balanceLabel = prefs.getString(KEY_BALANCE_LABEL, "Remaining Balance")
                ?: "Remaining Balance"
            val balance = prefs.getString(KEY_BALANCE, "₹••••") ?: "₹••••"
            val pending = prefs.getString(KEY_PENDING, "Open app") ?: "Open app"
            val nextDue = prefs.getString(KEY_NEXT_DUE, "") ?: ""

            val views = RemoteViews(context.packageName, R.layout.ortoni_wallet_widget)
            views.setTextViewText(R.id.widget_month, month)
            views.setTextViewText(R.id.widget_balance_label, balanceLabel)
            views.setTextViewText(R.id.widget_balance, balance)
            views.setTextViewText(R.id.widget_pending, pending)
            if (nextDue.isNotBlank()) {
                views.setTextViewText(R.id.widget_next_due, nextDue)
                views.setViewVisibility(R.id.widget_next_due, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.widget_next_due, View.GONE)
            }

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(EXTRA_LAUNCH_ACTION, "expenses")
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                0,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
