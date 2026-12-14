import '../core/api_client.dart';
import '../models/estudiante.dart';
import '../models/estudiante_local.dart';
import '../models/progreso.dart';
import 'session_service.dart';

/// `/api/estudiante`: gestión por el docente y datos del propio estudiante
/// (perfil HUE13, copas HUE09, estadísticas HUE12, historial HUE07/18).
class EstudianteService {
  final ApiClient _client;
  final SessionService _sessionService;

  EstudianteService({ApiClient? client, SessionService? sessionService})
      : _client = client ?? ApiClient(),
        _sessionService = sessionService ?? SessionService();

  Future<String> _token() async => await _sessionService.readToken() ?? '';

  // ── Gestión por el docente ─────────────────────────────────────────────

  Future<List<Estudiante>> fetchAll({String? estado}) async {
    final path =
        estado == null ? '/api/estudiante' : '/api/estudiante?estado=$estado';
    final data = await _client.get(path, token: await _token());
    return (data as List)
        .map((e) => Estudiante.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Importación masiva (HUD04): upsert por DNI en el servidor. Devuelve
  /// cuántos creó/actualizó y qué filas rechazó (con su motivo).
  Future<ResultadoImportacion> importar(
    List<Map<String, dynamic>> filas,
  ) async {
    final data = await _client.post(
      '/api/estudiante/importar',
      token: await _token(),
      body: {'filas': filas},
    );
    return ResultadoImportacion.fromJson(data as Map<String, dynamic>);
  }

  Future<Estudiante> fetchById(int id) async {
    final data = await _client.get('/api/estudiante/$id', token: await _token());
    return Estudiante.fromJson(data as Map<String, dynamic>);
  }

  Future<Estudiante> create({
    required String dni,
    required String nombres,
    required String apellidos,
    String? fechaNacimiento,
    required String clave,
    required int idGrado,
  }) async {
    final data = await _client.post(
      '/api/estudiante',
      token: await _token(),
      body: {
        'dni': dni,
        'nombres': nombres,
        'apellidos': apellidos,
        'fecha_nacimiento': fechaNacimiento,
        'clave': clave,
        'id_grado': idGrado,
      },
    );
    return Estudiante.fromJson(data as Map<String, dynamic>);
  }

  Future<Estudiante> update(
    int id, {
    String? nombres,
    String? apellidos,
    String? fechaNacimiento,
    String? clave,
    int? idGrado,
    String? estado,
  }) async {
    final data = await _client.put(
      '/api/estudiante/$id',
      token: await _token(),
      body: {
        'nombres': ?nombres,
        'apellidos': ?apellidos,
        'fecha_nacimiento': ?fechaNacimiento,
        'clave': ?clave,
        'id_grado': ?idGrado,
        'estado': ?estado,
      },
    );
    return Estudiante.fromJson(data as Map<String, dynamic>);
  }

  /// Vincula al docente un estudiante ya registrado (por su DNI).
  Future<Estudiante> vincular(String dni) async {
    final data = await _client.post(
      '/api/estudiante/vincular',
      token: await _token(),
      body: {'dni': dni},
    );
    return Estudiante.fromJson(data as Map<String, dynamic>);
  }

  Future<void> delete(int id) async {
    await _client.delete('/api/estudiante/$id', token: await _token());
  }

  // ── Datos del propio estudiante ────────────────────────────────────────

  Future<Perfil> perfil() async {
    final data = await _client.get('/api/estudiante/perfil', token: await _token());
    return Perfil.fromJson(data as Map<String, dynamic>);
  }

  Future<CopaSaldo> copa() async {
    final data = await _client.get('/api/estudiante/copa', token: await _token());
    return CopaSaldo.fromJson(data as Map<String, dynamic>);
  }

  Future<Estadistica> estadistica() async {
    final data =
        await _client.get('/api/estudiante/estadistica', token: await _token());
    return Estadistica.fromJson(data as Map<String, dynamic>);
  }

  Future<Historial> historial() async {
    final data =
        await _client.get('/api/estudiante/historial', token: await _token());
    return Historial.fromJson(data as Map<String, dynamic>);
  }
}
