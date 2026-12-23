plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseStoreFile = System.getenv("RELEASE_STORE_FILE")
val releaseStorePassword = System.getenv("RELEASE_STORE_PASSWORD")
val releaseKeyAlias = System.getenv("RELEASE_KEY_ALIAS")
val releaseKeyPassword = System.getenv("RELEASE_KEY_PASSWORD")
val missingReleaseSigning = buildList {
    if (releaseStoreFile.isNullOrEmpty()) add("RELEASE_STORE_FILE")
    if (releaseStorePassword.isNullOrEmpty()) add("RELEASE_STORE_PASSWORD")
    if (releaseKeyAlias.isNullOrEmpty()) add("RELEASE_KEY_ALIAS")
    if (releaseKeyPassword.isNullOrEmpty()) add("RELEASE_KEY_PASSWORD")
}
val allowDebugReleaseSigning = System.getenv("ALLOW_DEBUG_RELEASE_SIGNING")
    .equals("true", ignoreCase = true)

android {
    namespace = "com.motherindia.foodshop.mother_india_mobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.motherindia.foodshop.mother_india_mobile"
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
        getByName("debug") {
            // Pinned to a project-local keystore whose SHA-1 is the one registered
            // on the Firebase Android app. Without this, Gradle creates a debug
            // keystore under the current HOME, so the APK certificate does not
            // match Firebase and Google Sign-In fails.
            storeFile = rootProject.file("debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
        create("release") {
            // GitHub Actions supplies these from repository secrets. Local
            // release builds can supply the same variables in the shell.
            if (missingReleaseSigning.isEmpty()) {
                storeFile = rootProject.file(releaseStoreFile!!)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            // Never silently fall back to the debug key: an APK signed with the
            // debug certificate cannot install in place over a published release.
            // ALLOW_DEBUG_RELEASE_SIGNING=true is the explicit local-only opt-out
            // for testing a release build with the pinned debug key.
            signingConfig = when {
                missingReleaseSigning.isEmpty() -> signingConfigs.getByName("release")
                allowDebugReleaseSigning -> signingConfigs.getByName("debug")
                else -> null
            }
        }
    }
}

// Fail only when a release task is actually requested, so `flutter run`
// (debug) still works on a machine without release signing credentials.
gradle.taskGraph.whenReady {
    val hasReleaseTask = allTasks.any { it.name.contains("Release", ignoreCase = true) }
    if (hasReleaseTask && missingReleaseSigning.isNotEmpty() && !allowDebugReleaseSigning) {
        throw GradleException(
            "Release builds must be signed with the Mother India release keystore. " +
                "Missing ${missingReleaseSigning.joinToString(", ")}. " +
                "Set all four RELEASE_* variables, or set ALLOW_DEBUG_RELEASE_SIGNING=true " +
                "for a local debug-key build that must never be published.",
        )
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
    // Required by flutter_local_notifications for foreground notification banners.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // FileProvider for handing downloaded update APKs to the system installer.
    implementation("androidx.core:core:1.17.0")
}
