import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing, first match wins:
//   1. env RELEASE_KEYSTORE_FILE / _PASSWORD, RELEASE_KEY_ALIAS / _PASSWORD (CI)
//   2. android/key.properties
//   3. ~/.sandeal/keystore.properties (made by the release-key setup script)
// Without any, release builds use the debug key: fine for `flutter run
// --release`, but such APKs can never update a GitHub/Play release.
val keystoreProperties = Properties().apply {
    val env = System.getenv()
    if (!env["RELEASE_KEYSTORE_FILE"].isNullOrBlank()) {
        setProperty("storeFile", env["RELEASE_KEYSTORE_FILE"])
        setProperty("storePassword", env["RELEASE_KEYSTORE_PASSWORD"] ?: "")
        setProperty("keyAlias", env["RELEASE_KEY_ALIAS"] ?: "release")
        setProperty("keyPassword", env["RELEASE_KEY_PASSWORD"] ?: "")
    } else {
        val f = listOf(
            rootProject.file("key.properties"),
            file("${System.getProperty("user.home")}/.sandeal/keystore.properties"),
        ).firstOrNull { it.exists() }
        if (f != null) FileInputStream(f).use { load(it) }
    }
}

android {
    namespace = "vn.sandeal.san_deal"
    // flutter_local_notifications 23 needs 37 to compile; targetSdk stays
    // at Flutter's default (36).
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications schedules with java.time.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "vn.sandeal.sandeal"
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

    signingConfigs {
        if (keystoreProperties.containsKey("storeFile")) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
                ?: signingConfigs.getByName("debug")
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
    // Home-screen widget refresh.
    implementation("androidx.work:work-runtime-ktx:2.10.5")
}
