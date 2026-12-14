import 'dart:convert';
import 'dart:io' show SocketException;

import 'package:flutter_application_01/core/api_client.dart';
import 'package:flutter_application_01/core/errors.dart';
import 'package:flutter_application_01/models/auth.dart';
import 'package:flutter_application_01/services/almacen_local_service.dart';
import 'package:flutter_application_01/services/auth_service.dart';
import 'package:flutter_application_01/services/session_service.dart';
import 'package:flutter_application_01/viewmodels/auth_viewmodel.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthService extends AuthService {
  _FakeAuthService({this.respuesta, this.error});

  AuthRespuesta? respuesta;
  ApiException? error;
  int llamadas = 0;
  String? ultimoCorreo;
  bool logoutLlamado = false;

  Future<AuthRespuesta> _responder() {
    llamadas++;
    final err = error;
    if (err != null) return Future.error(err);
    return Future.value(respuesta!);
  }

  @override
  Future<AuthRespuesta> loginEstudiante({required String dni, required String clave}) =>
      _responder();

  @override
  Future<AuthRespuesta> registrarEstudiante({
    required String dni,
    required String nombres,
    required String apellidos,
    String? fechaNacimiento,
    required String clave,
    required int idGrado,
  }) =>
      _responder();

  @override
  Future<AuthRespuesta> loginDocente({
    required String correo,
    required String contrasena,
  }) {
    ultimoCorreo = correo;
    return _responder();
  }

  @override
  Future<AuthRespuesta> registrarDocente({
    required String nombres,
    required String apellidos,
    required String correo,
    required String contrasena,
    required int idInstitucion,
  }) {
    ultimoCorreo = correo;
    return _responder();
  }

  @override
  Future<void> logout(String token) async {
    logoutLlamado = true;
    final err = error;
    if (err != null) throw err;
  }
}

class _FakeSessionService extends SessionService {
  _FakeSessionService({this.sesion});

  AuthRespuesta? sesion;

  @override
  Future<void> saveSession(AuthRespuesta valor) async => sesion = valor;

  @override
  Future<AuthRespuesta?> readSession() async => sesion;

  @override
  Future<void> clearSession() async => sesion = null;
}

const _estudiante = AuthRespuesta(
  token: 'token-estudiante',
  rol: 'estudiante',
  idUsuario: 1,
  nombres: 'Ana',
  apellidos: 'Perez',
  dni: '12345678',
);

const _docente = AuthRespuesta(
  token: 'token-docente',
  rol: 'docente',
  idUsuario: 4,
  nombres: 'Luz',
  apellidos: 'Rojas',
  correo: 'luz@gmail.com',
);

