# Keep kotlinx.serialization generated serializers
-keepattributes *Annotation*, InnerClasses
-dontnote kotlinx.serialization.**
-keepclassmembers class com.muslimassistant.pro.** {
    *** Companion;
}
-keepclasseswithmembers class com.muslimassistant.pro.** {
    kotlinx.serialization.KSerializer serializer(...);
}
