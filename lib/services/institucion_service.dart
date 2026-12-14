import '../core/api_client.dart';
import '../models/institucion.dart';

/// `/api/institucion`: listado público de instituciones educativas.
class InstitucionService {
  final ApiClient _client;

  InstitucionService({ApiClient? client}) : _client = client ?? ApiClient();

  Future<List<Institucion>> fetchAll({String? estado}) async {
    final path =
        estado == null ? '/api/institucion' : '/api/institucion?estado=$estado';
    final data = await _client.get(path);
    return (data as List)
        .map((e) => Institucion.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
