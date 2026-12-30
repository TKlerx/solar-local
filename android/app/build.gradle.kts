import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Opt-in side-by-side installation when an existing APK uses another key.
val previewInstall = providers.gradleProperty("rctPreviewInstall").orNull == "true"
// Dart uppercases environment keys on Windows; use the same spelling on CI.
val devBuild = providers.gradleProperty("RCT_DEV_BUILD").orNull?.toInt()
require(devBuild == null || (!previewInstall && devBuild > 0))
val uploadProperties = rootProject.file(
    providers.gradleProperty("solarUploadProperties").getOrElse("key.properties")
)

// Side-by-side APKs must never use the Play upload key.
val playSigning = devBuild == null && !previewInstall && uploadProperties.isFile
val requirePlaySigning = tasks.register("requirePlaySigning") {
    val configured = playSigning
    doLast {
        check(configured) {
            "Release bundles require an upload key in android/key.properties and the regular app ID."
        }
    }
}

tasks.configureEach {
    if (name == "signReleaseBundle" || name == "bundleRelease") {
        dependsOn(requirePlaySigning)
    }
}

android {
    namespace = "de.klerx.solarlocal"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = when {
            devBuild != null -> "de.klerx.solarlocal.dev"
            previewInstall -> "de.klerx.solarlocal.preview"
            else -> "de.klerx.solarlocal"
        }
        manifestPlaceholders["applicationLabel"] = when {
            devBuild != null -> "Solaranlage Dev"
            previewInstall -> "Solaranlage Preview"
            else -> "Solaranlage"
        }
        manifestPlaceholders["applicationIcon"] = if (devBuild != null) "@drawable/solar_dev" else "@drawable/solar_launcher"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        // Add the Android 17 local-network permission flow before targeting 37.
        targetSdk = 36
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = devBuild ?: flutter.versionCode
        versionName = flutter.versionName + when {
            devBuild != null -> "-dev.$devBuild"
            previewInstall -> "-preview"
            else -> ""
        }
    }

    val uploadSigning = if (playSigning) {
        val properties = Properties().apply {
            uploadProperties.inputStream().use { load(it) }
        }
        fun uploadProperty(name: String): String =
            requireNotNull(properties.getProperty(name)?.takeIf { it.isNotBlank() }) {
                "Missing $name in android/key.properties"
            }

        signingConfigs.create("playUpload") {
            storeFile = rootProject.file(uploadProperty("storeFile"))
            storePassword = uploadProperty("storePassword")
            keyAlias = uploadProperty("keyAlias").also {
                require(!it.equals("androiddebugkey", ignoreCase = true)) {
                    "Use the Play upload key instead of the Android debug key."
                }
            }
            keyPassword = uploadProperty("keyPassword")
        }
    } else {
        null
    }

    buildTypes {
        release {
            signingConfig = uploadSigning ?: signingConfigs.getByName("debug")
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
