import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.sadaqa.sadaqa_flutter"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications needs java.time on older Androids
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // Same id as the iPhone app. The Kotlin classes stay in com.sadaqa.sadaqa_flutter (namespace).
        // Another Play account cannot reuse this id: `--android-project-arg=appId=...` builds the same app under a new one.
        applicationId = (project.findProperty("appId") as String?) ?: "com.sadaqa.ghars"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Lint crashes on this Windows setup (cross-drive paths); it is a dev-time check only.
    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }

    // Google Play upload key: android/key.properties (never committed) points at the .jks file.
    // Without it the release build falls back to the debug key, which is fine for side-loaded APKs only.
    val keyProps = Properties().apply {
        val f = rootProject.file("key.properties")
        if (f.exists()) f.inputStream().use { load(it) }
    }
    signingConfigs {
        if (keyProps.getProperty("storeFile") != null) {
            create("upload") {
                storeFile = file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("upload") ?: signingConfigs.getByName("debug")
            // Sounds in res/raw and the notification icon are kept by res/raw/keep.xml
            isMinifyEnabled = true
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // LateNotificationGate reads flutter_local_notifications' notification JSON with the plugin's own Gson
    // (an `implementation` dependency of the plugin, so not on the app's compile path; the plugin ships it).
    compileOnly("com.google.code.gson:gson:2.12.0")
    // v1.63: asks Google Play whether a newer version is out (UpdateCheck.kt).
    implementation("com.google.android.play:app-update:2.1.0")
}
