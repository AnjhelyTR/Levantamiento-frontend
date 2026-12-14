import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/conexion_service.dart';
import '../services/estudiantes_locales_service.dart';
import '../services/session_service.dart';
import '../services/sincronizador_estudiantes.dart';

/// Sincronización de los estudiantes importados (HUD04) para toda la app.
///
/// Escucha la conexión del celular: cuando vuelve la red y hay estudiantes
/// pendientes los envía al servidor **sin que el docente haga nada**. Solo
/// actúa con una sesión de docente. Las pantallas lo observan para mostrar si
/// hay internet, cuántos pendientes quedan y el último resultado; cuando
/// [version] cambia, la lista local debe volver a leerse.
class SincronizacionViewModel extends ChangeNotifier {
  SincronizacionViewModel._(
    this._conexion,
    this._local,
    this._sincronizador,
    this._sesion,
  );

  /// Una sola conexión local compartida entre el conteo y el sincronizador.
  factory SincronizacionViewModel({
    ConexionService? conexion,
    EstudiantesLocalesService? local,
    SincronizadorEstudiantes? sincronizador,
    SessionService? sesion,
  }) {
    final almacen = local ?? EstudiantesLocalesService();
    return SincronizacionViewModel._(
      conexion ?? ConexionService(),
      almacen,
      sincronizador ?? SincronizadorEstudiantes(local: almacen),
      sesion ?? SessionService(),
    );
  }

  final ConexionService _conexion;
  final EstudiantesLocalesService _local;
  final SincronizadorEstudiantes _sincronizador;
  final SessionService _sesion;

  StreamSubscription<bool>? _suscripcion;
  bool _liberado = false;

  /// `null` mientras no se sabe.
  bool? hayConexion;
  bool sincronizando = false;

  /// Pendientes del docente de la sesión (0 si no hay sesión de docente).
  int pendientes = 0;

  /// Último intento que tuvo algo que enviar.
  ResultadoSync? resultado;

  /// Sube después de cada intento: las pantallas recargan su lista local.
  int version = 0;

  bool get sinConexion => hayConexion == false;

  /// Empieza a vigilar la conexión. Si ya hay red al abrir la app, intenta
  /// sincronizar lo que haya quedado pendiente.
  Future<void> iniciar() async {
    try {
      hayConexion = await _conexion.hayConexion();
    } catch (_) {
      hayConexion = null;
    }
    await _suscripcion?.cancel();
    _suscripcion = _conexion.cambios.listen(
      _alCambiarLaConexion,
      onError: (_) {}, // un fallo del plugin no debe tumbar la app
    );
    await refrescarPendientes();
    if (hayConexion == true && pendientes > 0) await sincronizar();
  }

  void _alCambiarLaConexion(bool hay) {
    hayConexion = hay;
    _avisar();
    // TODO(refresh token): al volver la red, renovar aquí la fecha de último
    // inicio exitoso de la sesión (SessionService). Solo es válido cuando el
    // backend ofrezca un refresh token; renovarla sin que el servidor valide la
    // sesión haría inútil el vencimiento de 30 días.
    if (hay) unawaited(sincronizar()); // volvió la red: enviar sin esperar al docente
  }

  Future<int?> _idDocente() async {
    final sesion = await _sesion.readSession();
    if (sesion == null || !sesion.esDocente || sesion.idUsuario == 0) return null;
    return sesion.idUsuario;
  }

  Future<void> refrescarPendientes() async {
    try {
      final id = await _idDocente();
      pendientes = id == null ? 0 : await _local.contarPendientes(id);
    } catch (_) {
      pendientes = 0;
    }
    _avisar();
  }

  /// Quita el resultado de un intento anterior (las filas rechazadas siguen
  /// visibles en la lista, con su motivo).
  void limpiarResultado() {
    if (resultado == null) return;
    resultado = null;
    _avisar();
  }

  /// Envía los pendientes. No hace nada sin sesión de docente, si no hay
  /// pendientes o si ya hay un envío en curso (así dos avisos de conexión
  /// seguidos no mandan la lista dos veces).
  Future<void> sincronizar() async {
    if (sincronizando) return;
    final id = await _idDocente();
    if (id == null) {
      if (pendientes != 0) {
        pendientes = 0;
        _avisar();
      }
      return;
    }

    sincronizando = true;
    _avisar();
    try {
      final intento = await _sincronizador.sincronizar(id);
      if (intento.huboPendientes) resultado = intento;
      if (intento.sinConexion) hayConexion = false;
    } catch (_) {
      resultado = const ResultadoSync(pendientes: 1, error: 'No se pudo sincronizar');
    }
    try {
      pendientes = await _local.contarPendientes(id);
    } catch (_) {
      // se conserva el último conteo conocido
    }
    sincronizando = false;
    version++;
    _avisar();
  }

  void _avisar() {
    if (!_liberado) notifyListeners();
  }

  @override
  void dispose() {
    _liberado = true;
    _suscripcion?.cancel();
    super.dispose();
  }
}
