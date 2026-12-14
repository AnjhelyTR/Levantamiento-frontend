import '../core/errors.dart';
import '../models/estudiante_local.dart';
import 'estudiante_service.dart';
import 'estudiantes_locales_service.dart';

/// Resultado de un intento de sincronización (HUD04).
class ResultadoSync {
  /// Había estudiantes pendientes de enviar.
  final int pendientes;

  /// Confirmados por el servidor (creados + actualizados).
  final int sincronizados;
  final int creados;
  final int actualizados;

  /// Filas que el servidor rechazó, con su motivo.
  final List<RechazoSync> rechazados;

  /// No hubo conexión: lo que no se confirmó sigue pendiente.
  final bool sinConexion;

  /// Otro fallo del servidor (sesión vencida, error interno…).
  final String? error;

  const ResultadoSync({
    this.pendientes = 0,
    this.sincronizados = 0,
    this.creados = 0,
    this.actualizados = 0,
    this.rechazados = const [],
    this.sinConexion = false,
    this.error,
  });

  bool get huboPendientes => pendientes > 0;
  bool get completo => huboPendientes && !sinConexion && error == null;
}

/// Envía al servidor los estudiantes con `sync_pendiente = 1` (HUD04).
///
/// Un estudiante solo se marca como sincronizado cuando el servidor respondió
/// por su lote; si se corta la conexión queda pendiente y se reintenta, y como
/// el servidor hace upsert por DNI reenviar no duplica.
class SincronizadorEstudiantes {
  SincronizadorEstudiantes({
    EstudianteService? remoto,
    EstudiantesLocalesService? local,
    this.tamanoLote = 200,
  })  : _remoto = remoto ?? EstudianteService(),
        _local = local ?? EstudiantesLocalesService();

  final EstudianteService _remoto;
  final EstudiantesLocalesService _local;

  /// El servidor admite hasta 500 filas por petición.
  final int tamanoLote;

  Future<ResultadoSync> sincronizar(int idDocente) async {
    final pendientes = await _local.pendientes(idDocente);
    if (pendientes.isEmpty) return const ResultadoSync();

    var creados = 0;
    var actualizados = 0;
    final rechazados = <RechazoSync>[];

    ResultadoSync resultado({bool sinConexion = false, String? error}) =>
        ResultadoSync(
          pendientes: pendientes.length,
          sincronizados: creados + actualizados,
          creados: creados,
          actualizados: actualizados,
          rechazados: rechazados,
          sinConexion: sinConexion,
          error: error,
        );

    for (var i = 0; i < pendientes.length; i += tamanoLote) {
      final fin = i + tamanoLote > pendientes.length ? pendientes.length : i + tamanoLote;
      final lote = pendientes.sublist(i, fin);

      final ResultadoImportacion respuesta;
      try {
        respuesta = await _remoto.importar(lote.map((e) => e.toSyncJson()).toList());
      } on ApiException catch (e) {
        return e.statusCode == 0
            ? resultado(sinConexion: true)
            : resultado(error: e.message);
      } catch (_) {
        return resultado(error: 'No se pudo sincronizar');
      }

      // Cada rechazo se asocia a su estudiante por DNI (o por fila).
      final motivos = <String, String>{};
      for (final r in respuesta.rechazados) {
        final dni = r.dni ?? lote.where((e) => e.fila == r.fila).firstOrNull?.dni;
        if (dni != null) motivos[dni] = r.motivo;
      }

      await _local.marcarRechazados(idDocente, motivos);
      await _local.marcarSincronizados(
        idDocente,
        lote.map((e) => e.dni).where((dni) => !motivos.containsKey(dni)),
      );

      creados += respuesta.creados;
      actualizados += respuesta.actualizados;
      rechazados.addAll(respuesta.rechazados);
    }
    return resultado();
  }
}
