# flutter_local_notifications uses Gson with TypeToken to serialize scheduled
# notifications. R8 strips generic signatures by default, which breaks TypeToken.
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keep class com.dexterous.** { *; }
