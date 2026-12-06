import java.io.File
import java.security.KeyStore
import java.security.MessageDigest
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The release key, from the git-ignored android/key.properties. Release
// builds refuse to run without it rather than fall back to the debug key: an
// APK signed with the debug key can never be updated by a properly signed one
// without uninstalling it, which loses everyone's profiles.
val keyPropertiesFile = rootProject.file("key.properties")
val keyProperties = Properties().apply {
    if (keyPropertiesFile.exists()) keyPropertiesFile.inputStream().use { load(it) }
}
val storePasswordValue: String? = keyProperties.getProperty("storePassword")
    ?: System.getenv("NIGHTINGALE_TV_STORE_PASSWORD")
val keyPasswordValue: String? = keyProperties.getProperty("keyPassword")
    ?: System.getenv("NIGHTINGALE_TV_KEY_PASSWORD")

// Official builds (install-switching D2): release builds signed with a key
// whose certificate is listed in android/official_signing_cert.txt. They are
// "Nightingale TV" and replace the store version in place. Every other build,
// including every debug build, is "Nightingale TV (own build)" with its own
// id, so it installs beside the store version instead of blocking it.
fun fingerprints(file: File): Set<String> =
    if (!file.exists()) emptySet()
    else file.readLines()
        .map { it.substringBefore('#').replace(":", "").replace(" ", "").trim().lowercase() }
        .filter { it.isNotEmpty() }
        .toSet()

val releaseKeyIsOfficial: Boolean = run {
    if (!keyPropertiesFile.exists()) return@run false
    val store = try {
        KeyStore.getInstance(file(keyProperties.getProperty("storeFile")), storePasswordValue?.toCharArray())
    } catch (e: Exception) {
        throw GradleException("Couldn't open the keystore named in android/key.properties: ${e.message}", e)
    }
    val cert = store.getCertificate(keyProperties.getProperty("keyAlias"))
        ?: throw GradleException("android/key.properties names the key alias \"${keyProperties.getProperty("keyAlias")}\", which isn't in its keystore.")
    val sha256 = MessageDigest.getInstance("SHA-256").digest(cert.encoded).joinToString("") { "%02x".format(it) }
    sha256 in fingerprints(rootProject.file("official_signing_cert.txt"))
}

// The invite-link host (share-accounts D3), from the git-ignored sharing.env
// at the repository root. Without it the release manifest's App Link filter
// names sharing.invalid, which never resolves, so it never matches.
val shareHost: String = rootProject.file("../sharing.env").let { env ->
    if (!env.exists()) return@let null
    env.readLines()
        .map { it.trim() }
        .firstOrNull { it.startsWith("NTV_SHARE_HOST=") }
        ?.substringAfter('=')
        ?.trim()
        ?.takeIf { it.isNotEmpty() }
} ?: "sharing.invalid"

