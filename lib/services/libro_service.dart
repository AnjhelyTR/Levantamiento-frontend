import 'dart:typed_data';

import '../core/api_client.dart';
import '../models/cuestionario.dart';
import '../models/estudiante_libro.dart';
import '../models/libro.dart';
import 'session_service.dart';

/// `/api/libro`: catálogo, detalle, contenido, descarga y cuestionario.
class LibroService {
  final ApiClient _client;
  final SessionService _sessionService;

  LibroService({ApiClient? client, SessionService? sessionService})
      : _client = client ?? ApiClient(),
        _sessionService = sessionService ?? SessionService();

  Future<String> _token() async => await _sessionService.readToken() ?? '';

  /// Libros activos por categoría y edad recomendada (HUE02). Con
  /// [soloNoDescargados] se omiten los que ya están en el dispositivo (HUE17).
  Future<Catalogo> catalogo({
    int? idCategoria,
    int? edad,
    String? buscar,
    bool soloNoDescargados = false,
  }) async {
    final parametros = <String, String>{
      if (soloNoDescargados) 'solo_no_descargados': 'true',
      if (idCategoria != null) 'id_categoria': '$idCategoria',
      if (edad != null) 'edad': '$edad',
      if (buscar != null && buscar.trim().isNotEmpty) 'buscar': buscar.trim(),
    };
    final consulta = parametros.isEmpty
        ? ''
        : '?${Uri(queryParameters: parametros).query}';
    final data = await _client.get('/api/libro$consulta', token: await _token());
    return Catalogo.fromJson(data as Map<String, dynamic>);
  }

  /// Libros activos de una categoría, de cualquier docente, por título (solo
  /// docentes; solo lectura).
  Future<List<Libro>> librosDeCategoria(int idCategoria) async {
    final data = await _client.get(
      '/api/libro/docente?id_categoria=$idCategoria',
      token: await _token(),
    );
    return (data as List)
        .map((e) => Libro.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Título, descripción, autor y categoría (HUE03).
  Future<Libro> detalle(int idLibro) async {
    final data = await _client.get('/api/libro/$idLibro', token: await _token());
    return Libro.fromJson(data as Map<String, dynamic>);
  }

  /// Páginas del libro para guardarlo en el dispositivo (HUE04).
  Future<LibroContenido> contenido(int idLibro) async {
    final data =
        await _client.get('/api/libro/$idLibro/contenido', token: await _token());
    return LibroContenido.fromJson(data as Map<String, dynamic>);
  }

  /// Página [numero] de un libro PDF como imagen PNG. Queda solo en memoria:
  /// el PDF nunca se guarda en el dispositivo.
  Future<Uint8List> paginaPdf(int idLibro, int numero) async => _client.getBytes(
        '/api/libro/$idLibro/pagina/$numero',
        token: await _token(),
      );

  /// El docente registra un libro con un PDF o con texto largo.
  Future<LibroCreado> crear({
    required String titulo,
    String? descripcion,
    required int idGrado,
    required int idTipoTexto,
    required int idCategoria,
    required String autorNombres,
    String? autorApellidos,
    String? fechaPublicacion,
    String? texto,
    Uint8List? pdf,
    String? nombrePdf,
  }) async {
    final data = await _client.postMultipart(
      '/api/libro',
      token: await _token(),
      campos: {
        'titulo': titulo,
        if (descripcion != null && descripcion.isNotEmpty) 'descripcion': descripcion,
        'id_grado': '$idGrado',
        'id_tipo_texto': '$idTipoTexto',
        'id_categoria': '$idCategoria',
        'autor_nombres': autorNombres,
        if (autorApellidos != null && autorApellidos.isNotEmpty)
          'autor_apellidos': autorApellidos,
        'fecha_publicacion': ?fechaPublicacion,
        'texto': ?texto,
      },
      archivo: pdf == null
          ? null
          : ArchivoSubida(campo: 'archivo', nombre: nombrePdf ?? 'libro.pdf', bytes: pdf),
    );
    return LibroCreado.fromJson(data as Map<String, dynamic>);
  }

  /// Descarga el libro; el servidor responde 409 si ya hay 10 (HUE16/19).
  Future<EstudianteLibro> descargar(int idLibro) async {
    final data = await _client.post(
      '/api/libro/$idLibro/descargar',
      token: await _token(),
    );
    return EstudianteLibro.fromJson(data as Map<String, dynamic>);
  }

  /// Cuestionario del libro, disponible al llegar a la última página (HUE06).
  Future<Cuestionario> cuestionario(int idLibro) async {
    final data = await _client.get(
      '/api/libro/$idLibro/cuestionario',
      token: await _token(),
    );
    return Cuestionario.fromJson(data as Map<String, dynamic>);
  }
}
