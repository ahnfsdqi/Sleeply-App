
plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")

    // Flutter Gradle Plugin harus setelah Android dan Kotlin.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

android {
    namespace = "id.ac.unida.sleeply.sleeply"

    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true

        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "id.ac.unida.sleeply.sleeply"

        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion

        multiDexEnabled = true

        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // PENTING: buildTypes harus berada di dalam android {}
    buildTypes {
        release {
            // Menggunakan debug signing untuk pengujian APK.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

// Konfigurasi Kotlin
kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

// Konfigurasi Flutter
flutter {
    source = "../.."
}

// Dependensi Android
dependencies {
    coreLibraryDesugaring(
        "com.android.tools:desugar_jdk_libs:2.1.4"
    )
    testImplementation("junit:junit:4.13.2")
}
