plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseStore = providers.environmentVariable("KOT_RELEASE_STORE").orNull

android {
    namespace = "studio.dixon.kotpodrukoy"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "studio.dixon.kotpodrukoy"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLabel"] = "Кот под рукой"
    }

    signingConfigs {
        if (releaseStore != null) {
            create("distribution") {
                storeFile = file(releaseStore)
                storePassword = providers.environmentVariable("KOT_RELEASE_STORE_PASSWORD").get()
                keyAlias = providers.environmentVariable("KOT_RELEASE_KEY_ALIAS").get()
                keyPassword = providers.environmentVariable("KOT_RELEASE_KEY_PASSWORD").get()
            }
        }
    }

    buildTypes {
        debug {
            applicationIdSuffix = ".test"
            manifestPlaceholders["appLabel"] = "Кот под рукой · тест"
        }

        release {
            signingConfig = signingConfigs.findByName("distribution")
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
