import '../core/constantes.dart';

/// Tabla `libro` con su autor (vía `autor_libro`), su categoría y el estado
/// del libro para el estudiante (HUE02/03).
class Libro {
  final int idLibro;
  final String titulo;
  final String? descripcion;
  final int edadRecomendada;
  final String estado;
  final int idCategoria;
  final String categoria;
  final String? autor;
  final String? fechaPublicacion;
  final int totalPaginas;
  final bool descargado;
  final bool terminado;
  final int paginasLeidas;
  final int paginaActual;

  const Libro({
    required this.idLibro,
    required this.titulo,
    this.descripcion,
    required this.edadRecomendada,
    required this.estado,
    required this.idCategoria,
    required this.categoria,
    this.autor,
    this.fechaPublicacion,
    required this.totalPaginas,
    this.descargado = false,
    this.terminado = false,
    this.paginasLeidas = 0,
    this.paginaActual = 1,
  });

  /// Ya llegó a la última página (o lo terminó): puede hacer el cuestionario.
  bool get puedeHacerCuestionario =>
      terminado || (totalPaginas > 0 && paginaActual >= totalPaginas);

  /// Libro mínimo para abrir el lector desde un libro descargado.
  factory Libro.paraLeer({
    required int idLibro,
    required String titulo,
    required int totalPaginas,
    int paginaActual = 1,
  }) =>
      Libro(
        idLibro: idLibro,
        titulo: titulo,
        edadRecomendada: 0,
        estado: 'AC',
        idCategoria: 0,
        categoria: '',
        totalPaginas: totalPaginas,
        descargado: true,
        paginaActual: paginaActual,
      );

  factory Libro.fromJson(Map<String, dynamic> json) => Libro(
        idLibro: json['id_libro'] as int,
        titulo: json['titulo'] as String? ?? '',
        descripcion: json['descripcion'] as String?,
        edadRecomendada: json['edad_recomendada'] as int? ?? 0,
        estado: json['estado'] as String? ?? 'AC',
        idCategoria: json['id_categoria'] as int? ?? 0,
        categoria: json['categoria'] as String? ?? '',
        autor: json['autor'] as String?,
        fechaPublicacion: json['fecha_publicacion'] as String?,
        totalPaginas: json['total_paginas'] as int? ?? 0,
        descargado: json['descargado'] as bool? ?? false,
        terminado: json['terminado'] as bool? ?? false,
        paginasLeidas: json['paginas_leidas'] as int? ?? 0,
        paginaActual: json['pagina_actual'] as int? ?? 1,
      );
}

/// Catálogo + contador de cupo (HUE02/13).
class Catalogo {
  final List<Libro> libros;
  final int descargasActivas;
  final int limiteDescargas;

  const Catalogo({
    required this.libros,
    required this.descargasActivas,
    required this.limiteDescargas,
  });

  factory Catalogo.fromJson(Map<String, dynamic> json) => Catalogo(
        libros: (json['libros'] as List? ?? [])
            .map((e) => Libro.fromJson(e as Map<String, dynamic>))
            .toList(),
        descargasActivas: json['descargas_activas'] as int? ?? 0,
        limiteDescargas:
            json['limite_descargas'] as int? ?? limiteDescargasPorDefecto,
      );
}

class PaginaContenido {
  final int numeroPagina;
  final String contenido;

  const PaginaContenido({required this.numeroPagina, required this.contenido});

  factory PaginaContenido.fromJson(Map<String, dynamic> json) =>
      PaginaContenido(
        numeroPagina: json['numero_pagina'] as int? ?? 0,
        contenido: json['contenido'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'numero_pagina': numeroPagina,
        'contenido': contenido,
      };
}

/// Libro completo que se guarda en el dispositivo para leer sin conexión
/// (HUE04). Un libro PDF no trae páginas de texto: el PDF se pide aparte y
/// se muestra desde memoria, sin guardarlo en el dispositivo.
class LibroContenido {
  static const formatoTexto = 'texto';
  static const formatoPdf = 'pdf';

  final int idLibro;
  final String titulo;
  final String? autor;
  final String categoria;
  final int totalPaginas;
  final String formato;
  final List<PaginaContenido> paginas;

  const LibroContenido({
    required this.idLibro,
    required this.titulo,
    this.autor,
    required this.categoria,
    required this.totalPaginas,
    this.formato = formatoTexto,
    required this.paginas,
  });

  bool get esPdf => formato == formatoPdf;

  String? contenidoDe(int numeroPagina) {
    for (final pagina in paginas) {
      if (pagina.numeroPagina == numeroPagina) return pagina.contenido;
    }
    return null;
  }

  factory LibroContenido.fromJson(Map<String, dynamic> json) => LibroContenido(
        idLibro: json['id_libro'] as int? ?? 0,
        titulo: json['titulo'] as String? ?? '',
        autor: json['autor'] as String?,
        categoria: json['categoria'] as String? ?? '',
        totalPaginas: json['total_paginas'] as int? ?? 0,
        formato: json['formato'] as String? ?? formatoTexto,
        paginas: (json['paginas'] as List? ?? [])
            .map((e) => PaginaContenido.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id_libro': idLibro,
        'titulo': titulo,
        'autor': autor,
        'categoria': categoria,
        'total_paginas': totalPaginas,
        'formato': formato,
        'paginas': paginas.map((e) => e.toJson()).toList(),
      };
}

/// Libro que registró el docente (POST /api/libro).
class LibroCreado {
  final int idLibro;
  final String titulo;
  final int edadRecomendada;
  final String categoria;
  final String tipoTexto;
  final String autor;
  final int totalPaginas;
  final String formato;

  const LibroCreado({
    required this.idLibro,
    required this.titulo,
    required this.edadRecomendada,
    required this.categoria,
    required this.tipoTexto,
    required this.autor,
    required this.totalPaginas,
    required this.formato,
  });

  factory LibroCreado.fromJson(Map<String, dynamic> json) => LibroCreado(
        idLibro: json['id_libro'] as int? ?? 0,
        titulo: json['titulo'] as String? ?? '',
        edadRecomendada: json['edad_recomendada'] as int? ?? 0,
        categoria: json['categoria'] as String? ?? '',
        tipoTexto: json['tipo_texto'] as String? ?? '',
        autor: json['autor'] as String? ?? '',
        totalPaginas: json['total_paginas'] as int? ?? 0,
        formato: json['formato'] as String? ?? LibroContenido.formatoTexto,
      );
}
