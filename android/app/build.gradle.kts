plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "io.github.prokc.habeat"
    // flutter_local_notifications needs at least 37.
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Firebase and the Play Store know the app by this, so it must not change.
        applicationId = "io.github.prokc.habeat"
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

    // The app people use, and one to try changes in first. They install side by
    // side and share no records.
    flavorDimensions += "stage"
    productFlavors {
        create("prod") {
            dimension = "stage"
        }
        create("uat") {
            dimension = "stage"
            applicationIdSuffix = ".uat"
            // Android's app info shows which build is being tested.
            versionNameSuffix = "-uat.${flutter.versionCode}"
        }
    }

    // The tests draw real notifications, so they need the pictures.
    testOptions.unitTests.isIncludeAndroidResources = true

    // Set by CI. The key has a fixed password, because the file itself is the
    // secret and never leaves the repository's secret store.
    val signingKey = System.getenv("HABEAT_SIGNING_KEY")
    signingConfigs {
        if (signingKey != null) {
            create("release") {
                storeFile = file(signingKey)
                storePassword = "habeat-key"
                keyAlias = "habeat"
                keyPassword = "habeat-key"
            }
        }
    }

    buildTypes {
        release {
            // Without the key, a debug one lets `flutter run --release` work.
            signingConfig = signingConfigs.getByName(
                if (signingKey != null) "release" else "debug",
            )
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
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.robolectric:robolectric:4.18.1")
}
