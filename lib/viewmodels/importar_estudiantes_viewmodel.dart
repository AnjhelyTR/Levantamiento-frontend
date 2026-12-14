import '../core/errors.dart';
import '../models/estudiante_local.dart';
import '../services/estudiante_service.dart';
import '../services/estudiantes_locales_service.dart';
import '../services/excel_estudiantes_parser.dart';
import '../services/selector_archivo_service.dart';
import '../services/session_service.dart';
import 'base_viewmodel.dart';

export 'base_viewmodel.dart' show UiState;

/// Importar el Excel de estudiantes (HUD03): elegir el archivo, ver cuántas
/// filas son válidas y guardarlas en el celular. Todo funciona sin conexión.
/// El envío al servidor (HUD04) lo hace `SincronizacionViewModel`, que la
/// pantalla invoca después de guardar.
class ImportarEstudiantesViewModel extends BaseViewModel {
  final SelectorArchivoService _selector;
  final EstudiantesLocalesService _local;
  final SessionService _sesion;
  final EstudianteService _remoto;

  /// El servidor admite hasta 500 filas por petición.
  static const _tamanoLote = 200;

  ImportarEstudiantesViewModel({
    SelectorArchivoService? selector,
    EstudiantesLocalesService? local,
    SessionService? sesion,
    EstudianteService? remoto,
  })  : _selector = selector ?? SelectorArchivoService(),
        _local = local ?? EstudiantesLocalesService(),
        _sesion = sesion ?? SessionService(),
        _remoto = remoto ?? EstudianteService();

  String? nombreArchivo;
  ResultadoLectura? lectura;
  bool leyendo = false;
  bool guardando = false;
  bool guardado = false;
  int guardados = 0;

  /// Solo en el navegador: filas que el servidor rechazó al enviarlas.
  List<RechazoSync> rechazadosServidor = [];

  /// `false` en el navegador: no hay SQLite, así que la lista no se guarda en
  /// el equipo; "guardar" la envía directo al servidor (necesita internet).
  bool get guardadoLocalDisponible => _local.disponible;

  bool get puedeGuardar =>
      lectura != null &&
      lectura!.validas.isNotEmpty &&
      !guardado &&
      !guardando &&
      !leyendo;

  /// Elige el .xlsx, lo lee en el dispositivo y valida columnas y filas.
  Future<void> elegirArchivo() async {
    errorMessage = null;
    leyendo = true;
    notifyListeners();
    try {
      final archivo = await _selector.elegirExcel();
      if (archivo != null) {
        lectura = ParserEstudiantesExcel.parsear(archivo.bytes);
        nombreArchivo = archivo.nombre;
        guardado = false;
        guardados = 0;
      }
    } on ColumnasFaltantes catch (e) {
      _descartarLectura(e.mensaje);
    } on ArchivoExcelInvalido catch (e) {
      _descartarLectura(e.mensaje);
    } catch (_) {
      _descartarLectura('No se pudo abrir el archivo');
    }
    leyendo = false;
    notifyListeners();
  }

  void _descartarLectura(String mensaje) {
    lectura = null;
    nombreArchivo = null;
    errorMessage = mensaje;
  }

  /// Navegador: no hay SQLite, así que las filas válidas se envían directo a
  /// `POST /api/estudiante/importar` (upsert por DNI: reenviar no duplica).
  /// Necesita internet y sesión de docente.
  Future<bool> _enviarAlServidor(ResultadoLectura actual) async {
    errorMessage = null;
    rechazadosServidor = [];
    guardando = true;
    notifyListeners();
    var creados = 0;
    var actualizados = 0;
    final rechazados = <RechazoSync>[];
    try {
      final filas = [
        for (final f in actual.validas)
          {
            'dni': f.dni,
            'nombres': f.nombres,
            'apellidos': f.apellidos,
            'grado': f.grado,
            'fila': f.fila,
          },
      ];
      for (var i = 0; i < filas.length; i += _tamanoLote) {
        final fin = i + _tamanoLote > filas.length ? filas.length : i + _tamanoLote;
        final r = await _remoto.importar(filas.sublist(i, fin));
        creados += r.creados;
        actualizados += r.actualizados;
        rechazados.addAll(r.rechazados);
      }
      guardados = creados + actualizados;
      rechazadosServidor = rechazados;
      guardado = true;
    } on ApiException catch (e) {
      errorMessage = e.statusCode == 0
          ? 'Necesitas internet para importar desde el navegador'
          : e.message;
    } catch (_) {
      errorMessage = 'No se pudo enviar la lista al servidor';
    }
    guardando = false;
    notifyListeners();
    return guardado;
  }

  /// Guarda las filas válidas en la tabla local con `sync_pendiente = 1`.
  /// En el navegador (sin SQLite) las envía directo al servidor.
  /// Devuelve `true` si quedaron guardadas.
  Future<bool> guardar() async {
    final actual = lectura;
    if (actual == null || actual.validas.isEmpty) return false;
    if (!guardadoLocalDisponible) return _enviarAlServidor(actual);
    final idDocente = (await _sesion.readSession())?.idUsuario;
    if (idDocente == null || idDocente == 0) {
      errorMessage = 'Inicia sesión como docente para importar';
      notifyListeners();
      return false;
    }

    errorMessage = null;
    guardando = true;
    notifyListeners();
    try {
      await _local.guardarImportados(
        actual.validas.map((f) => f.aLocal(idDocente)).toList(),
      );
      guardados = actual.validas.length;
      guardado = true;
    } on GuardadoLocalNoDisponible {
      errorMessage = GuardadoLocalNoDisponible.mensaje;
    } catch (_) {
      errorMessage = 'No se pudo guardar la lista en el celular';
    }
    guardando = false;
    notifyListeners();
    return guardado;
  }
}
