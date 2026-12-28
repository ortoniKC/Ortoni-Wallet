# Keep Ortoni Wallet AppWidgetProvider and MainActivity bridge
-keep class com.letcode.in.OrtoniWalletWidgetProvider { *; }
-keep class com.letcode.in.MainActivity { *; }

# Keep flutter_local_notifications Gson / serialization models and receivers
-keep class com.dexterous.** { *; }

# Keep androidx.biometric / local_auth reflection hooks
-keep class androidx.biometric.** { *; }

# Keep share_plus FileProvider
-keep class dev.fluttercommunity.plus.share.** { *; }

# Keep package_info_plus
-keep class dev.fluttercommunity.plus.packageinfo.** { *; }
