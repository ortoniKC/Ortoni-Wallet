package com.letcode.`in`

import android.content.Context
import android.content.Intent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {

    private var bridgeChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_NAME
        )
        bridgeChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWidget" -> {
                    val prefs = getSharedPreferences(
                        OrtoniWalletWidgetProvider.PREFS_NAME,
                        Context.MODE_PRIVATE
                    )
                    prefs.edit()
                        .putString(
                            OrtoniWalletWidgetProvider.KEY_MONTH,
                            call.argument<String>("monthLabel") ?: "THIS MONTH"
                        )
                        .putString(
                            OrtoniWalletWidgetProvider.KEY_BALANCE_LABEL,
                            call.argument<String>("balanceLabel") ?: "Remaining Balance"
                        )
                        .putString(
                            OrtoniWalletWidgetProvider.KEY_BALANCE,
                            call.argument<String>("balanceText") ?: "₹••••"
                        )
                        .putBoolean(
                            OrtoniWalletWidgetProvider.KEY_IS_OVER_BUDGET,
                            call.argument<Boolean>("isOverBudget") ?: false
                        )
                        .putInt(
                            OrtoniWalletWidgetProvider.KEY_UTIL_PERCENT,
                            call.argument<Int>("utilizationPercent") ?: 0
                        )
                        .putString(
                            OrtoniWalletWidgetProvider.KEY_USED_PILL,
                            call.argument<String>("usedPillText") ?: "••% used"
                        )
                        .putString(
                            OrtoniWalletWidgetProvider.KEY_PENDING,
                            call.argument<String>("pendingText") ?: "Open app"
                        )
                        .putString(
                            OrtoniWalletWidgetProvider.KEY_PAID_SUMMARY,
                            call.argument<String>("paidSummaryText") ?: ""
                        )
                        .putString(
                            OrtoniWalletWidgetProvider.KEY_NEXT_DUE,
                            call.argument<String>("nextDueText") ?: ""
                        )
                        .putBoolean(
                            OrtoniWalletWidgetProvider.KEY_IS_NEXT_DUE_URGENT,
                            call.argument<Boolean>("isNextDueUrgent") ?: false
                        )
                        .putBoolean(
                            OrtoniWalletWidgetProvider.KEY_HAS_GOAL,
                            call.argument<Boolean>("hasGoal") ?: false
                        )
                        .putString(
                            OrtoniWalletWidgetProvider.KEY_GOAL_NAME,
                            call.argument<String>("goalName") ?: ""
                        )
                        .putInt(
                            OrtoniWalletWidgetProvider.KEY_GOAL_PERCENT,
                            call.argument<Int>("goalProgressPercent") ?: 0
                        )
                        .putString(
                            OrtoniWalletWidgetProvider.KEY_GOAL_AMOUNTS,
                            call.argument<String>("goalAmountText") ?: ""
                        )
                        .putString(
                            OrtoniWalletWidgetProvider.KEY_GOAL_PERCENT_TEXT,
                            call.argument<String>("goalPercentText") ?: ""
                        )
                        .putBoolean(
                            OrtoniWalletWidgetProvider.KEY_IS_HIDDEN,
                            call.argument<Boolean>("isHidden") ?: true
                        )
                        .apply()
                    OrtoniWalletWidgetProvider.refreshAll(this)
                    result.success(null)
                }

                "getInitialLaunchAction" -> {
                    val action = intent?.getStringExtra(
                        OrtoniWalletWidgetProvider.EXTRA_LAUNCH_ACTION
                    )
                    intent?.removeExtra(OrtoniWalletWidgetProvider.EXTRA_LAUNCH_ACTION)
                    result.success(action)
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val action = intent.getStringExtra(OrtoniWalletWidgetProvider.EXTRA_LAUNCH_ACTION)
        if (!action.isNullOrBlank()) {
            intent.removeExtra(OrtoniWalletWidgetProvider.EXTRA_LAUNCH_ACTION)
            bridgeChannel?.invokeMethod("onLaunchAction", action)
        }
    }

    companion object {
        private const val CHANNEL_NAME = "com.letcode.in/android_bridge"
    }
}