void main() {
  test('login pasa loading → success y guarda la sesión', () async {
    final sesiones = _FakeSessionService();
    final vm = AuthViewModel(
      authService: _FakeAuthService(respuesta: _estudiante),
      sessionService: sesiones,
    );
    final estados = <UiState>[];
    vm.addListener(() => estados.add(vm.uiState));

    await vm.login(dni: '12345678', clave: '12345678');

    expect(estados, [UiState.loading, UiState.success]);
    expect(vm.isAuthenticated, isTrue);
    expect(vm.esDocente, isFalse);
    expect(vm.dni, '12345678');
    expect(sesiones.sesion?.token, 'token-estudiante');
  });

  test('la clave debe tener exactamente 8 dígitos', () async {
    final service = _FakeAuthService(respuesta: _estudiante);
    final vm = AuthViewModel(
      authService: service,
      sessionService: _FakeSessionService(),
    );

    for (final clave in ['1234', '123456789', 'abcdefgh']) {
      await vm.login(dni: '12345678', clave: clave);
      expect(vm.uiState, UiState.error);
      expect(vm.errorMessage, 'La clave debe tener 8 dígitos');
    }
    expect(service.llamadas, 0);
  });

  test('DNI inválido no llama al servicio', () async {
    final service = _FakeAuthService(respuesta: _estudiante);
    final vm = AuthViewModel(
      authService: service,
      sessionService: _FakeSessionService(),
    );

    await vm.login(dni: '123', clave: '12345678');

    expect(vm.errorMessage, 'El DNI debe tener 8 dígitos');
    expect(service.llamadas, 0);
  });

  test('error de la API → UiState.error con su mensaje', () async {
    final vm = AuthViewModel(
      authService: _FakeAuthService(
        error: const ApiException(401, 'DNI o clave incorrectos'),
      ),
      sessionService: _FakeSessionService(),
    );

    await vm.login(dni: '12345678', clave: '12345678');

    expect(vm.uiState, UiState.error);
    expect(vm.errorMessage, 'DNI o clave incorrectos');
    expect(vm.isAuthenticated, isFalse);
  });

  test('registro exige que las claves coincidan', () async {
    final service = _FakeAuthService(respuesta: _estudiante);
    final vm = AuthViewModel(
      authService: service,
      sessionService: _FakeSessionService(),
    );

    await vm.register(
      dni: '12345678',
      nombres: 'Ana',
      apellidos: 'Perez',
      clave: '12345678',
      confirmarClave: '87654321',
      idGrado: 1,
    );

    expect(vm.errorMessage, 'Las claves no coinciden');
    expect(service.llamadas, 0);
  });

  test('docente inicia sesión con correo de Gmail en minúsculas', () async {
    final service = _FakeAuthService(respuesta: _docente);
    final vm = AuthViewModel(
      authService: service,
      sessionService: _FakeSessionService(),
    );

    await vm.loginDocente(correo: ' Luz@Gmail.com ', contrasena: 'secreta1');

    expect(vm.uiState, UiState.success);
    expect(vm.esDocente, isTrue);
    expect(service.ultimoCorreo, 'luz@gmail.com');
  });

  test('docente con correo que no es de Gmail no llama al servicio', () async {
    final service = _FakeAuthService(respuesta: _docente);
    final vm = AuthViewModel(
      authService: service,
      sessionService: _FakeSessionService(),
    );

    await vm.loginDocente(correo: 'luz@hotmail.com', contrasena: 'secreta1');

    expect(vm.errorMessage, 'El correo debe ser una cuenta de Gmail');
    expect(service.llamadas, 0);
  });

  group('contraseña del registro del docente (8+, mayúscula, minúscula, número)', () {
    test('acepta las que cumplen la regla', () {
      for (final ok in ['Abcdefg1', 'Secreta123', 'Ñandu2024x', 'Pa55word!', 'aB3${'x' * 30}']) {
        expect(AuthViewModel.contrasenaRegistroDocenteValida(ok), isTrue, reason: ok);
      }
    });

    test('rechaza las que no la cumplen', () {
      const debiles = {
        'Abc1': 'muy corta',
        'Abcdef1': '7 caracteres',
        'abcdefg1': 'sin mayúscula',
        'ABCDEFG1': 'sin minúscula',
        'Abcdefgh': 'sin número',
        '12345678': 'solo números',
        'secreta1': 'la regla anterior (6+) ya no basta',
        '        ': 'solo espacios',
      };
      debiles.forEach((contrasena, motivo) {
        expect(AuthViewModel.contrasenaRegistroDocenteValida(contrasena), isFalse, reason: motivo);
      });
    });

    test('el registro muestra el mensaje de la regla y no llama al servidor', () async {
      final service = _FakeAuthService(respuesta: _docente);
      final vm = AuthViewModel(authService: service, sessionService: _FakeSessionService());

      await vm.registerDocente(
        nombres: 'Luz',
        apellidos: 'Rojas',
        correo: 'luz@gmail.com',
        contrasena: 'secreta1',
        confirmarContrasena: 'secreta1',
        idInstitucion: 1,
      );

      expect(vm.uiState, UiState.error);
      expect(
        vm.errorMessage,
        'La contraseña debe tener al menos 8 caracteres, con una mayúscula, '
        'una minúscula y un número',
      );
      expect(service.llamadas, 0);
    });

    test('una contraseña que cumple la regla se registra', () async {
      final service = _FakeAuthService(respuesta: _docente);
      final vm = AuthViewModel(authService: service, sessionService: _FakeSessionService());

      await vm.registerDocente(
        nombres: 'Luz',
        apellidos: 'Rojas',
        correo: 'luz@gmail.com',
        contrasena: 'Secreta1x',
        confirmarContrasena: 'Secreta1x',
        idInstitucion: 1,
      );

      expect(vm.uiState, UiState.success);
      expect(service.llamadas, 1);
    });

    test('el login NO aplica la regla: un docente con una contraseña simple entra', () async {
      final service = _FakeAuthService(respuesta: _docente);
      final vm = AuthViewModel(authService: service, sessionService: _FakeSessionService());

      await vm.loginDocente(correo: 'luz@gmail.com', contrasena: 'abc');

      expect(vm.uiState, UiState.success);
      expect(vm.errorMessage, isNull);
      expect(service.llamadas, 1);
    });

    test('el estudiante conserva su clave de 8 dígitos (no la regla del docente)', () async {
      final service = _FakeAuthService(respuesta: _estudiante);
      final vm = AuthViewModel(authService: service, sessionService: _FakeSessionService());

      await vm.register(
        dni: '12345678',
        nombres: 'Ana',
        apellidos: 'Perez',
        clave: 'Abcdefg1',
        confirmarClave: 'Abcdefg1',
        idGrado: 1,
      );
      expect(vm.errorMessage, 'La clave debe tener 8 dígitos');
      expect(service.llamadas, 0);

      await vm.register(
        dni: '12345678',
        nombres: 'Ana',
        apellidos: 'Perez',
        clave: '12345678',
        confirmarClave: '12345678',
        idGrado: 1,
      );
      expect(vm.uiState, UiState.success);
    });

    test('la gestión de docentes conserva su regla de 6 caracteres', () {
      expect(AuthViewModel.contrasenaDocenteValida('abcdef'), isTrue);
      expect(AuthViewModel.contrasenaDocenteValida('abcde'), isFalse);
    });
  });

  test('restoreSession recupera la sesión guardada sin llamar al servidor',
      () async {
    final service = _FakeAuthService();
    final vm = AuthViewModel(
      authService: service,
      sessionService: _FakeSessionService(sesion: _docente),
    );

    await vm.restoreSession();

    expect(vm.isAuthenticated, isTrue);
    expect(vm.esDocente, isTrue);
    expect(vm.correo, 'luz@gmail.com');
    expect(service.llamadas, 0);
  });

  test('logout borra la sesión local aunque no haya conexión', () async {
    final sesiones = _FakeSessionService(sesion: _estudiante);
    final service = _FakeAuthService(
      error: const ApiException(0, 'Sin conexión con el servidor'),
    );
    final vm = AuthViewModel(authService: service, sessionService: sesiones);
    await vm.restoreSession();

    await vm.logout();

    expect(service.logoutLlamado, isTrue);
    expect(vm.isAuthenticated, isFalse);
    expect(sesiones.sesion, isNull);
  });

  group('sesión persistente: abre sin red y vence a los 30 días', () {
    late DateTime ahora;

    SessionService sesionReal() => SessionService(
          almacen: const FlutterSecureStorage(),
          ahora: () => ahora,
        );

    AuthViewModel crear(_FakeAuthService servidor) =>
        AuthViewModel(authService: servidor, sessionService: sesionReal());

    /// Lo que NO es sesión: descargas de libros, opciones y colas.
    const otrosDatos = {
      'descargar_libros': false,
      'ids_libros_descargados': '[7]',
      'libro_contenido_7': '{"id_libro":7}',
      'cola_lecturas': '[]',
      'cola_partidas_offline': '[3]',
    };

    Future<void> expectOtrosDatosIntactos() async {
      final prefs = await SharedPreferences.getInstance();
      for (final e in otrosDatos.entries) {
        expect(prefs.get(e.key), e.value, reason: 'se perdió ${e.key}');
      }
    }

    setUp(() {
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({...otrosDatos});
      ahora = DateTime(2026, 12, 1, 10);
    });

    test('sesión restaurada sin red: entra directo y no llama al servidor', () async {
      await sesionReal().saveSession(_docente); // login hecho con internet
      ahora = ahora.add(const Duration(days: 12)); // días después, sin internet
      final servidor = _FakeAuthService(
        error: const ApiException(0, 'Sin conexión con el servidor'),
      );
      final vm = crear(servidor);

      await vm.restoreSession();

      expect(vm.isAuthenticated, isTrue);
      expect(vm.esDocente, isTrue);
      expect(vm.correo, 'luz@gmail.com');
      expect(servidor.llamadas, 0);
      expect(servidor.logoutLlamado, isFalse);
      // Sin red la sesión nunca se borra: sigue ahí en la próxima apertura.
      expect((await sesionReal().readSession())?.token, 'token-docente');
      await expectOtrosDatosIntactos();
    });

    test('un día antes de los 30 días la sesión sigue vigente', () async {
      await sesionReal().saveSession(_estudiante);
      ahora = ahora.add(const Duration(days: 29, hours: 23));
      final vm = crear(_FakeAuthService());

      await vm.restoreSession();

      expect(vm.isAuthenticated, isTrue);
    });

    test('sesión vencida a los 30 días: pide iniciar sesión, sin tocar los datos locales',
        () async {
      await sesionReal().saveSession(_docente);
      ahora = ahora.add(const Duration(days: 30));
      final servidor = _FakeAuthService();
      final vm = crear(servidor);

      await vm.restoreSession();

      expect(vm.isAuthenticated, isFalse);
      expect(await sesionReal().readSession(), isNull);
      expect(await sesionReal().readUltimoInicio(), isNull);
      expect(servidor.llamadas, 0);
      // Vencer borra la sesión, no las descargas ni las colas pendientes.
      await expectOtrosDatosIntactos();
    });

    test('iniciar sesión vuelve a empezar la cuenta de los 30 días', () async {
      await sesionReal().saveSession(_docente);
      ahora = ahora.add(const Duration(days: 29));
      await sesionReal().saveSession(_docente); // nuevo inicio exitoso
      ahora = ahora.add(const Duration(days: 29));

      expect(await sesionReal().estaVencida(), isFalse);
    });

    test('sin sesión guardada, entrar sin internet explica que hace falta internet',
        () async {
      final vm = crear(_FakeAuthService(
        error: const ApiException(0, 'Sin conexión con el servidor'),
      ));

      await vm.loginDocente(correo: 'luz@gmail.com', contrasena: 'secreto1');

      expect(vm.isAuthenticated, isFalse);
      expect(vm.errorMessage, 'Necesitas internet para iniciar sesión');
      expect(await sesionReal().readSession(), isNull);
    });

    test('"Cerrar sesión" sin red borra solo la sesión: conserva descargas y preferencias',
        () async {
      await sesionReal().saveSession(_docente);
      final vm = crear(_FakeAuthService(
        error: const ApiException(0, 'Sin conexión con el servidor'),
      ));
      await vm.restoreSession();

      await vm.logout();

      expect(vm.isAuthenticated, isFalse);
      expect(await sesionReal().readSession(), isNull); // token y datos del usuario
      expect(await sesionReal().readUltimoInicio(), isNull); // fecha de último inicio
      const almacen = FlutterSecureStorage();
      expect(await almacen.read(key: 'sesion_booki'), isNull);
      expect(await almacen.read(key: 'ultimo_inicio_exitoso'), isNull);
      // "Descargar libros", libros descargados y colas siguen ahí.
      await expectOtrosDatosIntactos();
      final almacenLocal = AlmacenLocalService();
      expect(await almacenLocal.leerDescargarLibros(), isFalse);
      expect(await almacenLocal.idsDescargados(), [7]);
    });

    test('"Cerrar sesión" no borra otras claves del almacén seguro', () async {
      FlutterSecureStorage.setMockInitialValues({'otra_clave': 'valor'});
      await sesionReal().saveSession(_docente);
      final vm = crear(_FakeAuthService());
      await vm.restoreSession();

      await vm.logout();

      expect(await const FlutterSecureStorage().read(key: 'otra_clave'), 'valor');
    });

    test('un 401 en línea cierra la sesión pero conserva los datos locales', () async {
      await sesionReal().saveSession(_docente);
      final vm = crear(_FakeAuthService());
      await vm.restoreSession();

      expect(await vm.cerrarPorSesionInvalida(), isTrue);
      expect(vm.isAuthenticated, isFalse);
      expect(await sesionReal().readSession(), isNull);
      await expectOtrosDatosIntactos(); // lo pendiente de sincronizar se conserva
      expect(await vm.cerrarPorSesionInvalida(), isFalse); // ya no hay sesión
    });

    test('la sesión de versiones anteriores (shared_preferences) se migra sin cerrarla',
        () async {
      SharedPreferences.setMockInitialValues({
        'sesion_booki': jsonEncode(_docente.toJson()),
      });
      final vm = crear(_FakeAuthService());

      await vm.restoreSession();

      expect(vm.isAuthenticated, isTrue);
      expect(vm.token, 'token-docente'); // el mismo token: no se cierra la sesión
      expect(await sesionReal().readUltimoInicio(), ahora.toUtc()); // cuenta desde hoy
      expect(await const FlutterSecureStorage().read(key: 'sesion_booki'), isNotNull);
      expect((await SharedPreferences.getInstance()).getString('sesion_booki'), isNull);

      // Días después, sin red: la sesión migrada sigue vigente.
      ahora = ahora.add(const Duration(days: 10));
      final despues = crear(_FakeAuthService());
      await despues.restoreSession();
      expect(despues.isAuthenticated, isTrue);
    });
  });

  group('ApiClient avisa del 401 solo con token', () {
    // Env.apiBaseUrl lee dotenv: sin .env usa los valores por defecto.
    setUpAll(() => dotenv.loadFromString(isOptional: true));
    tearDown(() => ApiClient.alSesionInvalida = null);

    ApiClient clienteQueResponde(int estado) => ApiClient(
          httpClient: MockClient(
            (_) async => http.Response('{"detail":"Debes iniciar sesión"}', estado),
          ),
        );

    test('401 con token: avisa que la sesión ya no es válida', () async {
      var avisos = 0;
      ApiClient.alSesionInvalida = () => avisos++;

      await expectLater(
        clienteQueResponde(401).get('/api/estudiante', token: 'vencido'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'estado', 401)),
      );
      expect(avisos, 1);
    });

    test('401 de un login fallido (sin token) no cierra nada', () async {
      var avisos = 0;
      ApiClient.alSesionInvalida = () => avisos++;

      await expectLater(
        clienteQueResponde(401).post('/api/auth/docente/login', body: {}),
        throwsA(isA<ApiException>()),
      );
      expect(avisos, 0);
    });

    test('sin conexión (sin respuesta) nunca avisa de sesión inválida', () async {
      var avisos = 0;
      ApiClient.alSesionInvalida = () => avisos++;
      final cliente = ApiClient(
        httpClient: MockClient((_) async => throw const SocketException('sin red')),
      );

      await expectLater(
        cliente.get('/api/estudiante', token: 't'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'estado', 0)),
      );
      expect(avisos, 0);
    });
  });
}
