import '../core/api_client.dart';
import '../models/docente.dart';
import 'session_service.dart';

/// `/api/docente`: gestión de cuentas de docentes (requiere sesión de docente).
class DocenteService {
  final ApiClient _client;
  final SessionService _sessionService;

  DocenteService({ApiClient? client, SessionService? sessionService})
      : _client = client ?? ApiClient(),
        _sessionService = sessionService ?? SessionService();

  Future<String> _token() async => await _sessionService.readToken() ?? '';

  Future<List<Docente>> fetchAll({String? estado}) async {
    final path = estado == null ? '/api/docente' : '/api/docente?estado=$estado';
    final data = await _client.get(path, token: await _token());
    return (data as List)
        .map((e) => Docente.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Docente> fetchById(int id) async {
    final data = await _client.get('/api/docente/$id', token: await _token());
    return Docente.fromJson(data as Map<String, dynamic>);
  }

  Future<Docente> create({
    required String nombres,
    required String apellidos,
    required String correo,
    required String contrasena,
    int? idInstitucion,
  }) async {
    final data = await _client.post(
      '/api/docente',
      token: await _token(),
      body: {
        'nombres': nombres,
        'apellidos': apellidos,
        'correo': correo,
        'contrasena': contrasena,
        'id_institucion': idInstitucion,
      },
    );
    return Docente.fromJson(data as Map<String, dynamic>);
  }

  /// Solo se envían los campos informados: el resto se conserva en el servidor.
  Future<Docente> update(
    int id, {
    String? nombres,
    String? apellidos,
    String? correo,
    String? contrasena,
    String? estado,
    int? idInstitucion,
  }) async {
    final data = await _client.put(
      '/api/docente/$id',
      token: await _token(),
      body: {
        'nombres': ?nombres,
        'apellidos': ?apellidos,
        'correo': ?correo,
        'contrasena': ?contrasena,
        'estado': ?estado,
        'id_institucion': ?idInstitucion,
      },
    );
    return Docente.fromJson(data as Map<String, dynamic>);
  }

  Future<void> delete(int id) async {
    await _client.delete('/api/docente/$id', token: await _token());
  }
}
