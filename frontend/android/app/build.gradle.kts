import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Play Store imza anahtarının bilgileri android/key.properties dosyasında
// durur. Bu dosya ve .jks anahtar dosyası ASLA git'e girmez (.gitignore'da).
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

android {
    namespace = "com.albatixsoft.benimmasalim"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.albatixsoft.benimmasalim"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // R8 küçültmesi Firebase'in App Check bileşenlerini bozuyordu; kurallar proguard-rules.pro'da.
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
            // key.properties varsa gerçek Play Store anahtarıyla imzala.
            // Yoksa (ör. arkadaşının bilgisayarında) `flutter run --release`
            // çalışsın diye debug anahtarına düş; bu APK Play Store'a YÜKLENEMEZ.
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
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

// Play Store'a yüklenecek paket (AAB) DEBUG anahtarıyla imzalanamaz; Play Console reddeder.
// key.properties yokken `flutter run --release` ve APK derlemeleri (yerel deneme) debug
// anahtarına düşmeye devam eder, ama AAB derlemesi açık bir hatayla durur. Böylece yanlışlıkla
// debug imzalı bir paket üretilip yüklenmeye çalışılmaz.
gradle.taskGraph.whenReady {
    if (hasTask(":app:bundleRelease") && !keystorePropertiesFile.exists()) {
        throw GradleException(
            "Play Store paketi (AAB) imzalanamıyor: android/key.properties bulunamadı. " +
                "Önce bir yükleme anahtarı (upload keystore) oluşturup key.properties dosyasını doldur " +
                "(adımlar frontend/README.md içinde). Yerel deneme için APK derleyebilirsin."
        )
    }
}
