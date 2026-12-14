import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/estudiante_local.dart';

/// El guardado local (SQLite) no está disponible en esta plataforma: `sqflite`
/// solo funciona en Android e iOS, no en el navegador (Flutter web).
class GuardadoLocalNoDisponible implements Exception {
  const GuardadoLocalNoDisponible();

  static const mensaje =
      'La importación con guardado local solo funciona en el celular';

  @override
  String toString() => mensaje;
}

/// Tabla local `estudiantes_locales` (SQLite en el celular): la lista de
/// estudiantes del docente que se importa del Excel (HUD03), se envía al
/// servidor al sincronizar (HUD04) y se consulta por grado sin conexión
/// (HUD05).
///
/// Cada fila es de un docente (`id_docente`): si dos docentes usan el mismo
/// celular no ven la lista del otro. La clave es (`id_docente`, `dni`), así que
/// importar dos veces el mismo DNI actualiza la fila en vez de duplicarla.
class EstudiantesLocalesService {
  /// [fabrica] y [ruta] solo se pasan en las pruebas (SQLite en memoria).
  /// [disponible] indica si esta plataforma puede guardar en SQLite: por
  /// defecto sí, salvo en el navegador (a menos que se inyecte una [fabrica]).
  EstudiantesLocalesService({this.fabrica, this.ruta, bool? disponible})
      : disponible = disponible ?? (fabrica != null || !kIsWeb);

  final DatabaseFactory? fabrica;
  final String? ruta;
  final bool disponible;
  Database? _database;

  static const tabla = 'estudiantes_locales';
  static const _lote = 500; // límite de variables de SQLite por consulta

  /// Lanza [GuardadoLocalNoDisponible] (en vez de un error técnico de sqflite)
  /// si la plataforma no soporta SQLite.
  Future<Database> _db() async {
    if (!disponible) throw const GuardadoLocalNoDisponible();
    return _database ??= await _abrir();
  }

