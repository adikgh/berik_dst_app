plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "kz.berikpos.berik_dst"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true // flutter_local_notifications үшін
    }

    defaultConfig {
        applicationId = "kz.berikpos.berik_dst"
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
        // Тек эмулятордағы тексеру үшін (ORG_GRADLE_PROJECT_faceTest=true): камераның орнына дайын суреттер
        buildConfigField("boolean", "FACE_TEST", "${findProperty("faceTest") == "true"}")
    }

    buildFeatures {
        buildConfig = true
    }

    androidResources {
        noCompress.add("mp3") // әуен APK ішінен тікелей оқылады
    }

    // x86_64 тек эмуляторға керек: таратылатын APK-да OpenCV-дің 60 МБ артық көшірмесі болып жүрмесін
    if (findProperty("faceTest") != "true") {
        packaging.jniLibs.excludes += "lib/x86*/**"
    }

    buildTypes {
        release {
            // CI-да уақытша кілт. Таратылатын APK-ға өз кілтіміз tools/sign_apk.sh арқылы қойылады: репо ашық, кілт мұнда тұрмайды
            signingConfig = signingConfigs.getByName("debug")
            proguardFiles("proguard-rules.pro")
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
    implementation("androidx.activity:activity:1.10.1")
    implementation("androidx.core:core-ktx:1.16.0")
    implementation("androidx.camera:camera-camera2:1.5.1")
    implementation("androidx.camera:camera-lifecycle:1.5.1")
    implementation("androidx.camera:camera-view:1.5.1")
    implementation("org.opencv:opencv:4.13.0")
}
