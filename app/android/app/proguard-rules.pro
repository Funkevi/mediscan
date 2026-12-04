# ML Kit text recognition: MediScan only bundles the Latin model. The plugin
# references the optional Chinese/Devanagari/Japanese/Korean recognisers,
# which are not on the classpath, so tell R8 not to fail on them.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
