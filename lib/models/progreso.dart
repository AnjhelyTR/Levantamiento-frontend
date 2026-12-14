import 'estudiante_libro.dart';

/// Copas acumuladas, ganadas y gastadas (HUE09).
class CopaSaldo {
  final int cantidadCopas;
  final int copasLectura;
  final int copasCuestionario;
  final int totalGanadas;
  final int totalGastadas;

  const CopaSaldo({
    required this.cantidadCopas,
    required this.copasLectura,
    required this.copasCuestionario,
    required this.totalGanadas,
    required this.totalGastadas,
  });

  factory CopaSaldo.fromJson(Map<String, dynamic> json) => CopaSaldo(
    cantidadCopas: json['cantidad_copas'] as int? ?? 0,
    copasLectura: json['copas_lectura'] as int? ?? 0,
    copasCuestionario: json['copas_cuestionario'] as int? ?? 0,
    totalGanadas: json['total_ganadas'] as int? ?? 0,
    totalGastadas: json['total_gastadas'] as int? ?? 0,
  );
}

/// Libros terminados, páginas leídas y demás progreso (HUE12).
class Estadistica {
  final double porcentajeAvance;
  final int paginasTotales;
  final int librosTerminados;
  final int paginasLeidas;
  final int segundosTotales;
  final int minutosLeidos;
  final int cuestionariosCompletados;
  final int copasTotales;
  final int copasGanadasLectura;
  final int copasGanadasCuestionario;
  final int copasGastadas;
  final int partidasJugadas;
  final int descargasActivas;

  const Estadistica({
    this.porcentajeAvance = 0,
    this.paginasTotales = 0,
    this.librosTerminados = 0,
    this.paginasLeidas = 0,
    this.segundosTotales = 0,
    this.minutosLeidos = 0,
    this.cuestionariosCompletados = 0,
    this.copasTotales = 0,
    this.copasGanadasLectura = 0,
    this.copasGanadasCuestionario = 0,
    this.copasGastadas = 0,
    this.partidasJugadas = 0,
    this.descargasActivas = 0,
  });

  factory Estadistica.fromJson(Map<String, dynamic> json) => Estadistica(
    porcentajeAvance: (json['porcentaje_avance'] as num?)?.toDouble() ?? 0,
    paginasTotales: json['paginas_totales'] as int? ?? 0,
    librosTerminados: json['libros_terminados'] as int? ?? 0,
    paginasLeidas: json['paginas_leidas'] as int? ?? 0,
    segundosTotales: json['segundos_totales'] as int? ?? 0,
    minutosLeidos: json['minutos_leidos'] as int? ?? 0,
    cuestionariosCompletados: json['cuestionarios_completados'] as int? ?? 0,
    copasTotales: json['copas_totales'] as int? ?? 0,
    copasGanadasLectura: json['copas_ganadas_lectura'] as int? ?? 0,
    copasGanadasCuestionario: json['copas_ganadas_cuestionario'] as int? ?? 0,
    copasGastadas: json['copas_gastadas'] as int? ?? 0,
    partidasJugadas: json['partidas_jugadas'] as int? ?? 0,
    descargasActivas: json['descargas_activas'] as int? ?? 0,
  );
}

class HistorialCuestionario {
  final int idCuestionario;
  final int idLibro;
  final String libro;
  final String titulo;
  final int intentos;

  const HistorialCuestionario({
    required this.idCuestionario,
    required this.idLibro,
    required this.libro,
    required this.titulo,
    required this.intentos,
  });

  factory HistorialCuestionario.fromJson(Map<String, dynamic> json) =>
      HistorialCuestionario(
        idCuestionario: json['id_cuestionario'] as int? ?? 0,
        idLibro: json['id_libro'] as int? ?? 0,
        libro: json['libro'] as String? ?? '',
        titulo: json['titulo'] as String? ?? '',
        intentos: json['intentos'] as int? ?? 0,
      );
}

class HistorialJuego {
  final int idJuego;
  final String nombre;
  final int vecesJugadas;
  final int copasGastadas;
  final String? fechaUltimaPartida;

  const HistorialJuego({
    required this.idJuego,
    required this.nombre,
    required this.vecesJugadas,
    required this.copasGastadas,
    this.fechaUltimaPartida,
  });

  factory HistorialJuego.fromJson(Map<String, dynamic> json) => HistorialJuego(
    idJuego: json['id_juego'] as int? ?? 0,
    nombre: json['nombre'] as String? ?? '',
    vecesJugadas: json['veces_jugadas'] as int? ?? 0,
    copasGastadas: json['copas_gastadas'] as int? ?? 0,
    fechaUltimaPartida: json['fecha_ultima_partida'] as String?,
  );
}

/// Todo lo que el estudiante hizo, incluidos los libros ya eliminados
/// (HUE07/18).
class Historial {
  final List<EstudianteLibro> libros;
  final List<HistorialCuestionario> cuestionarios;
  final List<HistorialJuego> juegos;

  const Historial({
    this.libros = const [],
    this.cuestionarios = const [],
    this.juegos = const [],
  });

  bool get vacio => libros.isEmpty && cuestionarios.isEmpty && juegos.isEmpty;

  factory Historial.fromJson(Map<String, dynamic> json) => Historial(
    libros: (json['libros'] as List? ?? [])
        .map((e) => EstudianteLibro.fromJson(e as Map<String, dynamic>))
        .toList(),
    cuestionarios: (json['cuestionarios'] as List? ?? [])
        .map((e) => HistorialCuestionario.fromJson(e as Map<String, dynamic>))
        .toList(),
    juegos: (json['juegos'] as List? ?? [])
        .map((e) => HistorialJuego.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}
