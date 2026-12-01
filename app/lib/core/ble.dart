import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_ble_peripheral/flutter_ble_peripheral.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

/// Detección por Bluetooth.
///
/// El GPS se cae justo donde moodi tiene sentido: dentro del local. El BLE
/// resuelve eso — si dos móviles se ven por Bluetooth están en el mismo sitio,
/// haya paredes o no. El alcance ronda los 50 m, pero no es una medida: si
/// alguien sale a 60 m y se detecta, se muestra igual. Vale con que esté ahí.
///
/// No se anuncia el uid: se anuncia un **testigo de 4 bytes** que rota en cada
/// sesión y que solo el servidor sabe a quién pertenece. Así nadie puede
/// seguirte por el aire entre una noche y la siguiente.
class BleNearby {
  BleNearby._();

  static final BleNearby instance = BleNearby._();

  /// UUID propio de moodi. Los demás anuncios del mundo se ignoran.
  static final Guid serviceUuid = Guid('7a3f1c00-9b2e-4d51-8f6a-1c0de5a91b77');

  /// 0xFFFF está reservado para uso libre: no pisa a ningún fabricante.
  static const _manufacturerId = 0xFFFF;

  final _peripheral = FlutterBlePeripheral();
  final _seen = <String, _Sighting>{};
  final _controller = StreamController<Map<String, int>>.broadcast();

  Timer? _cycle;
  StreamSubscription<List<ScanResult>>? _sub;
  String? _token;
  bool _running = false;

  /// Testigo → RSSI, de lo visto en los últimos 90 s.
  Stream<Map<String, int>> get sightings => _controller.stream;

  String? get token => _token;
  bool get running => _running;

  /// Genera el testigo de esta sesión. Se guarda en el perfil para que el
  /// resto pueda resolverlo, y caduca cuando se genera otro.
  String newToken() {
    final r = Random.secure();
    final bytes = List<int>.generate(4, (_) => r.nextInt(256));
    _token = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return _token!;
  }

  Future<bool> supported() async {
    if (kIsWeb) return false; // el navegador no puede anunciarse
    try {
      return await FlutterBluePlus.isSupported;
    } catch (_) {
      return false;
    }
  }

  /// Android 12+ pide escanear/anunciar por separado, y en tiempo de ejecución.
  Future<bool> _permissions() async {
    if (kIsWeb) return false;
    try {
      final r = await [
        Permission.bluetoothScan,
        Permission.bluetoothAdvertise,
        Permission.bluetoothConnect,
      ].request();
      return r.values.every((s) => s.isGranted || s.isLimited);
    } catch (e) {
      debugPrint('BLE: permisos: $e');
      return false;
    }
  }

  /// ¿Está el Bluetooth encendido? Escanear con el adaptador apagado revienta.
  Future<bool> _adapterOn() async {
    try {
      final st = await FlutterBluePlus.adapterState
          .firstWhere((s) => s != BluetoothAdapterState.unknown)
          .timeout(const Duration(seconds: 4), onTimeout: () => BluetoothAdapterState.unknown);
      return st == BluetoothAdapterState.on;
    } catch (e) {
      debugPrint('BLE: estado del adaptador: $e');
      return false;
    }
  }

  /// Anunciarse no lo soporta todo el mundo (el emulador, por ejemplo).
  /// Y ahí no vale con envolverlo en try/catch: el fallo es nativo
  /// (`getBluetoothLeAdvertiser()` devuelve null) y se lleva la app por
  /// delante. Hay que **no llamar**, no capturar.
  Future<bool> _canAdvertise() async {
    try {
      return await _peripheral.isSupported;
    } catch (e) {
      debugPrint('BLE: no se puede anunciar: $e');
      return false;
    }
  }

  Future<void> start() async {
    if (_running || kIsWeb) return;
    if (!await supported()) return;
    if (!await _adapterOn()) return;
    if (!await _permissions()) return;
    _running = true;

    // Si este móvil no puede anunciarse, al menos escucha: verás a los demás
    // aunque ellos no te vean a ti. Media función es mejor que ninguna.
    canBeSeen = await _canAdvertise();
    if (canBeSeen) await _advertise();

    _scanOnce();
    // Ciclo corto y espaciado: ni quema batería ni deja la lista vieja.
    _cycle = Timer.periodic(const Duration(seconds: 20), (_) => _scanOnce());
  }

  /// false = este aparato puede ver pero no ser visto.
  bool canBeSeen = false;

  Future<void> stop() async {
    _running = false;
    _cycle?.cancel();
    _cycle = null;
    await _sub?.cancel();
    _sub = null;
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {}
    try {
      await _peripheral.stop();
    } catch (_) {}
    _seen.clear();
    _emit();
  }

  Future<void> _advertise() async {
    final t = _token;
    if (t == null) return;
    try {
      await _peripheral.start(
        advertiseData: AdvertiseData(
          serviceUuid: serviceUuid.toString(),
          manufacturerId: _manufacturerId,
          manufacturerData: Uint8List.fromList(_hexToBytes(t)),
          includeDeviceName: false, // el nombre del móvil no es asunto de nadie
        ),
      );
    } catch (e) {
      debugPrint('BLE: no se pudo anunciar: $e');
    }
  }

  Future<void> _scanOnce() async {
    try {
      await _sub?.cancel();
      _sub = FlutterBluePlus.scanResults.listen(_onResults);
      await FlutterBluePlus.startScan(
        withServices: [serviceUuid],
        timeout: const Duration(seconds: 8),
        androidScanMode: AndroidScanMode.lowLatency,
      );
    } catch (e) {
      debugPrint('BLE: no se pudo escanear: $e');
    }
  }

  void _onResults(List<ScanResult> results) {
    final now = DateTime.now();
    for (final r in results) {
      final data = r.advertisementData.manufacturerData[_manufacturerId];
      if (data == null || data.length < 4) continue;
      final token = data.take(4).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      if (token == _token) continue; // yo mismo
      _seen[token] = _Sighting(r.rssi, now);
    }
    // Se olvida a quien lleva 90 s sin aparecer: se ha ido del local.
    _seen.removeWhere((_, s) => now.difference(s.at).inSeconds > 90);
    _emit();
  }

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add({for (final e in _seen.entries) e.key: e.value.rssi});
    }
  }

  static List<int> _hexToBytes(String hex) =>
      [for (var i = 0; i + 1 < hex.length; i += 2) int.parse(hex.substring(i, i + 2), radix: 16)];
}

class _Sighting {
  _Sighting(this.rssi, this.at);

  final int rssi;
  final DateTime at;
}

/// RSSI → metros aproximados. Es una estimación grosera a propósito: la
/// potencia de la señal depende del móvil, del bolsillo y de los cuerpos que
/// haya en medio. Solo sirve para repartir en los tres anillos del radar.
double metersFromRssi(int rssi) {
  if (rssi >= -65) return 8; // prácticamente al lado
  if (rssi >= -75) return 18;
  if (rssi >= -85) return 32;
  return 48;
}
