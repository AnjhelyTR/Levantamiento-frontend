/// Respuesta de registro / inicio de sesión (HUE01 estudiante, HUD01 docente).
///
/// También es lo que se guarda en el dispositivo para mantener la sesión
/// sin conexión.
class AuthRespuesta {
  final String token;
  final String rol; // 'estudiante' | 'docente'
  final int idUsuario;
  final String nombres;
  final String apellidos;
  final String? dni;
  final String? correo;

  const AuthRespuesta({
    required this.token,
    required this.rol,
    required this.idUsuario,
    required this.nombres,
    required this.apellidos,
    this.dni,
    this.correo,
  });

  bool get esDocente => rol == 'docente';

  String get nombreCompleto => '$nombres $apellidos'.trim();

  factory AuthRespuesta.fromJson(Map<String, dynamic> json) => AuthRespuesta(
        token: json['token'] as String,
        rol: json['rol'] as String? ?? 'estudiante',
        idUsuario: json['id_usuario'] as int? ?? 0,
        nombres: json['nombres'] as String? ?? '',
        apellidos: json['apellidos'] as String? ?? '',
        dni: json['dni'] as String?,
        correo: json['correo'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'token': token,
        'rol': rol,
        'id_usuario': idUsuario,
        'nombres': nombres,
        'apellidos': apellidos,
        'dni': dni,
        'correo': correo,
      };
}
