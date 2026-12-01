package moodi.app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Compartir a historias de Instagram/Facebook. Va por canal propio y no
        // por un plugin: es un intent y cuatro extras, y un paquete mas seria
        // otro `flutter clean` obligatorio. Ver MetaShare.kt y lib/data/meta_share.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MetaShare.CANAL)
            .setMethodCallHandler(MetaShare(this))
    }
}
