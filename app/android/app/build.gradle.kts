import java.util.Properties
import java.io.FileInputStream

// ── LA CLAVE DE FIRMA ──────────────────────────────────────────────────────
//
// Vive FUERA del repositorio, en `android/key.properties`, que esta en el
// `.gitignore`. Ni el `.jks` ni su contrasena se commitean jamas: quien tenga
// esos dos ficheros puede publicar actualizaciones de moodi en nombre de
// AxionGroup.
//
// Si el fichero no esta —otra maquina, otro agente, un clon limpio— **no se
// rompe la compilacion**: se cae a la clave de depuracion y sigue habiendo
// `flutter run --release`. Lo que no habra es un paquete subible a Play, y eso
// se nota enseguida.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    // **El mismo que el `applicationId`, y no es cosmetico.** Estaban
    // distintos —`com.moodi.moodi` aqui y `com.moodi.app` abajo— y eso es una
    // bomba de relojeria: el `namespace` es el paquete del codigo generado
    // (`BuildConfig`, `R`) y el `applicationId` es la identidad de la app en
    // Play. Mientras no se toca nada compilan los dos, pero cualquier cosa que
    // resuelva por paquete —FileProvider, deep links, la consola de Firebase—
    // mira uno u otro y no coinciden.
    //
    // Se iguala al `applicationId` porque **ese** es el que no se puede cambiar
    // nunca una vez publicada la app.
    namespace = "moodi.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // **ESTO NO SE PUEDE CAMBIAR NUNCA** una vez subida la primera
        // version a Play: es la identidad de la app. Un cambio aqui no es una
        // actualizacion, es una app nueva, con su ficha en blanco y sin ninguno
        // de sus usuarios.
        applicationId = "moodi.app"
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
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                // Sin clave: se firma con la de depuracion, como antes. Sirve
                // para probar en un movil; Play lo rechaza, que es lo correcto.
                signingConfigs.getByName("debug")
            }
        }
    }
}

dependencies {
    // FileProvider (androidx.core.content.FileProvider), que usa MetaShare.kt
    // para pasarle la imagen a Instagram/Facebook. Llega de rebote con el
    // embedding de Flutter, pero se declara explicito para no depender de eso.
    implementation("androidx.core:core-ktx:1.13.1")
}

flutter {
    source = "../.."
}
