import 'dart:async';

import 'package:flutter_application_01/core/errors.dart';
import 'package:flutter_application_01/models/auth.dart';
import 'package:flutter_application_01/models/estudiante_local.dart';
import 'package:flutter_application_01/services/conexion_service.dart';
import 'package:flutter_application_01/services/estudiante_service.dart';
import 'package:flutter_application_01/services/estudiantes_locales_service.dart';
import 'package:flutter_application_01/services/session_service.dart';
import 'package:flutter_application_01/services/sincronizador_estudiantes.dart';
import 'package:flutter_application_01/viewmodels/importar_estudiantes_viewmodel.dart';
import 'package:flutter_application_01/viewmodels/sincronizacion_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _sinConexion = ApiException(0, 'Sin conexión con el servidor');

const _docente = AuthRespuesta(
  token: 't',
  rol: 'docente',
  idUsuario: 4,
  nombres: 'Luisa',
  apellidos: 'Rojas',
  correo: 'luisa@gmail.com',
);

const _estudiante = AuthRespuesta(
  token: 't',
  rol: 'estudiante',
  idUsuario: 9,
  nombres: 'Ana',
  apellidos: 'Perez',
  dni: '44556677',
);

class _SesionFalsa extends SessionService {
  _SesionFalsa(this.sesion);
  AuthRespuesta? sesion;

  @override
  Future<AuthRespuesta?> readSession() async => sesion;
}

/// Red falsa: el test decide cuándo "vuelve la conexión".
class _ConexionFalsa extends ConexionService {
  bool inicial = false;
  final controlador = StreamController<bool>.broadcast();

  @override
  Future<bool> hayConexion() async => inicial;

  @override
  Stream<bool> get cambios => controlador.stream;

  void emitir(bool hay) => controlador.add(hay);
}

class _RemotoFalso extends EstudianteService {
  int llamadas = 0;
  final List<Object?> fallos = [];
  Completer<void>? bloqueo; // para dejar un envío "en vuelo"

  @override
  Future<ResultadoImportacion> importar(List<Map<String, dynamic>> filas) async {
    llamadas++;
    if (bloqueo != null) await bloqueo!.future;
    if (fallos.isNotEmpty) {
      final fallo = fallos.removeAt(0);
      if (fallo != null) throw fallo;
    }
    return ResultadoImportacion(creados: filas.length);
  }
}

EstudianteLocal _est(String dni, {int docente = 4, int fila = 2}) => EstudianteLocal(
      idDocente: docente,
      dni: dni,
      nombres: 'Ana',
      apellidos: 'Perez',
      grado: 3,
      fila: fila,
    );

