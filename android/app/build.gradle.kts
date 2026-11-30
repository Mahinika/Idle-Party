import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Sideload builds set IDLE_TEST_PACKAGE=1 so the APK is com.idleparty.app.test
// ("Idle Party Test") and can sit beside the Play install. Play builds leave
// the variable unset. Firebase needs a matching client in google-services.json
// (see docs/ANALYTICS.md).
val idleTestPackage = System.getenv("IDLE_TEST_PACKAGE") == "1"

// When Firebase Console config is present (see docs/PLAY_STORE.md). The Gradle
// plugin picks the client whose package_name matches applicationId.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
    apply(plugin = "com.google.firebase.crashlytics")
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

// Test-package sideload key only. Never used for Play (IDLE_TEST_PACKAGE unset).
val testKeystorePropertiesFile = rootProject.file("test-key.properties")
val testKeystoreProperties = Properties()
val hasTestKeystore = idleTestPackage && testKeystorePropertiesFile.exists()
if (hasTestKeystore) {
    testKeystoreProperties.load(FileInputStream(testKeystorePropertiesFile))
}

val admobProperties = Properties()
val admobPropertiesFile = rootProject.file("admob.properties")
if (admobPropertiesFile.exists()) {
    admobProperties.load(FileInputStream(admobPropertiesFile))
}

android {
    namespace = "com.idleparty.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    flavorDimensions += "dist"
    productFlavors {
        create("prod") {
            dimension = "dist"
        }
        create("capture") {
            dimension = "dist"
            applicationIdSuffix = ".capture"
            manifestPlaceholders["appLabel"] = "Idle Party Capture"
        }
    }

    defaultConfig {
        applicationId = if (idleTestPackage) "com.idleparty.app.test" else "com.idleparty.app"
        manifestPlaceholders["appLabel"] = if (idleTestPackage) "Idle Party Test" else "Idle Party"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
        // Live Idle Party AdMob app id; override via android/admob.properties.
        val admobAppId = (admobProperties["admobAppId"] as String?)
            ?: (project.findProperty("admobAppId") as String?)
            ?: System.getenv("ADMOB_APP_ID")
            ?: "ca-app-pub-4980376195917009~4491640230"
        manifestPlaceholders["admobAppId"] = admobAppId
    }

    signingConfigs {
        if (hasTestKeystore) {
            create("test") {
                keyAlias = testKeystoreProperties["keyAlias"] as String
                keyPassword = testKeystoreProperties["keyPassword"] as String
                storeFile = file(testKeystoreProperties["storeFile"] as String)
                storePassword = testKeystoreProperties["storePassword"] as String
            }
        }
        if (hasReleaseKeystore) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    productFlavors.named("capture") {
        signingConfig = signingConfigs.getByName("debug")
    }
    if (hasTestKeystore) {
        productFlavors.named("capture") {
            signingConfig = signingConfigs.getByName("test")
        }
    }

    buildTypes {
        release {
            // Play's R8 recommendation. Flutter embedding keep-rules live in proguard-rules.pro.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            // Play reads these from the AAB. Dart stays un-obfuscated.
            ndk {
                debugSymbolLevel = "FULL"
            }
            // Test package uses test-key.properties when present. Play builds
            // never set IDLE_TEST_PACKAGE, so they still use key.properties or debug.
            signingConfig = when {
                hasTestKeystore -> signingConfigs.getByName("test")
                hasReleaseKeystore -> signingConfigs.getByName("release")
                else -> signingConfigs.getByName("debug")
            }
        }
    }
}

// Capture flavor has no Firebase client; never run Google Services on it.
gradle.taskGraph.whenReady {
    allTasks.forEach { task ->
        val name = task.name
        if (name.contains("Capture", ignoreCase = true) &&
            (name.contains("GoogleServices", ignoreCase = true) ||
                name.contains("Crashlytics", ignoreCase = true))) {
            task.enabled = false
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // Same Play Games client as games_services. Used to page past the 25-score cap.
    implementation("com.google.android.gms:play-services-games-v2:21.0.0")
}
