# Keep SQLCipher JNI classes intact in release builds.
-keep class net.sqlcipher.** { *; }
-keep class net.sqlcipher.database.** { *; }
