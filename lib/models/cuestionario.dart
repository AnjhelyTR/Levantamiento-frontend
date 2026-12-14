/// Tablas `cuestionario`, `pregunta` y `opcion` (HUE06/08). Las opciones
/// llegan sin indicar cuál es la correcta.
class Opcion {
  final int idOpcion;
  final String texto;

  const Opcion({required this.idOpcion, required this.texto});

  factory Opcion.fromJson(Map<String, dynamic> json) => Opcion(
    idOpcion: json['id_opcion'] as int? ?? 0,
    texto: json['texto'] as String? ?? '',
  );
}

class Pregunta {
  final int idPregunta;
  final int orden;
  final String enunciado;
  final List<Opcion> opciones;

  const Pregunta({
    required this.idPregunta,
    required this.orden,
    required this.enunciado,
    required this.opciones,
  });

  factory Pregunta.fromJson(Map<String, dynamic> json) => Pregunta(
    idPregunta: json['id_pregunta'] as int? ?? 0,
    orden: json['orden'] as int? ?? 0,
    enunciado: json['enunciado'] as String? ?? '',
    opciones: (json['opciones'] as List? ?? [])
        .map((e) => Opcion.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

class Cuestionario {
  final int idCuestionario;
  final int idLibro;
  final String titulo;
  final int intentos;
  final int total;
  final List<Pregunta> preguntas;

  const Cuestionario({
    required this.idCuestionario,
    required this.idLibro,
    required this.titulo,
    required this.intentos,
    required this.total,
    required this.preguntas,
  });

  /// Las 5 copas solo se ganan la primera vez que se completa.
  bool get yaCompletado => intentos > 0;

  factory Cuestionario.fromJson(Map<String, dynamic> json) => Cuestionario(
    idCuestionario: json['id_cuestionario'] as int? ?? 0,
    idLibro: json['id_libro'] as int? ?? 0,
    titulo: json['titulo'] as String? ?? '',
    intentos: json['intentos'] as int? ?? 0,
    total: json['total'] as int? ?? 0,
    preguntas: (json['preguntas'] as List? ?? [])
        .map((e) => Pregunta.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

class CuestionarioResultado {
  final double nota;
  final String nivel;
  final int idCuestionario;
  final int idLibro;
  final int aciertos;
  final int total;
  final int intentos;
  final int copasGanadas;
  final int copasTotales;

  const CuestionarioResultado({
    this.nota = 0,
    this.nivel = 'bajo',
    required this.idCuestionario,
    required this.idLibro,
    required this.aciertos,
    required this.total,
    required this.intentos,
    required this.copasGanadas,
    required this.copasTotales,
  });

  factory CuestionarioResultado.fromJson(Map<String, dynamic> json) =>
      CuestionarioResultado(
        nota: (json['nota'] as num?)?.toDouble() ?? 0,
        nivel: json['nivel'] as String? ?? 'bajo',
        idCuestionario: json['id_cuestionario'] as int? ?? 0,
        idLibro: json['id_libro'] as int? ?? 0,
        aciertos: json['aciertos'] as int? ?? 0,
        total: json['total'] as int? ?? 0,
        intentos: json['intentos'] as int? ?? 0,
        copasGanadas: json['copas_ganadas'] as int? ?? 0,
        copasTotales: json['copas_totales'] as int? ?? 0,
      );
}
