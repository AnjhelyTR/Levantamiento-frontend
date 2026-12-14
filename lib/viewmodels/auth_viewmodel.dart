import '../core/errors.dart';
import '../models/auth.dart';
import '../services/auth_service.dart';
import '../services/session_service.dart';
import 'base_viewmodel.dart';

export 'base_viewmodel.dart' show UiState;

/// Sesión de la app: estudiante (HUE01, DNI + clave de 8 dígitos) o docente
/// (HUD01, correo de Gmail + contraseña). La sesión se guarda en el
/// dispositivo para seguir dentro sin conexión.
class AuthViewModel extends BaseViewModel {
  final AuthService _authService;
  final SessionService _sessionService;

  AuthViewModel({AuthService? authService, SessionService? sessionService})
      : _authService = authService ?? AuthService(),
        _sessionService = sessionService ?? SessionService();

  AuthRespuesta? sesion;
  bool _cerrando = false;

  bool get isAuthenticated => sesion != null;
  bool get esDocente => sesion?.esDocente ?? false;
  String? get token => sesion?.token;
  String? get dni => sesion?.dni;
  String? get correo => sesion?.correo;
  String get nombre => sesion?.nombreCompleto ?? '';

  /// Sin una sesión guardada, entrar o registrarse necesita internet.
  static const mensajeNecesitaInternetParaEntrar =
      'Necesitas internet para iniciar sesión';

  static bool dniValido(String dni) => RegExp(r'^\d{8}$').hasMatch(dni);

  static bool claveValida(String clave) => RegExp(r'^\d{8}$').hasMatch(clave);

  static bool correoValido(String correo) =>
      RegExp(r'^[a-z0-9._%+-]+@gmail\.com$').hasMatch(correo.trim().toLowerCase());

  /// Largo mínimo al crear o editar un docente desde "Gestionar docentes".
  static bool contrasenaDocenteValida(String contrasena) =>
      contrasena.length >= 6;

  /// Texto de la regla del registro del docente (HUD01).
  static const mensajeContrasenaRegistroDocente =
      'La contraseña debe tener al menos 8 caracteres, con una mayúscula, '
      'una minúscula y un número';

  /// Regla SOLO del registro del docente: 8 o más caracteres con una
  /// mayúscula, una minúscula y un número. El inicio de sesión no la aplica
  /// (los docentes con contraseñas anteriores siguen entrando) y el estudiante
  /// conserva su clave de 8 dígitos.
  static bool contrasenaRegistroDocenteValida(String contrasena) {
    bool esMayuscula(String c) => c != c.toLowerCase() && c == c.toUpperCase();
    bool esMinuscula(String c) => c != c.toUpperCase() && c == c.toLowerCase();
    final letras = contrasena.split('');
    return contrasena.length >= 8 &&
        letras.any(esMayuscula) &&
        letras.any(esMinuscula) &&
        RegExp(r'[0-9]').hasMatch(contrasena);
  }

  Future<void> _autenticar(Future<AuthRespuesta> Function() llamada) async {
    final exito = await ejecutar(() async {
      final AuthRespuesta respuesta;
      try {
        respuesta = await llamada();
      } on ApiException catch (e) {
        // Sin sesión guardada hace falta internet para entrar.
        if (e.statusCode == 0) {
          throw const ApiException(0, mensajeNecesitaInternetParaEntrar);
        }
        rethrow;
      }
      await _sessionService.saveSession(respuesta);
      sesion = respuesta;
    });
    if (!exito) sesion = null;
  }

  // ── Estudiante (HUE01) ─────────────────────────────────────────────────

  Future<void> register({
    required String dni,
    required String nombres,
    required String apellidos,
    String? fechaNacimiento,
    required String clave,
    required String confirmarClave,
    required int idGrado,
  }) async {
    if (!dniValido(dni)) return fallar('El DNI debe tener 8 dígitos');
    if (nombres.trim().isEmpty || apellidos.trim().isEmpty) {
      return fallar('Nombres y apellidos son obligatorios');
    }
    if (!claveValida(clave)) return fallar('La clave debe tener 8 dígitos');
    if (clave != confirmarClave) return fallar('Las claves no coinciden');

    await _autenticar(
      () => _authService.registrarEstudiante(
        dni: dni,
        nombres: nombres.trim(),
        apellidos: apellidos.trim(),
        fechaNacimiento: fechaNacimiento,
        clave: clave,
        idGrado: idGrado,
      ),
    );
  }

