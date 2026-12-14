import '../core/api_client.dart';
import '../models/auth.dart';

/// Autenticación del estudiante (HUE01) y del docente (HUD01).
class AuthService {
  final ApiClient _client;

  AuthService({ApiClient? client}) : _client = client ?? ApiClient();

  Future<AuthRespuesta> registrarEstudiante({
    required String dni,
    required String nombres,
    required String apellidos,
    String? fechaNacimiento,
    required String clave,
    required int idGrado,
  }) async {
    final data = await _client.post(
      '/api/auth/estudiante/registro',
      body: {
        'dni': dni,
        'nombres': nombres,
        'apellidos': apellidos,
        'fecha_nacimiento': fechaNacimiento,
        'clave': clave,
        'id_grado': idGrado,
      },
    );
    return AuthRespuesta.fromJson(data as Map<String, dynamic>);
  }

  Future<AuthRespuesta> loginEstudiante({
    required String dni,
    required String clave,
  }) async {
    final data = await _client.post(
      '/api/auth/estudiante/login',
      body: {'dni': dni, 'clave': clave},
    );
    return AuthRespuesta.fromJson(data as Map<String, dynamic>);
  }

  Future<AuthRespuesta> registrarDocente({
    required String nombres,
    required String apellidos,
    required String correo,
    required String contrasena,
    required int idInstitucion,
  }) async {
    final data = await _client.post(
      '/api/auth/docente/registro',
      body: {
        'nombres': nombres,
        'apellidos': apellidos,
        'correo': correo,
        'contrasena': contrasena,
        'id_institucion': idInstitucion,
      },
    );
    return AuthRespuesta.fromJson(data as Map<String, dynamic>);
  }

  Future<AuthRespuesta> loginDocente({
    required String correo,
    required String contrasena,
  }) async {
    final data = await _client.post(
      '/api/auth/docente/login',
      body: {'correo': correo, 'contrasena': contrasena},
    );
    return AuthRespuesta.fromJson(data as Map<String, dynamic>);
  }

  Future<void> logout(String token) async {
    await _client.post('/api/auth/logout', token: token);
  }
}
