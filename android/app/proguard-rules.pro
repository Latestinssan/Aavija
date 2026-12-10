# Keep Aavija entry points & data models intact
-keep class com.aartiq.aavija.MainActivity { *; }
-keep class com.aartiq.aavija.GestureShareService { *; }
-keep class com.aartiq.aavija.BlackoutWidgetProvider { *; }
-keep class com.aartiq.aavija.** { *; }

# MediaPipe Tasks Vision native, JNI, Protobuf & Flogger stack-caller classes
-keep class com.google.mediapipe.** { *; }
-keep class com.google.common.flogger.** { *; }
-keep class com.google.protobuf.** { *; }
-dontwarn com.google.mediapipe.**
-dontwarn com.google.common.flogger.**
-dontwarn com.google.protobuf.**
-dontwarn javax.lang.model.**
-dontwarn com.google.auto.value.**

# BouncyCastle ASN.1 / X.509 builders
-keep class org.bouncycastle.** { *; }
-dontwarn org.bouncycastle.**
-dontwarn javax.naming.**
-dontwarn java.lang.management.**

# Firebase Auth, Google Sign-In & Coroutines
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.errorprone.annotations.**
