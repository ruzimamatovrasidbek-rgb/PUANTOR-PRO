plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val productionSigning = providers.environmentVariable("PUANTOR_RELEASE_SIGNING").orNull == "true"
fun signingValue(name: String): String =
    providers.environmentVariable(name).orNull?.takeIf { it.isNotBlank() }
        ?: error("Missing Android signing environment variable: $name")

android {
    namespace = "uz.puantor.puantor_pro"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = if (productionSigning) "com.puantorpro.app" else "uz.puantor.puantor_pro"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (productionSigning) {
            create("production") {
                storeFile = file(signingValue("PUANTOR_KEYSTORE_PATH"))
                storePassword = signingValue("PUANTOR_KEYSTORE_PASSWORD")
                keyAlias = signingValue("PUANTOR_KEY_ALIAS")
                keyPassword = signingValue("PUANTOR_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (productionSigning) "production" else "debug")
        }
    }
}

flutter {
    source = "../.."
}
