# Simpan atribut generik untuk Gson TypeToken (diperlukan oleh flutter_local_notifications pada build release R8)
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes EnclosingMethod
-keepattributes InnerClasses

# Gson & TypeToken (mengelakkan java.lang.RuntimeException: Missing type parameter)
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keep public class * implements java.lang.reflect.Type
-keep class com.google.gson.** { *; }

# Flutter Local Notifications plugin & model jadual
-keep class com.dexterous.** { *; }
-dontwarn com.dexterous.**

# Widget Skrin Utama MySolat (Android AppWidget & MethodChannel)
-keep class my.noorsolat.noor_solat.** { *; }
