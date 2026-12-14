import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/estudiante_libro.dart';
import '../models/libro.dart';

/// Almacenamiento local del dispositivo (`shared_preferences`):
///
/// - contenido de los libros descargados, para leer sin conexión (HUE04);
/// - cola de lecturas pendientes de sincronizar (HUE04/05);
/// - cola de partidas jugadas sin conexión (HUE10);
/// - opción "Descargar libros" / "No descargar libros" (HUE13/14), que vive
///   solo en el dispositivo porque `estudiante` no tiene columna para ella.
class AlmacenLocalService {
  static const _prefijoContenido = 'libro_contenido_';
  static const _claveIdsDescargados = 'ids_libros_descargados';
  static const _claveColaLecturas = 'cola_lecturas';
  static const _claveColaPartidas = 'cola_partidas_offline';
  static const _claveDescargarLibros = 'descargar_libros';

  /// Borra todo lo guardado en `shared_preferences` (libros descargados, colas
  /// y opciones). Se usa al cerrar sesión.
  Future<void> borrarTodo() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }

  // ── Contenido de libros ────────────────────────────────────────────────

  Future<void> guardarContenido(LibroContenido contenido) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      '$_prefijoContenido${contenido.idLibro}',
      jsonEncode(contenido.toJson()),
    );
    final ids = await idsDescargados();
    if (!ids.contains(contenido.idLibro)) {
      ids.add(contenido.idLibro);
      await prefs.setString(_claveIdsDescargados, jsonEncode(ids));
    }
  }

  Future<LibroContenido?> leerContenido(int idLibro) async {
    final prefs = await SharedPreferences.getInstance();
    final crudo = prefs.getString('$_prefijoContenido$idLibro');
    if (crudo == null) return null;
    try {
      return LibroContenido.fromJson(jsonDecode(crudo) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<List<int>> idsDescargados() async {
    final prefs = await SharedPreferences.getInstance();
    final crudo = prefs.getString(_claveIdsDescargados);
    if (crudo == null) return [];
    try {
      return (jsonDecode(crudo) as List).map((e) => e as int).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> eliminarContenido(int idLibro) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_prefijoContenido$idLibro');
    final ids = await idsDescargados();
    ids.remove(idLibro);
    await prefs.setString(_claveIdsDescargados, jsonEncode(ids));
  }

  // ── Cola de lecturas ───────────────────────────────────────────────────

  Future<List<LecturaPendiente>> leerColaLecturas() async {
    final prefs = await SharedPreferences.getInstance();
    final crudo = prefs.getString(_claveColaLecturas);
    if (crudo == null) return [];
    try {
      return (jsonDecode(crudo) as List)
          .whereType<Map<String, dynamic>>()
          .map(LecturaPendiente.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> guardarColaLecturas(List<LecturaPendiente> cola) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _claveColaLecturas,
      jsonEncode(cola.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> encolarLectura(LecturaPendiente pendiente) async {
    final cola = await leerColaLecturas();
    cola.add(pendiente);
    await guardarColaLecturas(cola);
  }

  // ── Cola de partidas sin conexión (ids de juego) ───────────────────────

  Future<List<int>> leerColaPartidas() async {
    final prefs = await SharedPreferences.getInstance();
    final crudo = prefs.getString(_claveColaPartidas);
    if (crudo == null) return [];
    try {
      return (jsonDecode(crudo) as List).whereType<int>().toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> guardarColaPartidas(List<int> cola) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_claveColaPartidas, jsonEncode(cola));
  }

  Future<void> encolarPartida(int idJuego) async {
    final cola = await leerColaPartidas();
    cola.add(idJuego);
    await guardarColaPartidas(cola);
  }

  // ── Opción "Descargar libros" / "No descargar libros" ──────────────────

  /// `true` (por defecto) = "Descargar libros"; `false` = "No descargar
  /// libros": la app usa solo lo que ya está en el dispositivo.
  Future<bool> leerDescargarLibros() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_claveDescargarLibros) ?? true;
  }

  Future<void> guardarDescargarLibros(bool descargar) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_claveDescargarLibros, descargar);
  }
}