/// Espera (con tiempo límite) a que se cumpla [condicion]; los envíos usan
/// SQLite real y son asíncronos.
Future<void> _esperar(bool Function() condicion) async {
  for (var i = 0; i < 400 && !condicion(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(condicion(), isTrue, reason: 'no se cumplió a tiempo');
}

void main() {
  sqfliteFfiInit();

  late EstudiantesLocalesService local;
  late _RemotoFalso remoto;
  late _ConexionFalsa red;
  late _SesionFalsa sesion;
  late SincronizacionViewModel vm;

  setUp(() {
    local = EstudiantesLocalesService(fabrica: databaseFactoryFfi, ruta: inMemoryDatabasePath);
    remoto = _RemotoFalso();
    red = _ConexionFalsa();
    sesion = _SesionFalsa(_docente);
    vm = SincronizacionViewModel(
      conexion: red,
      local: local,
      sincronizador: SincronizadorEstudiantes(remoto: remoto, local: local),
      sesion: sesion,
    );
  });

  tearDown(() async {
    vm.dispose();
    await red.controlador.close();
    await local.cerrar();
  });

  group('sincronización automática al volver la conexión (HUD04)', () {
    test('al volver la red envía los pendientes SIN que nadie lo pida', () async {
      await local.guardarImportados([_est('11111111'), _est('22222222', fila: 3)]);
      await vm.iniciar(); // arranca sin internet
      expect(vm.hayConexion, isFalse);
      expect(vm.pendientes, 2);
      expect(remoto.llamadas, 0);

      red.emitir(true); // vuelve el internet

      await _esperar(() => vm.version > 0 && !vm.sincronizando);
      expect(remoto.llamadas, 1);
      expect(vm.pendientes, 0);
      expect(vm.hayConexion, isTrue);
      expect(vm.resultado!.completo, isTrue);
      expect(vm.resultado!.creados, 2);
      expect(await local.contarPendientes(4), 0);
    });

    test('importación sin red: queda pendiente en SQLite y se envía sola al volver la red; '
        'si el envío falla no se pierde nada y se reintenta', () async {
      await vm.iniciar(); // sin internet
      final importar = ImportarEstudiantesViewModel(local: local, sesion: sesion)
        ..lectura = const ResultadoLectura(validas: [
          FilaValida(fila: 2, dni: '11111111', nombres: 'Ana', apellidos: 'Perez', grado: 3),
          FilaValida(fila: 3, dni: '22222222', nombres: 'Luis', apellidos: 'Gomez', grado: 4),
        ]);

      expect(await importar.guardar(), isTrue); // guardar no necesita red
      await vm.refrescarPendientes();
      expect(vm.pendientes, 2);
      expect((await local.pendientes(4)).map((e) => e.dni), ['11111111', '22222222']);
      expect(remoto.llamadas, 0);

      // Vuelve la red, pero el servidor todavía no responde: sigue pendiente.
      remoto.fallos.add(_sinConexion);
      red.emitir(true);
      await _esperar(() => vm.version > 0 && !vm.sincronizando);
      expect(remoto.llamadas, 1);
      expect(vm.pendientes, 2);
      expect(await local.contarPendientes(4), 2);

      // Próxima reconexión: se envía y se marca como sincronizado.
      red.emitir(false);
      red.emitir(true);
      await _esperar(() => vm.version > 1 && !vm.sincronizando);
      expect(remoto.llamadas, 2);
      expect(vm.pendientes, 0);
      expect(await local.contarPendientes(4), 0);
      expect((await local.listar(4)).every((e) => !e.syncPendiente), isTrue);
    });

    test('si la app arranca con internet y hay pendientes, los envía al iniciar', () async {
      await local.guardarImportados([_est('11111111')]);
      red.inicial = true;

      await vm.iniciar();

      expect(remoto.llamadas, 1);
      expect(vm.pendientes, 0);
    });

    test('al arrancar sin pendientes no llama al servidor', () async {
      red.inicial = true;
      await vm.iniciar();
      expect(remoto.llamadas, 0);
      expect(vm.resultado, isNull);
    });

    test('si se pierde la red no intenta enviar y avisa que no hay internet', () async {
      await local.guardarImportados([_est('11111111')]);
      red.inicial = true;
      remoto.fallos.add(_sinConexion);
      await vm.iniciar();

      red.emitir(false);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(vm.hayConexion, isFalse);
      expect(vm.sinConexion, isTrue);
      expect(remoto.llamadas, 1); // solo el intento fallido del arranque
      expect(vm.pendientes, 1);
    });

    test('con red pero servidor inalcanzable queda pendiente y reintenta en la próxima reconexión', () async {
      await local.guardarImportados([_est('11111111')]);
      red.inicial = true;
      remoto.fallos.add(_sinConexion);
      await vm.iniciar();

      expect(vm.pendientes, 1);
      expect(vm.resultado!.sinConexion, isTrue);
      expect(vm.hayConexion, isFalse); // la pantalla muestra "sin internet"

      red.emitir(false);
      red.emitir(true); // la red se reconecta
      await _esperar(() => vm.pendientes == 0 && !vm.sincronizando);

      expect(remoto.llamadas, 2);
      expect(vm.resultado!.completo, isTrue);
    });

    test('dos avisos de conexión seguidos no envían la lista dos veces', () async {
      await local.guardarImportados([_est('11111111')]);
      await vm.iniciar();
      remoto.bloqueo = Completer<void>(); // el primer envío queda en vuelo

      red.emitir(true);
      await _esperar(() => remoto.llamadas == 1);
      red.emitir(false);
      red.emitir(true); // la red parpadea mientras se envía
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(remoto.llamadas, 1);
      expect(vm.sincronizando, isTrue);

      remoto.bloqueo!.complete();
      await _esperar(() => !vm.sincronizando);
      expect(remoto.llamadas, 1);
      expect(vm.pendientes, 0);
    });

    test('al terminar cada envío sube version para que las pantallas recarguen', () async {
      await local.guardarImportados([_est('11111111')]);
      await vm.iniciar();
      final antes = vm.version;

      red.emitir(true);
      await _esperar(() => vm.version > antes && !vm.sincronizando);

      expect(vm.version, antes + 1);
    });

    test('avisa a las pantallas: pendientes → enviando → sin pendientes', () async {
      await local.guardarImportados([_est('11111111')]);
      await vm.iniciar();
      final estados = <(int, bool)>[];
      vm.addListener(() => estados.add((vm.pendientes, vm.sincronizando)));

      red.emitir(true);
      await _esperar(() => vm.pendientes == 0 && !vm.sincronizando);

      expect(estados, contains((1, true))); // se vio "sincronizando" con 1 pendiente
      expect(estados.last, (0, false));
    });
  });

  group('solo actúa con una sesión de docente', () {
    test('con sesión de estudiante no envía nada', () async {
      await local.guardarImportados([_est('11111111')]);
      sesion.sesion = _estudiante;
      red.inicial = true;

      await vm.iniciar();
      red.emitir(true);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(remoto.llamadas, 0);
      expect(vm.pendientes, 0);
    });

    test('sin sesión no envía nada', () async {
      await local.guardarImportados([_est('11111111')]);
      sesion.sesion = null;
      red.inicial = true;

      await vm.iniciar();
      red.emitir(true);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(remoto.llamadas, 0);
    });

    test('cerrar sesión pone los pendientes en 0 y otro docente no ve los del anterior', () async {
      await local.guardarImportados([_est('11111111')]);
      await vm.iniciar();
      expect(vm.pendientes, 1);

      sesion.sesion = null; // logout
      await vm.refrescarPendientes();
      expect(vm.pendientes, 0);

      sesion.sesion = const AuthRespuesta(
        token: 't2',
        rol: 'docente',
        idUsuario: 5,
        nombres: 'Otro',
        apellidos: 'Docente',
        correo: 'otro@gmail.com',
      );
      await vm.refrescarPendientes();
      expect(vm.pendientes, 0); // los pendientes son del docente 4
    });
  });

  group('en el navegador (sin SQLite)', () {
    test('no se rompe: no hay pendientes y no intenta enviar nada', () async {
      final sinSqlite = EstudiantesLocalesService(disponible: false);
      final enWeb = SincronizacionViewModel(
        conexion: red..inicial = true,
        local: sinSqlite,
        sincronizador: SincronizadorEstudiantes(remoto: remoto, local: sinSqlite),
        sesion: sesion,
      );

      await enWeb.iniciar();
      red.emitir(true);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(enWeb.pendientes, 0);
      expect(remoto.llamadas, 0);
      enWeb.dispose();
    });
  });

  group('ciclo de vida', () {
    test('tras dispose ya no reacciona a la conexión', () async {
      await local.guardarImportados([_est('11111111')]);
      final propio = SincronizacionViewModel(
        conexion: red,
        local: local,
        sincronizador: SincronizadorEstudiantes(remoto: remoto, local: local),
        sesion: sesion,
      );
      await propio.iniciar();
      propio.dispose();

      red.emitir(true);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(remoto.llamadas, 0);
      expect(await local.contarPendientes(4), 1);
    });

    test('limpiarResultado quita el aviso del intento anterior', () async {
      await local.guardarImportados([_est('11111111')]);
      red.inicial = true;
      await vm.iniciar();
      expect(vm.resultado, isNotNull);

      vm.limpiarResultado();

      expect(vm.resultado, isNull);
    });
  });
}
