import '../core/constantes.dart';

/// Tabla `estudiante` (sin la clave, que nunca sale del servidor).
class Estudiante {
  final int idEstudiante;
  final String dni;
  final String nombres;
  final String apellidos;
  final String? fechaNacimiento;
  final int cantidadCopas;
  final String estado;
  final int? idDocente;
  final int idGrado;
  final String? grado;

  const Estudiante({
    required this.idEstudiante,
    required this.dni,
    required this.nombres,
    required this.apellidos,
    this.fechaNacimiento,
    required this.cantidadCopas,
    required this.estado,
    this.idDocente,
    required this.idGrado,
    this.grado,
  });

  bool get activo => estado == 'AC';

  String get nombreCompleto => '$nombres $apellidos';

  factory Estudiante.fromJson(Map<String, dynamic> json) => Estudiante(
        idEstudiante: json['id_estudiante'] as int,
        dni: json['dni'] as String,
        nombres: json['nombres'] as String,
        apellidos: json['apellidos'] as String,
        fechaNacimiento: json['fecha_nacimiento'] as String?,
        cantidadCopas: json['cantidad_copas'] as int? ?? 0,
        estado: json['estado'] as String,
        idDocente: json['id_docente'] as int?,
        idGrado: json['id_grado'] as int,
        grado: json['grado'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id_estudiante': idEstudiante,
        'dni': dni,
        'nombres': nombres,
        'apellidos': apellidos,
        'fecha_nacimiento': fechaNacimiento,
        'cantidad_copas': cantidadCopas,
        'estado': estado,
        'id_docente': idDocente,
        'id_grado': idGrado,
        'grado': grado,
      };
}

/// Perfil del estudiante (HUE13): datos, edad y contador de cupo.
class Perfil {
  final Estudiante estudiante;
  final int? edad;
  final int descargasActivas;
  final int limiteDescargas;

  const Perfil({
    required this.estudiante,
    this.edad,
    required this.descargasActivas,
    required this.limiteDescargas,
  });

  /// Indicador tipo "7 de 10".
  String get textoCupo => '$descargasActivas de $limiteDescargas';

  bool get cupoLleno => descargasActivas >= limiteDescargas;

  factory Perfil.fromJson(Map<String, dynamic> json) => Perfil(
        estudiante: Estudiante.fromJson(json),
        edad: json['edad'] as int?,
        descargasActivas: json['descargas_activas'] as int? ?? 0,
        limiteDescargas:
            json['limite_descargas'] as int? ?? limiteDescargasPorDefecto,
      );
}
