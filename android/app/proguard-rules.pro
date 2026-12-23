# flutter_local_notifications uses Gson with TypeToken to serialize scheduled
# notifications. R8 strips generic signatures by default, which breaks TypeToken.
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keep class com.dexterous.** { *; }

# Home screen widgets: Glance creates ActionCallbacks (Done / un-tick) by name
# with their no-argument constructor. Glance's own rule keeps the class but
# not the constructor, so in release builds the tap silently did nothing.
-keep class * implements androidx.glance.appwidget.action.ActionCallback {
    public <init>();
}
