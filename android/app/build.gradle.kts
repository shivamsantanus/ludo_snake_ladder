plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.tristech.boardgames"
    // Pinned to 36 (not flutter.compileSdkVersion=33): the audioplayers and
    // vibration plugins' AndroidX deps require compiling against API 36.
    // targetSdk/minSdk still follow Flutter's defaults.
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.tristech.boardgames"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // google_mobile_ads requires API 23+; Flutter's default can be lower.
        minSdk = maxOf(flutter.minSdkVersion, 23)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")

            // R8/minification is OFF for release. AGP 9 enables R8 by default,
            // and it strips WorkManager's Room database classes (pulled in
            // transitively by google_mobile_ads / Play Services Ads for its
            // offline ad-ping worker). That made the release APK crash on launch
            // with "Failed to create an instance of androidx.work.impl.WorkDatabase"
            // (androidx.startup.InitializationProvider) on every device, while
            // debug builds — which never run R8 — worked fine. A Flutter app's
            // real code lives in libapp.so (Dart, untouched by R8), so shrinking
            // only the thin Java/Kotlin layer saves ~1-2MB and isn't worth the
            // breakage. If re-enabling later, add keep rules for androidx.work.**
            // / androidx.room.** and re-test a release build on a device.
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
