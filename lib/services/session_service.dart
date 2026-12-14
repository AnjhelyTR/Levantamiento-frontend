import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/auth.dart';

/// Sesión guardada en el dispositivo: permite seguir dentro de la app sin
/// conexión después del primer inicio de sesión (HUD01), como WhatsApp.
///
/// El token y los datos del usuario van en el almacenamiento seguro del
/// sistema (Keystore en Android, Keychain en iOS) junto con la fecha del
/// último inicio de sesión exitoso. La sesión dura [duracionSesion] desde esa
/// fecha: pasado ese plazo la app pide iniciar sesión de nuevo.
class SessionService {
  /// [almacen] y [ahora] solo se pasan en las pruebas.
  SessionService({FlutterSecureStorage? almacen, DateTime Function()? ahora})
      : _almacen = almacen ?? const FlutterSecureStorage(),
        _ahora = ahora ?? DateTime.now;

  final FlutterSecureStorage _almacen;
  final DateTime Function() _ahora;

  /// Días sin iniciar sesión (con conexión) tras los que la sesión vence.
  static const duracionSesion = Duration(days: 30);

  static const _claveSesion = 'sesion_booki';
  static const _claveUltimoInicio = 'ultimo_inicio_exitoso';

  Future<void> saveSession(AuthRespuesta sesion) async {
    await _almacen.write(key: _claveSesion, value: jsonEncode(sesion.toJson()));
    await _guardarUltimoInicio(_ahora());
  }

  /// La sesión guardada, sin consultar al servidor y sin mirar el vencimiento
  /// (eso lo decide [estaVencida] al abrir la app).
  Future<AuthRespuesta?> readSession() async {
    String? crudo;
    try {
      crudo = await _almacen.read(key: _claveSesion);
    } catch (_) {
      return null; // almacén ilegible: no se inventa ni se borra nada
    }
    crudo ??= await _migrarSesionAnterior();
    if (crudo == null) return null;
    try {
      return AuthRespuesta.fromJson(jsonDecode(crudo) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<String?> readToken() async => (await readSession())?.token;

  /// Fecha del último inicio de sesión exitoso, o `null` si no hay.
  ///
  /// Hoy solo se actualiza al iniciar sesión; la renovación al volver la red
  /// depende del refresh token del backend (ver el pendiente en
  /// SincronizacionViewModel).
  Future<DateTime?> readUltimoInicio() async {
    try {
      final crudo = await _almacen.read(key: _claveUltimoInicio);
      return crudo == null ? null : DateTime.tryParse(crudo);
    } catch (_) {
      return null;
    }
  }

  /// `true` si pasaron [duracionSesion] o más desde el último inicio exitoso.
  /// Sin fecha guardada no se da por vencida (no se saca a nadie por error), y
  /// una fecha en el futuro (reloj cambiado) tampoco vence la sesión.
  Future<bool> estaVencida() async {
    final ultimo = await readUltimoInicio();
    if (ultimo == null) return false;
    return _ahora().difference(ultimo) >= duracionSesion;
  }

  /// Borra la sesión y la fecha. No toca los datos de la app (lista de
  /// estudiantes, libros descargados…): eso lo hace el cierre de sesión.
  Future<void> clearSession() async {
    await _almacen.delete(key: _claveSesion);
    await _almacen.delete(key: _claveUltimoInicio);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_claveSesion); // copia de versiones anteriores
  }

  Future<void> _guardarUltimoInicio(DateTime fecha) => _almacen.write(
        key: _claveUltimoInicio,
        value: fecha.toUtc().toIso8601String(),
      );

  /// Las versiones anteriores guardaban la sesión en `shared_preferences`.
  /// Se pasa al almacén seguro sin cerrarle la sesión a nadie: la fecha de
  /// último inicio empieza hoy. Si el almacén seguro no deja escribir, la sesión
  /// anterior se sigue usando tal cual (y no se borra la copia) para no sacar
  /// al usuario; se reintenta en la próxima apertura.
  Future<String?> _migrarSesionAnterior() async {
    final SharedPreferences prefs;
    final String? crudo;
    try {
      prefs = await SharedPreferences.getInstance();
      crudo = prefs.getString(_claveSesion);
    } catch (_) {
      return null;
    }
    if (crudo == null) return null;
    try {
      await _almacen.write(key: _claveSesion, value: crudo);
      await _guardarUltimoInicio(_ahora());
      await prefs.remove(_claveSesion);
    } catch (_) {
      // Se conserva la copia anterior; la sesión sigue siendo válida.
    }
    return crudo;
  }
}
