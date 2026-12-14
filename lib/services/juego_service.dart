import '../core/api_client.dart';
import '../models/juego.dart';
import 'session_service.dart';

/// `/api/juego`: lista con costo en copas y partida cobrada (HUE10/11).
class JuegoService {
  final ApiClient _client;
  final SessionService _sessionService;

  JuegoService({ApiClient? client, SessionService? sessionService})
      : _client = client ?? ApiClient(),
        _sessionService = sessionService ?? SessionService();

  Future<String> _token() async => await _sessionService.readToken() ?? '';

  Future<List<Juego>> listar() async {
    final data = await _client.get('/api/juego', token: await _token());
    return (data as List)
        .map((e) => Juego.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Cobra una partida; 409 "Te faltan X copas..." si el saldo no alcanza.
  Future<Partida> jugar(int idJuego) async {
    final data = await _client.post(
      '/api/juego/$idJuego/partida',
      token: await _token(),
    );
    return Partida.fromJson(data as Map<String, dynamic>);
  }
}
