package moodi.app

import android.app.Activity
import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Compartir una imagen a las **historias** de Instagram y de Facebook.
 *
 * Meta no deja publicar una historia a espaldas del usuario: lo que ofrece es
 * *Sharing to Stories*, un intent implícito que abre su app con nuestra imagen
 * ya puesta de fondo, y es el usuario quien pulsa "compartir". Eso es lo que
 * hay aquí, tal cual lo documenta Meta:
 *
 *  - Instagram: https://developers.facebook.com/docs/instagram-platform/sharing-to-stories/
 *  - Facebook:  https://developers.facebook.com/docs/sharing/sharing-to-stories/android-developers/
 *
 * Tres detalles que no son obvios y que, si faltan, hacen que no funcione:
 *
 * 1. **El App ID de Meta es obligatorio** desde enero de 2023. Sin él Instagram
 *    enseña "la app desde la que compartes no admite compartir en historias".
 *    Instagram lo quiere en el extra `source_application` y Facebook en
 *    `com.facebook.platform.extra.APPLICATION_ID`; no, no se llaman igual.
 * 2. **La imagen tiene que ser un `content://`** de un FileProvider, con permiso
 *    de lectura concedido al paquete de destino. Un `file://` lanza
 *    FileUriExposedException desde Android 7.
 * 3. **En Android 11+ hace falta declarar `<queries>`** en el manifiesto con los
 *    paquetes de Instagram y Facebook; si no, `resolveActivity` devuelve null
 *    aunque la app esté instalada y creeríamos que no la tiene.
 */
class MetaShare(private val actividad: Activity) : MethodChannel.MethodCallHandler {

    companion object {
        const val CANAL = "moodi/meta_share"

        private const val PAQUETE_INSTAGRAM = "com.instagram.android"
        private const val PAQUETE_FACEBOOK = "com.facebook.katana"
        private const val ACCION_INSTAGRAM = "com.instagram.share.ADD_TO_STORY"
        private const val ACCION_FACEBOOK = "com.facebook.stories.ADD_TO_STORY"

        /** Subcarpeta de la caché que expone el FileProvider (ver res/xml/moodi_file_paths.xml). */
        private const val CARPETA = "moodi_share"
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "hayApp" -> result.success(hayApp(call.argument<String>("destino")))
                "aHistoria" -> result.success(aHistoria(call))
                "compartirImagen" -> result.success(compartirImagen(call))
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("meta_share", e.message, null)
        }
    }

    /** ¿Está instalada la app y sabe recibir historias? */
    private fun hayApp(destino: String?): Boolean {
        val intent = Intent(if (destino == "facebook") ACCION_FACEBOOK else ACCION_INSTAGRAM)
        intent.setPackage(if (destino == "facebook") PAQUETE_FACEBOOK else PAQUETE_INSTAGRAM)
        intent.type = "image/*"
        return actividad.packageManager.resolveActivity(intent, 0) != null
    }

    private fun aHistoria(call: MethodCall): Boolean {
        val esFacebook = call.argument<String>("destino") == "facebook"
        val paquete = if (esFacebook) PAQUETE_FACEBOOK else PAQUETE_INSTAGRAM
        val appId = call.argument<String>("appId") ?: return false
        val fondo = call.argument<ByteArray>("fondo") ?: return false
        val tipo = call.argument<String>("contentType") ?: "image/png"

        limpiarCache()
        val uriFondo = aContentUri(fondo, "fondo", tipo)
        val uriPegatina = call.argument<ByteArray>("pegatina")?.let { aContentUri(it, "pegatina", "image/png") }

        val intent = Intent(if (esFacebook) ACCION_FACEBOOK else ACCION_INSTAGRAM)
            .setDataAndType(uriFondo, tipo)
            .setFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)

        // El nombre del extra del App ID cambia según la app. No es un descuido:
        // son dos integraciones distintas de Meta con la misma forma.
        if (esFacebook) {
            intent.putExtra("com.facebook.platform.extra.APPLICATION_ID", appId)
        } else {
            intent.putExtra("source_application", appId)
        }

        uriPegatina?.let { intent.putExtra("interactive_asset_uri", it) }

        // Degradado de fondo para lo que no tape la imagen. Los dos colores
        // iguales = color liso; sin ellos Meta pone su #222222.
        call.argument<String>("colorArriba")?.let { intent.putExtra("top_background_color", it) }
        call.argument<String>("colorAbajo")?.let { intent.putExtra("bottom_background_color", it) }

        // Enlace de atribución. Ojo: la documentación actual de Instagram ya no
        // lista `content_url` entre sus extras (sí lo hace la de Facebook), y
        // solo lo respeta si Meta ha aprobado la app para poner enlaces en
        // historias. Se manda igual porque un extra que no conocen lo ignoran,
        // pero no cuentes con él: por defecto va a null desde Dart.
        call.argument<String>("enlace")?.let { intent.putExtra("content_url", it) }

        if (actividad.packageManager.resolveActivity(intent, 0) == null) return false

        // El flag del intent cubre el `data`, pero no los extras: la pegatina
        // necesita su permiso explícito o Instagram la ve como una URI vacía.
        actividad.grantUriPermission(paquete, uriFondo, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        uriPegatina?.let {
            actividad.grantUriPermission(paquete, it, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }

        actividad.startActivity(intent)
        return true
    }

    /** Menú de compartir del sistema (WhatsApp, correo, lo que el móvil tenga). */
    private fun compartirImagen(call: MethodCall): Boolean {
        val bytes = call.argument<ByteArray>("bytes") ?: return false
        val tipo = call.argument<String>("contentType") ?: "image/png"
        val texto = call.argument<String>("texto") ?: ""

        limpiarCache()
        val uri = aContentUri(bytes, "moodi", tipo)
        val envio = Intent(Intent.ACTION_SEND)
            .setType(tipo)
            .putExtra(Intent.EXTRA_STREAM, uri)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        if (texto.isNotEmpty()) envio.putExtra(Intent.EXTRA_TEXT, texto)
        actividad.startActivity(Intent.createChooser(envio, null))
        return true
    }

    /** Escribe los bytes en la caché y devuelve su `content://` del FileProvider. */
    private fun aContentUri(bytes: ByteArray, nombre: String, contentType: String): Uri {
        val carpeta = File(actividad.cacheDir, CARPETA).apply { mkdirs() }
        val ext = if (contentType == "image/jpeg" || contentType == "image/jpg") "jpg" else "png"
        val fichero = File(carpeta, "$nombre-${System.currentTimeMillis()}.$ext")
        fichero.writeBytes(bytes)
        return FileProvider.getUriForFile(actividad, "${actividad.packageName}.metashare", fichero)
    }

    /**
     * Borra lo compartido antes. Son ficheros de un solo uso: si no se limpian,
     * cada historia deja un PNG de un par de megas en la caché para siempre.
     */
    private fun limpiarCache() {
        File(actividad.cacheDir, CARPETA).listFiles()?.forEach { it.delete() }
    }
}
