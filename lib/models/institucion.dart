/// Tabla `institucion_educativa` (solo lectura).
class Institucion {
  final int idInstitucion;
  final String? numero;
  final String nombre;
  final String? direccion;
  final String estado;
  final int idDistrito;

  const Institucion({
    required this.idInstitucion,
    this.numero,
    required this.nombre,
    this.direccion,
    required this.estado,
    required this.idDistrito,
  });

  bool get activa => estado == 'AC';

  factory Institucion.fromJson(Map<String, dynamic> json) => Institucion(
        idInstitucion: json['id_institucion'] as int,
        numero: json['numero'] as String?,
        nombre: json['nombre'] as String,
        direccion: json['direccion'] as String?,
        estado: json['estado'] as String? ?? 'AC',
        idDistrito: json['id_distrito'] as int,
      );
}