  Future<void> login({required String dni, required String clave}) async {
    if (!dniValido(dni)) return fallar('El DNI debe tener 8 dígitos');
    if (!claveValida(clave)) return fallar('La clave debe tener 8 dígitos');
    await _autenticar(() => _authService.loginEstudiante(dni: dni, clave: clave));
  }

  // ── Docente (HUD01) ────────────────────────────────────────────────────

  Future<void> registerDocente({
    required String nombres,
    required String apellidos,
    required String correo,
    required String contrasena,
    required String confirmarContrasena,
    required int? idInstitucion,
  }) async {
    if (nombres.trim().isEmpty || apellidos.trim().isEmpty) {
      return fallar('Nombres y apellidos son obligatorios');
    }
    if (idInstitucion == null) {
      return fallar('Selecciona tu institución educativa');
    }
    if (!correoValido(correo)) {
      return fallar('El correo debe ser una cuenta de Gmail');
    }
    if (!contrasenaRegistroDocenteValida(contrasena)) {
      return fallar(mensajeContrasenaRegistroDocente);
    }
    if (contrasena != confirmarContrasena) {
      return fallar('Las contraseñas no coinciden');
    }

    await _autenticar(
      () => _authService.registrarDocente(
        nombres: nombres.trim(),
        apellidos: apellidos.trim(),
        correo: correo.trim().toLowerCase(),
        contrasena: contrasena,
        idInstitucion: idInstitucion,
      ),
    );
  }

  Future<void> loginDocente({
    required String correo,
    required String contrasena,
  }) async {
    if (!correoValido(correo)) {
      return fallar('El correo debe ser una cuenta de Gmail');
    }
    if (contrasena.isEmpty) return fallar('Escribe tu contraseña');
    await _autenticar(
      () => _authService.loginDocente(
        correo: correo.trim().toLowerCase(),
        contrasena: contrasena,
      ),
    );
  }

  // ── Sesión guardada ────────────────────────────────────────────────────

  /// Recupera la sesión del dispositivo SIN llamar al servidor, para que la app
  /// abra directo sin conexión (HUD01), como WhatsApp. Solo se descarta si
  /// pasaron 30 días desde el último inicio de sesión exitoso; no depende de si
  /// hay red. En ese caso se borra la sesión pero no los datos locales (puede
  /// haber estudiantes pendientes de sincronizar).
  Future<void> restoreSession() async {
    final guardada = await _sessionService.readSession();
    if (guardada != null && await _sessionService.estaVencida()) {
      await _sessionService.clearSession();
      sesion = null;
    } else {
      sesion = guardada;
    }
    notifyListeners();
  }

  /// "Cerrar sesión": borra SOLO la sesión (token, datos del usuario y fecha de
  /// último inicio). Los libros descargados, las preferencias y los estudiantes
  /// pendientes de sincronizar se conservan. Sin conexión también cierra (el
  /// aviso al servidor es opcional).
  Future<void> logout() async {
    final actual = sesion;
    _cerrando = true;
    try {
      if (actual != null) {
        try {
          await _authService.logout(actual.token);
        } catch (_) {
          // Sin conexión o token vencido: igual se cierra la sesión local.
        }
      }
      await _sessionService.clearSession();
      sesion = null;
      uiState = UiState.idle;
      errorMessage = null;
      notifyListeners();
    } finally {
      _cerrando = false;
    }
  }

  /// El servidor respondió 401 estando en línea: la sesión ya no vale. Se borra
  /// la sesión y se conserva todo lo demás (estudiantes pendientes de
  /// sincronizar, libros descargados). Devuelve `true` si cerró una sesión
  /// abierta.
  Future<bool> cerrarPorSesionInvalida() async {
    if (sesion == null || _cerrando) return false;
    sesion = null;
    uiState = UiState.idle;
    errorMessage = null;
    notifyListeners();
    await _sessionService.clearSession();
    return true;
  }
}
