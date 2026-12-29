package com.letcode.`in`

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Bundle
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

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        updateWidgetView(context, appWidgetManager, appWidgetId)
    }

    companion object {
        const val PREFS_NAME = "ortoni_wallet_widget"
        const val KEY_MONTH = "month_label"
        const val KEY_BALANCE_LABEL = "balance_label"
        const val KEY_BALANCE = "balance_text"
        const val KEY_IS_OVER_BUDGET = "is_over_budget"
        const val KEY_UTIL_PERCENT = "utilization_percent"
        const val KEY_USED_PILL = "used_pill_text"
        const val KEY_PENDING = "pending_text"
        const val KEY_PAID_SUMMARY = "paid_summary_text"
        const val KEY_NEXT_DUE = "next_due_text"
        const val KEY_IS_NEXT_DUE_URGENT = "is_next_due_urgent"
        const val KEY_HAS_GOAL = "has_goal"
        const val KEY_GOAL_NAME = "goal_name"
        const val KEY_GOAL_PERCENT = "goal_progress_percent"
        const val KEY_GOAL_AMOUNTS = "goal_amount_text"
        const val KEY_GOAL_PERCENT_TEXT = "goal_percent_text"
        const val KEY_IS_HIDDEN = "is_hidden"
        const val EXTRA_LAUNCH_ACTION = "launch_action"

        private const val EXPANDED_MIN_HEIGHT_DP = 170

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

        private fun buildActionIntent(
            context: Context,
            requestCode: Int,
            action: String
        ): PendingIntent {
            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(EXTRA_LAUNCH_ACTION, action)
            }
            return PendingIntent.getActivity(
                context,
                requestCode,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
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
            val isOverBudget = prefs.getBoolean(KEY_IS_OVER_BUDGET, false)
            val utilPercent = prefs.getInt(KEY_UTIL_PERCENT, 0).coerceIn(0, 100)
            val usedPillText = prefs.getString(KEY_USED_PILL, "••% used") ?: "••% used"
            val pending = prefs.getString(KEY_PENDING, "Open app") ?: "Open app"
            val paidSummary = prefs.getString(KEY_PAID_SUMMARY, "") ?: ""
            val nextDue = prefs.getString(KEY_NEXT_DUE, "") ?: ""
            val isNextDueUrgent = prefs.getBoolean(KEY_IS_NEXT_DUE_URGENT, false)
            val hasGoal = prefs.getBoolean(KEY_HAS_GOAL, false)
            val goalName = prefs.getString(KEY_GOAL_NAME, "") ?: ""
            val goalPercent = prefs.getInt(KEY_GOAL_PERCENT, 0).coerceIn(0, 100)
            val goalAmounts = prefs.getString(KEY_GOAL_AMOUNTS, "") ?: ""
            val goalPercentText = prefs.getString(KEY_GOAL_PERCENT_TEXT, "") ?: ""
            val isHidden = prefs.getBoolean(KEY_IS_HIDDEN, true)

            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minHeightDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
            val showGoal = minHeightDp >= EXPANDED_MIN_HEIGHT_DP && hasGoal && !isHidden

            val views = RemoteViews(context.packageName, R.layout.ortoni_wallet_widget)

            // Surface theme: Matte Obsidian vs Over-Budget Rose
            views.setInt(
                R.id.widget_root,
                "setBackgroundResource",
                if (isOverBudget) R.drawable.widget_bg_over_budget else R.drawable.widget_bg
            )

            // Header
            views.setTextViewText(R.id.widget_brand_month, "ORTONI WALLET • $month")
            views.setTextViewText(R.id.widget_used_pill, usedPillText)
            views.setInt(
                R.id.widget_used_pill,
                "setBackgroundResource",
                if (isOverBudget) R.drawable.widget_pill_rose else R.drawable.widget_pill_teal
            )
            views.setTextColor(
                R.id.widget_used_pill,
                Color.parseColor(if (isOverBudget) "#FDA4AF" else "#5EEAD4")
            )
            views.setImageViewResource(
                R.id.widget_eye_btn,
                if (isHidden) R.drawable.ic_widget_eye_off else R.drawable.ic_widget_eye
            )

            // Balance + Utilization bar (zeroed when hidden)
            views.setTextViewText(R.id.widget_balance_label, balanceLabel)
            views.setTextViewText(R.id.widget_balance, balance)
            val barProgress = if (isHidden) 0 else utilPercent
            if (isOverBudget) {
                views.setViewVisibility(R.id.widget_util_bar_teal, View.GONE)
                views.setViewVisibility(R.id.widget_util_bar_rose, View.VISIBLE)
                views.setProgressBar(R.id.widget_util_bar_rose, 100, barProgress, false)
            } else {
                views.setViewVisibility(R.id.widget_util_bar_rose, View.GONE)
                views.setViewVisibility(R.id.widget_util_bar_teal, View.VISIBLE)
                views.setProgressBar(R.id.widget_util_bar_teal, 100, barProgress, false)
            }

            // Pending status & highlighted Next Due pill
            views.setTextViewText(R.id.widget_pending, pending)
            views.setTextColor(
                R.id.widget_pending,
                Color.parseColor(if (isOverBudget) "#FDA4AF" else "#5EEAD4")
            )
            if (paidSummary.isNotBlank()) {
                views.setTextViewText(R.id.widget_paid_summary, paidSummary)
                views.setViewVisibility(R.id.widget_paid_summary, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.widget_paid_summary, View.GONE)
            }

            if (nextDue.isNotBlank()) {
                views.setTextViewText(R.id.widget_next_due_pill, nextDue)
                views.setInt(
                    R.id.widget_next_due_pill,
                    "setBackgroundResource",
                    if (isNextDueUrgent) R.drawable.widget_pill_rose else R.drawable.widget_pill_subtle
                )
                views.setTextColor(
                    R.id.widget_next_due_pill,
                    Color.parseColor(if (isNextDueUrgent) "#FDA4AF" else "#E2E8F0")
                )
                views.setViewVisibility(R.id.widget_next_due_pill, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.widget_next_due_pill, View.GONE)
            }

            // Expanded Savings Goal Section (only 4x3+ when goal exists and visible)
            if (showGoal) {
                views.setTextViewText(R.id.widget_goal_name, goalName)
                views.setTextViewText(R.id.widget_goal_percent, goalPercentText)
                views.setTextViewText(R.id.widget_goal_amounts, goalAmounts)
                views.setProgressBar(R.id.widget_goal_bar, 100, goalPercent, false)
                views.setViewVisibility(R.id.widget_goal_container, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.widget_goal_container, View.GONE)
            }

            // Click actions (unique request codes so extras never collide)
            val openExpenses = buildActionIntent(context, 0, "expenses")
            views.setOnClickPendingIntent(R.id.widget_root, openExpenses)
            views.setOnClickPendingIntent(R.id.widget_body_tap_area, openExpenses)
            views.setOnClickPendingIntent(
                R.id.widget_eye_btn,
                buildActionIntent(context, 1, "toggle_privacy")
            )
            views.setOnClickPendingIntent(
                R.id.widget_action_pending,
                buildActionIntent(context, 2, "expenses_pending")
            )
            views.setOnClickPendingIntent(
                R.id.widget_action_rewards,
                buildActionIntent(context, 3, "rewards")
            )
            views.setOnClickPendingIntent(
                R.id.widget_action_insights,
                buildActionIntent(context, 4, "insights")
            )

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
