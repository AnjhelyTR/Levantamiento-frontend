/// Tabla `docente` (sin la contraseña, que nunca sale del servidor).
class Docente {
  final int idDocente;
  final String nombres;
  final String apellidos;
  final String correo;
  final String estado;
  final int? idInstitucion;

  const Docente({
    required this.idDocente,
    required this.nombres,
    required this.apellidos,
    required this.correo,
    required this.estado,
    this.idInstitucion,
  });

  bool get activo => estado == 'AC';

  String get nombreCompleto => '$nombres $apellidos';

  factory Docente.fromJson(Map<String, dynamic> json) => Docente(
        idDocente: json['id_docente'] as int,
        nombres: json['nombres'] as String,
        apellidos: json['apellidos'] as String,
        correo: json['correo'] as String,
        estado: json['estado'] as String? ?? 'AC',
        idInstitucion: json['id_institucion'] as int?,
      );
}
