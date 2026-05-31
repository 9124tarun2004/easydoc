plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

android {
    namespace = "com.easydoc.app"
    compileSdk = 36
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    defaultConfig {
        applicationId = "com.easydoc.app"
        minSdk = flutter.minSdkVersion
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true

        // App name
        resValue("string", "app_name", "EasyDoc")
    }

    signingConfigs {
        getByName("debug") {
            // Debug signing — uses default keystore
        }
        // Release signing — configure when you have a keystore:
        // create("release") {
        //     keyAlias = System.getenv("KEY_ALIAS") ?: ""
        //     keyPassword = System.getenv("KEY_PASSWORD") ?: ""
        //     storeFile = file(System.getenv("STORE_FILE") ?: "keystore.jks")
        //     storePassword = System.getenv("STORE_PASSWORD") ?: ""
        // }
    }

    buildTypes {
        debug {
            isDebuggable = true
            // No suffix — keeps package name as com.easydoc.app for Firebase
        }
        release {
            signingConfig = signingConfigs.getByName("debug") // swap to "release" when ready
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }

    // Exclude duplicate META-INF files that cause build conflicts
    packaging {
        resources {
            excludes += setOf(
                "META-INF/DEPENDENCIES",
                "META-INF/LICENSE",
                "META-INF/LICENSE.txt",
                "META-INF/NOTICE",
                "META-INF/NOTICE.txt",
                "META-INF/*.kotlin_module",
            )
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    implementation("androidx.multidex:multidex:2.0.1")

    // Firebase BoM — single version management for all Firebase SDKs
    implementation(platform("com.google.firebase:firebase-bom:34.13.0"))
    implementation("com.google.firebase:firebase-auth")
    implementation("com.google.firebase:firebase-firestore")
    implementation("com.google.firebase:firebase-analytics")
}
