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
                        .putString(
                            OrtoniWalletWidgetProvider.KEY_PENDING,
                            call.argument<String>("pendingText") ?: "Open app"
                        )
                        .putString(
                            OrtoniWalletWidgetProvider.KEY_NEXT_DUE,
                            call.argument<String>("nextDueText") ?: ""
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
