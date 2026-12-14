import '../core/api_client.dart';
import '../models/estudiante_libro.dart';
import 'session_service.dart';

/// `/api/estudiante_libro`: libros descargados y registro de lectura.
class EstudianteLibroService {
  final ApiClient _client;
  final SessionService _sessionService;

  EstudianteLibroService({ApiClient? client, SessionService? sessionService})
      : _client = client ?? ApiClient(),
        _sessionService = sessionService ?? SessionService();

  Future<String> _token() async => await _sessionService.readToken() ?? '';

  /// Libros descargados + contador tipo "7 de 10" (HUE13).
  Future<Descargas> descargas() async {
    final data = await _client.get('/api/estudiante_libro', token: await _token());
    return Descargas.fromJson(data as Map<String, dynamic>);
  }

  /// Elimina el libro descargado; el avance y las copas se conservan
  /// (HUE15/18).
  Future<void> eliminar(int idLibro) async {
    await _client.delete('/api/estudiante_libro/$idLibro', token: await _token());
  }

  /// Tiempo en una página; 1 copa si es nueva y estuvo al menos 2 minutos
  /// (HUE05).
  Future<LecturaRespuesta> registrarLectura({
    required int idLibro,
    required int numeroPagina,
    required int segundos,
  }) async {
    final data = await _client.post(
      '/api/estudiante_libro/$idLibro/lectura',
      token: await _token(),
      body: {'numero_pagina': numeroPagina, 'segundos': segundos},
    );
    return LecturaRespuesta.fromJson(data as Map<String, dynamic>);
  }
}
