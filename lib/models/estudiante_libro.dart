import '../core/constantes.dart';

/// Tabla `estudiante_libro`: descarga, avance y término de un libro para un
/// estudiante. La fila nunca se borra (HUE18).
class EstudianteLibro {
  final int idEstudiante;
  final int idLibro;
  final String titulo;
  final int totalPaginas;
  final String estadoDescarga; // 'SI' | 'NO'
  final String? fechaDescarga;
  final String? fechaEliminacion;
  final int paginasLeidas;
  final String terminado; // 'SI' | 'NO'
  final String? fechaTerminado;
  final int paginaActual;
  final int tiempoLectura; // segundos
  final String? fechaUltimaLectura;

  const EstudianteLibro({
    required this.idEstudiante,
    required this.idLibro,
    required this.titulo,
    required this.totalPaginas,
    required this.estadoDescarga,
    this.fechaDescarga,
    this.fechaEliminacion,
    this.paginasLeidas = 0,
    this.terminado = 'NO',
    this.fechaTerminado,
    this.paginaActual = 1,
    this.tiempoLectura = 0,
    this.fechaUltimaLectura,
  });

  bool get descargado => estadoDescarga == 'SI';

  bool get estaTerminado => terminado == 'SI';

  /// Ya llegó a la última página (o lo terminó): puede hacer el cuestionario.
  bool get puedeHacerCuestionario =>
      estaTerminado || (totalPaginas > 0 && paginaActual >= totalPaginas);

  factory EstudianteLibro.fromJson(Map<String, dynamic> json) =>
      EstudianteLibro(
        idEstudiante: json['id_estudiante'] as int? ?? 0,
        idLibro: json['id_libro'] as int? ?? 0,
        titulo: json['titulo'] as String? ?? '',
        totalPaginas: json['total_paginas'] as int? ?? 0,
        estadoDescarga: json['estado_descarga'] as String? ?? 'NO',
        fechaDescarga: json['fecha_descarga'] as String?,
        fechaEliminacion: json['fecha_eliminacion'] as String?,
        paginasLeidas: json['paginas_leidas'] as int? ?? 0,
        terminado: json['terminado'] as String? ?? 'NO',
        fechaTerminado: json['fecha_terminado'] as String?,
        paginaActual: json['pagina_actual'] as int? ?? 1,
        tiempoLectura: json['tiempo_lectura'] as int? ?? 0,
        fechaUltimaLectura: json['fecha_ultima_lectura'] as String?,
      );
}

/// Libros descargados + contador tipo "7 de 10" (HUE13).
class Descargas {
  final List<EstudianteLibro> libros;
  final int descargasActivas;
  final int limiteDescargas;

  const Descargas({
    required this.libros,
    required this.descargasActivas,
    required this.limiteDescargas,
  });

  factory Descargas.fromJson(Map<String, dynamic> json) => Descargas(
        libros: (json['libros'] as List? ?? [])
            .map((e) => EstudianteLibro.fromJson(e as Map<String, dynamic>))
            .toList(),
        descargasActivas: json['descargas_activas'] as int? ?? 0,
        limiteDescargas:
            json['limite_descargas'] as int? ?? limiteDescargasPorDefecto,
      );
}

/// Resultado de registrar lectura (HUE05).
class LecturaRespuesta {
  final int idLibro;
  final int numeroPagina;
  final int copasGanadas;
  final int copasTotales;
  final int paginasLeidas;
  final int paginaActual;
  final int tiempoLectura;
  final bool cuestionarioDisponible;

  const LecturaRespuesta({
    required this.idLibro,
    required this.numeroPagina,
    required this.copasGanadas,
    required this.copasTotales,
    required this.paginasLeidas,
    required this.paginaActual,
    required this.tiempoLectura,
    required this.cuestionarioDisponible,
  });

  factory LecturaRespuesta.fromJson(Map<String, dynamic> json) =>
      LecturaRespuesta(
        idLibro: json['id_libro'] as int? ?? 0,
        numeroPagina: json['numero_pagina'] as int? ?? 0,
        copasGanadas: json['copas_ganadas'] as int? ?? 0,
        copasTotales: json['copas_totales'] as int? ?? 0,
        paginasLeidas: json['paginas_leidas'] as int? ?? 0,
        paginaActual: json['pagina_actual'] as int? ?? 1,
        tiempoLectura: json['tiempo_lectura'] as int? ?? 0,
        cuestionarioDisponible:
            json['cuestionario_disponible'] as bool? ?? false,
      );
}

/// Lectura medida sin conexión, en cola hasta reconectar (HUE04).
class LecturaPendiente {
  final int idLibro;
  final int numeroPagina;
  final int segundos;

  const LecturaPendiente({
    required this.idLibro,
    required this.numeroPagina,
    required this.segundos,
  });

  factory LecturaPendiente.fromJson(Map<String, dynamic> json) =>
      LecturaPendiente(
        idLibro: json['id_libro'] as int? ?? 0,
        numeroPagina: json['numero_pagina'] as int? ?? 0,
        segundos: json['segundos'] as int? ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id_libro': idLibro,
        'numero_pagina': numeroPagina,
        'segundos': segundos,
      };
}