android {
    namespace = "com.coffeehauslabs.nightingale_tv"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.coffeehauslabs.nightingale_tv"
        // Android 7.0: every Android TV / Google TV device still in use, and
        // every Fire TV OS.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        // From pubspec.yaml's version, the same on every APK and bundle
        // (force-version-code-ignoring-abi in gradle.properties).
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["shareHost"] = shareHost
    }

    signingConfigs {
        if (keyPropertiesFile.exists()) {
            create("release") {
                storeFile = file(keyProperties.getProperty("storeFile"))
                // The passwords may come from the environment instead, so
                // they needn't be written down anywhere.
                storePassword = storePasswordValue
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyPasswordValue
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
        }
        // Debug, profile (debug-signed) and unofficially signed release builds.
        configureEach {
            if (name == "release" && releaseKeyIsOfficial) {
                resValue("string", "app_name", "Nightingale TV")
            } else {
                applicationIdSuffix = ".selfbuilt"
                resValue("string", "app_name", "Nightingale TV (own build)")
            }
        }
    }

    // Store flavors (play-unlock D1): "play" is the Google Play bundle, with
    // Play Billing, a free trial and the one-time unlock; "free" is the
    // Releases APKs and every build from source, with no billing code at
    // all. Neither changes the id or the name: the official/own-build rule
    // above decides those, so official APKs and the Play version still
    // install over each other with the setup kept.
    flavorDimensions += "store"
    productFlavors {
        create("free") {
            dimension = "store"
        }
        create("play") {
            dimension = "store"
        }
    }

    buildFeatures {
        resValues = true
    }

    // FFmpeg's programs (tool/build_ffmpeg_android.sh) run from the native
    // library folder, so the libraries are unpacked there at install; a
    // build without them works, and converts nothing (smb-conversion).
    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }

    // JVM tests (android/app/src/test) run Media3's audio classes, which
    // touch android.jar's stubs; those return defaults instead of throwing.
    testOptions {
        unitTests.isReturnDefaultValues = true
        // AudioChoiceTest reads the Dart tests' shared vectors: a change to
        // them runs it again (audio-tracks D3).
        unitTests.all { it.inputs.file(rootProject.file("../test/fixtures/audio_choice_cases.json")) }
    }

}

// The Android player (ExoTunerHost.kt): ExoPlayer, and its OkHttp data source
// with the OkHttp version that Media3 release is built against.
dependencies {
    implementation("androidx.media3:media3-exoplayer:1.11.1")
    // Plex's transcodes are HLS playlists.
    implementation("androidx.media3:media3-exoplayer-hls:1.11.1")
    // Live TV sources' rtsp:// streams (live-playback, "M3U streams").
    implementation("androidx.media3:media3-exoplayer-rtsp:1.11.1")
    implementation("androidx.media3:media3-datasource-okhttp:1.11.1")
    // The CRT effects on the video (VideoEffects.kt).
    implementation("androidx.media3:media3-effect:1.11.1")
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    // FileProvider, for handing a setup to the other app (InstallSwitching.kt).
    implementation("androidx.core:core:1.16.0")
    // Google Play Billing (play-unlock D2), in the play flavor only: the free
    // APKs carry neither the library nor its BILLING permission.
    "playImplementation"("com.android.billingclient:billing:8.3.0")
    // LevelingAudioProcessorTest, and StoreBridge's tests (src/testPlay).
    testImplementation("junit:junit:4.13.2")
    // The real org.json: Android's is a stub in unit tests (AudioChoiceTest reads JSON).
    testImplementation("org.json:json:20250517")
}

// Error reports (crash-visibility D1): sentry_flutter brings the Sentry Android
// SDK for Java/Kotlin crashes and freezes, and its NDK part (sentry-native's
// in-process signal handler, libsentry.so + libsentry-android.so) for native
// crashes in the engine, the player, codecs and drivers. A native crash is
// written on the device and sent on the next launch with its signal and
// module + offset frames; GlitchTip can't symbolicate them, so
// tool/symbolize_event.py names the libapp.so and libflutter.so frames.

gradle.taskGraph.whenReady {
    // packageFreeRelease, signPlayReleaseBundle and the like (one per flavor).
    val releasePackaging = allTasks.any { it.project == project && it.name.matches(Regex("package\\w*Release|sign\\w*ReleaseBundle")) }
    if (releasePackaging && !keyPropertiesFile.exists()) {
        throw GradleException(
            """
            |android/key.properties is missing, so there's no release key to sign with.
            |Create a key once and keep it outside the repository:
            |  keytool -genkey -v -keystore ~/nightingale-tv-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias nightingale-tv
            |Then create android/key.properties (git-ignored) with storeFile, storePassword, keyAlias and keyPassword
            |(or leave the passwords out and set NIGHTINGALE_TV_STORE_PASSWORD and NIGHTINGALE_TV_KEY_PASSWORD).
            |Debug builds (flutter run) don't need it.
            """.trimMargin()
        )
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
