# Flutter & Aza Market R8/ProGuard publishing rules
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class com.azamarket.aza_dashboard.** { *; }

# Geolocator & Google Play Services location callbacks
-keep class com.baseflow.geolocator.** { *; }
-keep class com.google.android.gms.location.** { *; }
-dontwarn com.google.android.gms.**

# Share Plus FileProvider
-keep class dev.fluttercommunity.plus.share.** { *; }