  Future<Database> _abrir() async {
    final f = fabrica ?? databaseFactory;
    final destino =
        ruta ?? p.join(await f.getDatabasesPath(), 'booki_docente.db');
    return f.openDatabase(
      destino,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) => db.execute('''
          CREATE TABLE $tabla (
            id_docente     INTEGER NOT NULL,
            dni            TEXT    NOT NULL,
            nombres        TEXT    NOT NULL,
            apellidos      TEXT    NOT NULL,
            grado          INTEGER NOT NULL,
            fila           INTEGER NOT NULL DEFAULT 0,
            sync_pendiente INTEGER NOT NULL DEFAULT 1,
            rechazo        TEXT,
            PRIMARY KEY (id_docente, dni)
          )
        '''),
      ),
    );
  }

  Future<void> cerrar() async {
    await _database?.close();
    _database = null;
  }

  /// Guarda (o reemplaza por DNI) estudiantes importados: quedan con
  /// `sync_pendiente = 1` y sin rechazo previo.
  Future<void> guardarImportados(List<EstudianteLocal> estudiantes) async {
    final db = await _db();
    final lote = db.batch();
    for (final e in estudiantes) {
      lote.insert(
        tabla,
        EstudianteLocal(
          idDocente: e.idDocente,
          dni: e.dni,
          nombres: e.nombres,
          apellidos: e.apellidos,
          grado: e.grado,
          fila: e.fila,
          syncPendiente: true,
        ).toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await lote.commit(noResult: true);
  }

  /// Refleja un cambio ya confirmado por el servidor (agregar, editar o
  /// vincular). Si el DNI ya está en la lista local solo actualiza nombres,
  /// apellidos y grado: no toca `sync_pendiente`, `rechazo` ni `fila`. Si no
  /// está, lo inserta como ya sincronizado (el servidor lo tiene).
  Future<void> reflejarDelServidor(EstudianteLocal e) async {
    final db = await _db();
    await db.transaction((txn) async {
      final cambiadas = await txn.update(
        tabla,
        {'nombres': e.nombres, 'apellidos': e.apellidos, 'grado': e.grado},
        where: 'id_docente = ? AND dni = ?',
        whereArgs: [e.idDocente, e.dni],
      );
      if (cambiadas == 0) {
        await txn.insert(
          tabla,
          EstudianteLocal(
            idDocente: e.idDocente,
            dni: e.dni,
            nombres: e.nombres,
            apellidos: e.apellidos,
            grado: e.grado,
            syncPendiente: false,
          ).toMap(),
        );
      }
    });
  }

  /// Vacía la tabla (cierre de sesión): no cambia su estructura. En el
  /// navegador no hay tabla y no hace nada.
  Future<void> borrarTodo() async {
    if (!disponible) return;
    final db = await _db();
    await db.delete(tabla);
  }

  /// Quita de la lista local a un estudiante que el servidor ya dio de baja.
  Future<void> quitar(int idDocente, String dni) async {
    final db = await _db();
    await db.delete(
      tabla,
      where: 'id_docente = ? AND dni = ?',
      whereArgs: [idDocente, dni],
    );
  }

  /// Los que el servidor todavía no confirmó, en el orden del Excel.
  Future<List<EstudianteLocal>> pendientes(int idDocente) async {
    final db = await _db();
    final filas = await db.query(
      tabla,
      where: 'id_docente = ? AND sync_pendiente = 1',
      whereArgs: [idDocente],
      orderBy: 'fila ASC, dni ASC',
    );
    return filas.map(EstudianteLocal.fromMap).toList();
  }

  Future<int> contarPendientes(int idDocente) async {
    final db = await _db();
    final r = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM $tabla '
      'WHERE id_docente = ? AND sync_pendiente = 1',
      [idDocente],
    );
    return (r.first['total'] as int?) ?? 0;
  }

  /// El servidor los guardó: dejan de estar pendientes.
  Future<void> marcarSincronizados(int idDocente, Iterable<String> dnis) =>
      _actualizarPorDni(idDocente, dnis, sync: 0, rechazo: null);

  /// El servidor rechazó la fila: no se reenvía y se guarda el motivo.
  Future<void> marcarRechazados(int idDocente, Map<String, String> motivos) async {
    for (final entrada in motivos.entries) {
      await _actualizarPorDni(idDocente, [entrada.key], sync: 0, rechazo: entrada.value);
    }
  }

  Future<void> _actualizarPorDni(
    int idDocente,
    Iterable<String> dnis, {
    required int sync,
    required String? rechazo,
  }) async {
    final lista = dnis.toList();
    if (lista.isEmpty) return;
    final db = await _db();
    final batch = db.batch();
    for (var i = 0; i < lista.length; i += _lote) {
      final parte = lista.sublist(i, i + _lote > lista.length ? lista.length : i + _lote);
      batch.update(
        tabla,
        {'sync_pendiente': sync, 'rechazo': rechazo},
        where: 'id_docente = ? AND dni IN (${List.filled(parte.length, '?').join(',')})',
        whereArgs: [idDocente, ...parte],
      );
    }
    await batch.commit(noResult: true);
  }

  /// Lista local del docente (HUD05), opcionalmente de un solo grado, por
  /// apellidos y nombres. No usa red.
  Future<List<EstudianteLocal>> listar(int idDocente, {int? grado}) async {
    final db = await _db();
    final filas = await db.query(
      tabla,
      where: grado == null ? 'id_docente = ?' : 'id_docente = ? AND grado = ?',
      whereArgs: [idDocente, ?grado],
      orderBy: 'apellidos COLLATE NOCASE ASC, nombres COLLATE NOCASE ASC',
    );
    return filas.map(EstudianteLocal.fromMap).toList();
  }

  /// Grados que tienen estudiantes, para armar el filtro.
  Future<List<int>> grados(int idDocente) async {
    final db = await _db();
    final filas = await db.rawQuery(
      'SELECT DISTINCT grado FROM $tabla WHERE id_docente = ? ORDER BY grado ASC',
      [idDocente],
    );
    return filas.map((f) => f['grado'] as int).toList();
  }
}
