// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Secrets are supplied by the owner process, never tracked in this repository.
// Debug keeps the installed test application's identity and original signer.
val releaseApplicationId = System.getenv("CHRONO_ANDROID_APPLICATION_ID")
val releaseStore = System.getenv("CHRONO_ANDROID_KEYSTORE")
val releaseAlias = System.getenv("CHRONO_ANDROID_KEY_ALIAS")
val releaseStorePassword = System.getenv("CHRONO_ANDROID_STORE_PASSWORD")
val releaseKeyPassword = System.getenv("CHRONO_ANDROID_KEY_PASSWORD")
val releaseSigningReady = listOf(releaseStore, releaseAlias, releaseStorePassword, releaseKeyPassword)
    .all { !it.isNullOrBlank() }

android {    namespace = "com.example.solar_time"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // Preserve the existing development installation; public release is explicit below.
        applicationId = "com.example.solar_time"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 23 // smoke: home_widget/work-runtime needs 23
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (releaseSigningReady) {
            create("ownerRelease") {
                storeFile = file(releaseStore!!)
                storePassword = releaseStorePassword
                keyAlias = releaseAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (releaseSigningReady) signingConfigs.getByName("ownerRelease") else null
        }
    }
}

androidComponents {
    onVariants(selector().withBuildType("release")) { variant ->
        // No silent change to debug builds, namespace or persisted settings.
        variant.applicationId.set(releaseApplicationId ?: "com.example.solar_time")
    }
}

tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    doFirst {
        check(!releaseApplicationId.isNullOrBlank() &&
            releaseApplicationId.matches(Regex("[a-z][a-z0-9_]*(\\.[a-z][a-z0-9_]*){2,}"))) {
            "Set the owner-approved CHRONO_ANDROID_APPLICATION_ID before a release build."
        }
        check(releaseSigningReady && file(releaseStore!!).isFile) {
            "Release signing is required. Supply CHRONO_ANDROID_KEYSTORE, KEY_ALIAS, STORE_PASSWORD and KEY_PASSWORD."
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Compile-time WorkManager API for SolarHomeWidgetRefresh (REPLACE vs home_widget APPEND).
    implementation("androidx.work:work-runtime-ktx:2.11.2")
}
