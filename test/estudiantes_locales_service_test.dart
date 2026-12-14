import 'package:flutter_application_01/models/estudiante_local.dart';
import 'package:flutter_application_01/services/estudiantes_locales_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

EstudianteLocal _est(
  String dni, {
  int docente = 1,
  String nombres = 'Ana',
  String apellidos = 'Perez',
  int grado = 3,
  int fila = 2,
}) =>
    EstudianteLocal(
      idDocente: docente,
      dni: dni,
      nombres: nombres,
      apellidos: apellidos,
      grado: grado,
      fila: fila,
    );

void main() {
  sqfliteFfiInit();

  late EstudiantesLocalesService local;

  setUp(() {
    local = EstudiantesLocalesService(
      fabrica: databaseFactoryFfi,
      ruta: inMemoryDatabasePath,
    );
  });

  tearDown(() => local.cerrar());

  group('tabla estudiantes_locales', () {
    test('lo importado queda guardado con sync_pendiente = 1', () async {
      await local.guardarImportados([_est('11111111'), _est('22222222', fila: 3)]);

      final pendientes = await local.pendientes(1);
      expect(pendientes.map((e) => e.dni), ['11111111', '22222222']);
      expect(pendientes.every((e) => e.syncPendiente && e.rechazo == null), isTrue);
      expect(await local.contarPendientes(1), 2);
    });

    test('guarda todos los campos y los devuelve iguales', () async {
      final original = _est('11111111', nombres: 'María José', apellidos: 'Ñahui', grado: 4, fila: 7);
      await local.guardarImportados([original]);
      expect((await local.listar(1)).single, original);
    });

    test('importar de nuevo el mismo DNI no duplica: actualiza y vuelve a pendiente', () async {
      await local.guardarImportados([_est('11111111', nombres: 'Ana')]);
      await local.marcarSincronizados(1, ['11111111']);
      expect(await local.contarPendientes(1), 0);

      await local.guardarImportados([_est('11111111', nombres: 'Ana María', grado: 4)]);

      final lista = await local.listar(1);
      expect(lista, hasLength(1));
      expect((lista.single.nombres, lista.single.grado), ('Ana María', 4));
      expect(lista.single.syncPendiente, isTrue);
    });

    test('marcarSincronizados deja de listarlos como pendientes', () async {
      await local.guardarImportados([_est('11111111'), _est('22222222')]);
      await local.marcarSincronizados(1, ['11111111']);

      expect((await local.pendientes(1)).map((e) => e.dni), ['22222222']);
      expect((await local.listar(1)).length, 2); // siguen en la lista local
    });

    test('marcarRechazados guarda el motivo y no se reenvía', () async {
      await local.guardarImportados([_est('11111111')]);
      await local.marcarRechazados(1, {'11111111': 'El DNI ya pertenece a otro docente'});

      expect(await local.pendientes(1), isEmpty);
      final fila = (await local.listar(1)).single;
      expect(fila.fueRechazado, isTrue);
      expect(fila.rechazo, 'El DNI ya pertenece a otro docente');

      // Si se vuelve a importar, se limpia el rechazo y se reintenta.
      await local.guardarImportados([_est('11111111')]);
      expect((await local.pendientes(1)).single.rechazo, isNull);
    });

    test('marcar una lista vacía no hace nada', () async {
      await local.guardarImportados([_est('11111111')]);
      await local.marcarSincronizados(1, []);
      expect(await local.contarPendientes(1), 1);
    });

    test('marcar más DNI que el límite de variables de SQLite funciona', () async {
      final muchos = [for (var i = 0; i < 1200; i++) _est('${10000000 + i}')];
      await local.guardarImportados(muchos);
      await local.marcarSincronizados(1, muchos.map((e) => e.dni));
      expect(await local.contarPendientes(1), 0);
    });
  });

  group('lista por grado (HUD05)', () {
    setUp(() async {
      await local.guardarImportados([
        _est('11111111', nombres: 'Zoe', apellidos: 'Alvarez', grado: 3),
        _est('22222222', nombres: 'Ana', apellidos: 'zapata', grado: 1),
        _est('33333333', nombres: 'Beto', apellidos: 'Alvarez', grado: 3),
        _est('44444444', nombres: 'Cleo', apellidos: 'Mora', grado: 5),
      ]);
    });

    test('sin filtro devuelve todos, ordenados por apellidos y nombres', () async {
      final lista = await local.listar(1);
      expect(
        lista.map((e) => e.dni),
        ['33333333', '11111111', '44444444', '22222222'], // Alvarez Beto, Alvarez Zoe, Mora, zapata
      );
    });

    test('filtra por grado', () async {
      expect((await local.listar(1, grado: 3)).map((e) => e.dni), ['33333333', '11111111']);
      expect((await local.listar(1, grado: 5)).map((e) => e.dni), ['44444444']);
      expect(await local.listar(1, grado: 6), isEmpty);
    });

    test('grados devuelve solo los que tienen estudiantes, ordenados', () async {
      expect(await local.grados(1), [1, 3, 5]);
    });
  });

  group('plataforma sin SQLite (navegador / Flutter web)', () {
    // En web `kIsWeb` es true y sqflite no funciona: el servicio debe fallar con
    // un error propio y claro, no con uno técnico de sqflite. Aquí se simula
    // inyectando `disponible: false`.
    late EstudiantesLocalesService sinSqlite;

    setUp(() => sinSqlite = EstudiantesLocalesService(disponible: false));

    test('el mensaje es claro y no técnico', () {
      expect(
        GuardadoLocalNoDisponible.mensaje,
        'La importación con guardado local solo funciona en el celular',
      );
      expect(const GuardadoLocalNoDisponible().toString(), GuardadoLocalNoDisponible.mensaje);
    });

    test('todas las operaciones lanzan GuardadoLocalNoDisponible', () async {
      expect(sinSqlite.disponible, isFalse);
      final operaciones = <String, Future<Object?> Function()>{
        'guardarImportados': () => sinSqlite.guardarImportados([_est('11111111')]),
        'pendientes': () => sinSqlite.pendientes(1),
        'contarPendientes': () => sinSqlite.contarPendientes(1),
        'marcarSincronizados': () => sinSqlite.marcarSincronizados(1, ['11111111']),
        'marcarRechazados': () => sinSqlite.marcarRechazados(1, {'11111111': 'x'}),
        'listar': () => sinSqlite.listar(1),
        'grados': () => sinSqlite.grados(1),
      };
      for (final entrada in operaciones.entries) {
        await expectLater(
          entrada.value(),
          throwsA(isA<GuardadoLocalNoDisponible>()),
          reason: entrada.key,
        );
      }
    });

    test('por defecto (fuera del navegador) y con una fábrica inyectada está disponible', () {
      expect(EstudiantesLocalesService().disponible, isTrue); // kIsWeb es false en los tests
      expect(EstudiantesLocalesService(fabrica: databaseFactoryFfi).disponible, isTrue);
    });
  });

  group('un celular, varios docentes', () {
    test('cada docente ve solo su lista y sus pendientes', () async {
      await local.guardarImportados([
        _est('11111111', docente: 1),
        _est('22222222', docente: 2),
      ]);

      expect((await local.listar(1)).map((e) => e.dni), ['11111111']);
      expect((await local.listar(2)).map((e) => e.dni), ['22222222']);
      expect(await local.grados(3), isEmpty);

      await local.marcarSincronizados(1, ['11111111', '22222222']);
      expect(await local.contarPendientes(1), 0);
      expect(await local.contarPendientes(2), 1); // el DNI del otro docente no se toca
    });

    test('el mismo DNI puede estar en la lista de dos docentes', () async {
      await local.guardarImportados([_est('11111111', docente: 1), _est('11111111', docente: 2)]);
      expect(await local.listar(1), hasLength(1));
      expect(await local.listar(2), hasLength(1));
    });
  });
}
