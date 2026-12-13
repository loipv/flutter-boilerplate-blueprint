plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    // BEGIN_CRASHLYTICS
    id("com.google.firebase.crashlytics")
    // END_CRASHLYTICS
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// BEGIN_ADS
// The value of [key] in .env.<flavor>, else .env (the first file that exists;
// no fallthrough), or null. The same file rule lives in the Makefile
// `dart_defines`, the "Set AdMob App ID" phase in
// ios/Runner.xcodeproj/project.pbxproj and scripts/check_ads_config.dart.
fun envValue(flavor: String, key: String): String? {
    val text = listOf("../.env.$flavor", "../.env")
        .map { providers.fileContents(rootProject.layout.projectDirectory.file(it)).asText }
        .firstOrNull { it.isPresent }
        ?.get() ?: return null
    return text.lineSequence()
        .map { it.trim() }
        .filter { it.isNotEmpty() && !it.startsWith("#") && it.indexOf('=') > 0 }
        .map { it.substringBefore('=').trim() to it.substringAfter('=').trim() }
        .lastOrNull { it.first == key }
        ?.second
}

// The AdMob App ID of [flavor]: ADMOB_APP_ID_ANDROID, else Google's sample ID.
fun admobAppId(flavor: String): String {
    val value = envValue(flavor, "ADMOB_APP_ID_ANDROID")
    return if (value.isNullOrEmpty()) "ca-app-pub-3940256099942544~3347511713" else value
}

// A production release build with ads on and no App ID ships the sample ID:
// warn when it runs, however it was started.
if (envValue("production", "ADS_ENABLED") == "true" &&
    envValue("production", "ADMOB_APP_ID_ANDROID").isNullOrEmpty()
) {
    tasks.matching { it.name == "preProductionReleaseBuild" }.configureEach {
        doFirst {
            logger.warn(
                "warning: ADMOB_APP_ID_ANDROID is blank in the production env file; " +
                    "this release build ships Google's sample App ID.",
            )
        }
    }
}
// END_ADS

android {
    namespace = "com.example.blueprint_app"
    // flutter_local_notifications 23 and permission_handler 13 need API 37.
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    // AGP 9 disables resValue by default; the flavors use it for app_name.
    buildFeatures {
        resValues = true
    }

    flavorDimensions += "env"

    productFlavors {
        create("staging") {
            dimension = "env"
            applicationIdSuffix = ".staging"
            resValue("string", "app_name", "[S] Blueprint App")
            // BEGIN_ADS
            manifestPlaceholders["admobAppId"] = admobAppId("staging")
            // END_ADS
        }
        create("production") {
            dimension = "env"
            resValue("string", "app_name", "Blueprint App")
            // BEGIN_ADS
            manifestPlaceholders["admobAppId"] = admobAppId("production")
            // END_ADS
        }
    }

    defaultConfig {
        applicationId = "com.example.blueprint_app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    val keystorePath = System.getenv("UPLOAD_KEYSTORE_PATH")
    if (!keystorePath.isNullOrEmpty()) {
        signingConfigs {
            create("release") {
                storeFile = file(keystorePath)
                storePassword = System.getenv("UPLOAD_STORE_PASSWORD") ?: ""
                keyAlias = System.getenv("UPLOAD_KEY_ALIAS") ?: ""
                keyPassword = System.getenv("UPLOAD_KEY_PASSWORD") ?: ""
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (!keystorePath.isNullOrEmpty()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            // BEGIN_CRASHLYTICS
            // Uploads the NDK symbols (Flutter engine and plugins) so native
            // crashes symbolicate in Crashlytics.
            configure<com.google.firebase.crashlytics.buildtools.gradle.CrashlyticsExtension> {
                nativeSymbolUploadEnabled = true
            }
            // END_CRASHLYTICS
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
    // BEGIN_CRASHLYTICS
    // Native (NDK) crash reporting. The BoM is the FirebaseSDKVersion of
    // firebase_core, the one firebase_crashlytics builds against.
    implementation(platform("com.google.firebase:firebase-bom:35.2.0"))
    implementation("com.google.firebase:firebase-crashlytics-ndk")
    // END_CRASHLYTICS
}
