plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.BardroDev.partycardgame"
    // compileSdk sigue el default de Flutter (flutter.compileSdkVersion) a propósito, en
    // vez de un número fijo: con Flutter 3.44.6 / AGP 9.0.1 resuelve a API 36, que es el
    // máximo soportado por este toolchain. Preparado para Android 12+ (API 31); no lo
    // hardcodees, así queda al día automáticamente en cada `flutter upgrade`.
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.BardroDev.partycardgame"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // minSdk se deja en el default de Flutter (actualmente 24) a propósito: NO se sube
        // a 31 para no cortar soporte a versiones anteriores a Android 12. La app debe
        // funcionar igual desde API 31 en adelante gracias a compileSdk/targetSdk 36
        // (validado en emuladores aparte, no aquí).
        minSdk = flutter.minSdkVersion
        // targetSdk sigue flutter.targetSdkVersion por el mismo motivo que compileSdk
        // arriba: resuelve a API 36 con este toolchain, el más reciente soportado.
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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
