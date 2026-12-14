import '../core/api_client.dart';
import '../models/material.dart';
import 'session_service.dart';

/// Catálogos de apoyo: grados, categorías y tipos de texto (HUE02 / HUD02).
class MaterialService {
  final ApiClient _client;
  final SessionService _sessionService;

  MaterialService({ApiClient? client, SessionService? sessionService})
      : _client = client ?? ApiClient(),
        _sessionService = sessionService ?? SessionService();

  Future<String> _token() async => await _sessionService.readToken() ?? '';

  /// Pública: se usa en el registro, antes de tener sesión.
  Future<List<Grado>> grados() async {
    final data = await _client.get('/api/grado');
    return (data as List)
        .map((e) => Grado.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Categoria>> categorias() async {
    final data = await _client.get('/api/categoria', token: await _token());
    return (data as List)
        .map((e) => Categoria.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<TipoTexto>> tiposTexto() async {
    final data = await _client.get('/api/tipo_texto', token: await _token());
    return (data as List)
        .map((e) => TipoTexto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Categoria>> categoriasDeTipoTexto(int idTipoTexto) async {
    final data = await _client.get(
      '/api/tipo_texto/$idTipoTexto/categoria',
      token: await _token(),
    );
    return (data as List)
        .map((e) => Categoria.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
