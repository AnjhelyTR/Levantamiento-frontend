import '../core/api_client.dart';
import '../models/cuestionario.dart';
import 'session_service.dart';

/// `/api/cuestionario`: responder y ganar 5 copas la primera vez (HUE08).
class CuestionarioService {
  final ApiClient _client;
  final SessionService _sessionService;

  CuestionarioService({ApiClient? client, SessionService? sessionService})
      : _client = client ?? ApiClient(),
        _sessionService = sessionService ?? SessionService();

  Future<String> _token() async => await _sessionService.readToken() ?? '';

  /// [respuestas] relaciona cada `id_pregunta` con el `id_opcion` elegido.
  Future<CuestionarioResultado> responder(
    int idCuestionario,
    Map<int, int> respuestas,
  ) async {
    final data = await _client.post(
      '/api/cuestionario/$idCuestionario/responder',
      token: await _token(),
      body: {
        'respuestas': [
          for (final entrada in respuestas.entries)
            {'id_pregunta': entrada.key, 'id_opcion': entrada.value},
        ],
      },
    );
    return CuestionarioResultado.fromJson(data as Map<String, dynamic>);
  }
}
