import 'package:connectivity_plus/connectivity_plus.dart';

/// Detecta si el celular tiene red (wifi, datos móviles, ethernet…).
///
/// Ojo: "hay red" no garantiza "hay internet" (puede ser un wifi sin salida).
/// Por eso quien lo usa igual debe tolerar que la petición falle. Está
/// separado para poder sustituirlo en las pruebas.
class ConexionService {
  ConexionService({this.connectivity});

  /// Se crea la primera vez que se usa (así las pruebas no tocan el plugin).
  Connectivity? connectivity;

  Connectivity get _plugin => connectivity ??= Connectivity();

  static bool _hayRed(List<ConnectivityResult> resultados) =>
      resultados.any((r) => r != ConnectivityResult.none);

  /// Estado actual de la red.
  Future<bool> hayConexion() async => _hayRed(await _plugin.checkConnectivity());

  /// Emite `true`/`false` cada vez que la red aparece o desaparece.
  Stream<bool> get cambios =>
      _plugin.onConnectivityChanged.map(_hayRed).distinct();
}
