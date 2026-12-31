import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// AdMob application id for the manifest placeholder. The real id arrives from
// CI (ADMOB_APP_ID_ANDROID); the Google test app id is only the fallback so a
// proof build can start the SDK. Store builds inject the real id, and the Dart
// side still refuses to request an ad unless the unit ids are real too.
val pinnedAdmobAppId = "ca-app-pub-1953373847953177~9784639918"
val admobAppId: String = pinnedAdmobAppId.takeIf { System.getenv("ALLOW_TEST_ADMOB") != "true" } ?:
    (System.getenv("ADMOB_APP_ID_ANDROID")
        ?: (project.findProperty("ADMOB_APP_ID_ANDROID") as String?))
        ?.trim()
        ?.takeIf { it.startsWith("ca-app-pub-") && !it.startsWith("ca-app-pub-3940256099942544") }
        ?: run {
                // Conditional on purpose. Twenty-five apps in this fleet have no AdMob record
                // yet, so a missing id there would stop every build of every variant with nothing
                // to put in its place; the test publisher is what lets those apps build at all.
                // Where the repo carries its own id the fallback is gone and a missing id throws.
                // Google's test publisher is only ever a debug or proof fallback. A release
                // build that resolves to it ships test ads, earns nothing and looks fine, so
                // it fails here unless the build explicitly opts in. Pass -PallowTestAdmob=true
                // (or ALLOW_TEST_ADMOB=true) to say out loud that this is a proof build.
                val allowTest = (project.findProperty("allowTestAdmob") as String?) == "true" ||
                    System.getenv("ALLOW_TEST_ADMOB") == "true"
                val wantsRelease = gradle.startParameter.taskNames.any { it.contains("Release", ignoreCase = true) } ||
                    System.getenv("ADMOB_RELEASE") == "true"
                if (wantsRelease && !allowTest) {
                    throw GradleException(
                        "ADMOB_APP_ID_ANDROID resolved to Google's test publisher for a release build. " +
                            "Inject the app's real AdMob application id, or pass -PallowTestAdmob=true " +
                            "for a deliberate proof build."
                    )
                }
                "ca-app-pub-3940256099942544~3347511713"
            }

if (admobAppId.isEmpty()) {
    val admobMessage = listOf(
        "==============================================================",
        "ADMOB: this build has NO AdMob application id.",
        "  Nothing supplied ADMOB_APP_ID_ANDROID (environment or -P).",
        "  The SDK will not initialise, the app shows no ads, and no",
        "  error appears at runtime: it earns nothing and looks fine.",
        "  Set ADMOB_APP_ID_ANDROID to this app's app id from AdMob.",
        "  Pass -PrequireAdmobAppId=true to make this a build failure.",
        "==============================================================",
    ).joinToString("\n")
    if ((project.findProperty("requireAdmobAppId") as String?) == "true") {
        throw GradleException(admobMessage)
    }
    logger.warn(admobMessage)
} else {
    logger.lifecycle("ADMOB: application id $admobAppId")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}
// The workflow writes key.properties even when the keystore secrets are empty,
// so existence alone is not enough: sign with it only when it carries real values.
val hasReleaseKey = keystorePropertiesFile.exists() &&
    !keystoreProperties.getProperty("storePassword").isNullOrBlank() &&
    !keystoreProperties.getProperty("keyAlias").isNullOrBlank()

android {
    namespace = "com.roidnet.renewalguard"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.roidnet.renewalguard"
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
        manifestPlaceholders["admobAppId"] = admobAppId
    }

    signingConfigs {
        if (hasReleaseKey) {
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
            // Release key comes from CI secrets only; falls back to debug signing for test builds.
            signingConfig = if (hasReleaseKey) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            // R8 runs on release builds and keeps a class without keeping its
            // constructor. WorkManager, which google_mobile_ads pulls in, builds its
            // Room database by reflection on WorkDatabase_Impl's no-arg constructor,
            // so without this file the app dies during provider startup before any
            // Dart code runs. The rule itself is in proguard-rules.pro.
            proguardFile("proguard-rules.pro")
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
