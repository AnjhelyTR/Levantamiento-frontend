import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter_application_01/core/errors.dart';
import 'package:flutter_application_01/models/auth.dart';
import 'package:flutter_application_01/models/estudiante.dart';
import 'package:flutter_application_01/models/estudiante_local.dart';
import 'package:flutter_application_01/services/estudiante_service.dart';
import 'package:flutter_application_01/services/estudiantes_locales_service.dart';
import 'package:flutter_application_01/services/selector_archivo_service.dart';
import 'package:flutter_application_01/services/session_service.dart';
import 'package:flutter_application_01/viewmodels/estudiantes_locales_viewmodel.dart';
import 'package:flutter_application_01/viewmodels/importar_estudiantes_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _docente = AuthRespuesta(
  token: 't',
  rol: 'docente',
  idUsuario: 4,
  nombres: 'Luisa',
  apellidos: 'Rojas',
  correo: 'luisa@gmail.com',
);

class _SesionFalsa extends SessionService {
  _SesionFalsa(this.sesion);
  final AuthRespuesta? sesion;

  @override
  Future<AuthRespuesta?> readSession() async => sesion;
}

class _SelectorFalso extends SelectorArchivoService {
  _SelectorFalso(this.archivo);
  ArchivoElegido? archivo;

  @override
  Future<ArchivoElegido?> elegirExcel() async => archivo;
}

/// Servidor falso: devuelve la lista del docente (`GET /api/estudiante`).
class _RemotoEstudiantes extends EstudianteService {
  _RemotoEstudiantes(this.lista);

  List<Estudiante> lista;
  Object? error;
  int llamadas = 0;
  String? ultimoEstado;

  @override
  Future<List<Estudiante>> fetchAll({String? estado}) async {
    llamadas++;
    ultimoEstado = estado;
    if (error != null) throw error!;
    return lista;
  }

  Object? errorDelete;
  final List<int> borrados = [];

  @override
  Future<void> delete(int id) async {
    if (errorDelete != null) throw errorDelete!;
    borrados.add(id);
  }

  Object? errorImportar;
  final List<List<Map<String, dynamic>>> enviados = [];
  List<RechazoSync> rechazosAlImportar = [];

  @override
  Future<ResultadoImportacion> importar(List<Map<String, dynamic>> filas) async {
    if (errorImportar != null) throw errorImportar!;
    enviados.add(filas);
    final aceptadas = filas.length - rechazosAlImportar.length;
    return ResultadoImportacion(
      creados: aceptadas,
      rechazados: rechazosAlImportar,
    );
  }

  Object? errorVincular;
  Estudiante? vinculado;

  @override
  Future<Estudiante> vincular(String dni) async {
    if (errorVincular != null) throw errorVincular!;
    return vinculado!;
  }
}

Estudiante _alumno(String dni, String apellidos, String nombres, int grado) => Estudiante(
      idEstudiante: int.parse(dni.substring(0, 3)),
      dni: dni,
      nombres: nombres,
      apellidos: apellidos,
      cantidadCopas: 0,
      estado: 'AC',
      idDocente: 4,
      idGrado: grado,
      grado: '$grado.º grado',
    );

/// Declara estar disponible pero falla al guardar (como sqflite en web).
class _LocalQueFalla extends EstudiantesLocalesService {
  @override
  Future<void> guardarImportados(List<EstudianteLocal> estudiantes) =>
      throw const GuardadoLocalNoDisponible();
}

ArchivoElegido _excel(List<List<String>> filas, {String nombre = 'lista.xlsx'}) {
  final libro = Excel.createExcel();
  final hoja = libro[libro.getDefaultSheet()!];
  for (var r = 0; r < filas.length; r++) {
    for (var c = 0; c < filas[r].length; c++) {
      hoja.updateCell(
        CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r),
        TextCellValue(filas[r][c]),
      );
    }
  }
  return ArchivoElegido(nombre: nombre, bytes: Uint8List.fromList(libro.encode()!));
}

final _lista = [
  ['dni', 'nombres', 'apellidos', 'grado'],
  ['11111111', 'Ana', 'Perez', '3°'],
  ['22222222', 'Luis', 'Gomez', '5'],
  ['bad', 'Sin', 'Dni', '3'],
];

void main() {
  sqfliteFfiInit();

  late EstudiantesLocalesService local;
  late _SelectorFalso selector;

  setUp(() {
    local = EstudiantesLocalesService(fabrica: databaseFactoryFfi, ruta: inMemoryDatabasePath);
    selector = _SelectorFalso(null);
  });

  tearDown(() => local.cerrar());

  ImportarEstudiantesViewModel crearImportar({AuthRespuesta? sesion = _docente}) =>
      ImportarEstudiantesViewModel(
        selector: selector,
        local: local,
        sesion: _SesionFalsa(sesion),
      );

  group('ImportarEstudiantesViewModel (HUD03)', () {
    test('elegir un Excel lo lee y resume filas válidas y con error', () async {
      selector.archivo = _excel(_lista);
      final vm = crearImportar();

      await vm.elegirArchivo();

      expect(vm.nombreArchivo, 'lista.xlsx');
      expect(vm.lectura!.validas.map((f) => f.dni), ['11111111', '22222222']);
      expect(vm.lectura!.errores.single.fila, 4);
      expect(vm.puedeGuardar, isTrue);
      expect(vm.errorMessage, isNull);
    });

    test('si falta una columna muestra cuál y no deja guardar', () async {
      selector.archivo = _excel([
        ['dni', 'nombres'],
        ['11111111', 'Ana'],
      ]);
      final vm = crearImportar();

      await vm.elegirArchivo();

      expect(vm.errorMessage, 'Faltan las columnas: apellidos, grado');
      expect(vm.lectura, isNull);
      expect(vm.puedeGuardar, isFalse);
    });

    test('si el usuario cancela el selector no cambia nada', () async {
      final vm = crearImportar();
      await vm.elegirArchivo();
      expect(vm.lectura, isNull);
      expect(vm.errorMessage, isNull);
      expect(vm.leyendo, isFalse);
    });

    test('guardar funciona sin internet: queda en el celular como pendiente', () async {
      // No hay ningún servicio remoto en este ViewModel: guardar nunca usa la red.
      selector.archivo = _excel(_lista);
      final vm = crearImportar();
      await vm.elegirArchivo();

      expect(await vm.guardar(), isTrue);

      expect(vm.guardado, isTrue);
      expect(vm.guardados, 2);
      final guardados = await local.listar(4);
      expect(guardados.map((e) => e.dni), ['22222222', '11111111']); // Gomez, Perez
      expect(guardados.every((e) => e.syncPendiente), isTrue);
      expect(guardados.firstWhere((e) => e.dni == '11111111').grado, 3);
      expect(await local.contarPendientes(4), 2);
    });

    test('no se puede guardar dos veces el mismo archivo', () async {
      selector.archivo = _excel(_lista);
      final vm = crearImportar();
      await vm.elegirArchivo();
      await vm.guardar();
      expect(vm.puedeGuardar, isFalse);
    });

    test('sin sesión de docente no guarda y lo explica', () async {
      selector.archivo = _excel(_lista);
      final vm = crearImportar(sesion: null);
      await vm.elegirArchivo();

      expect(await vm.guardar(), isFalse);

      expect(vm.errorMessage, contains('Inicia sesión'));
      expect(vm.guardado, isFalse);
    });
  });

  group('en el navegador (sin SQLite)', () {
    late EstudiantesLocalesService sinSqlite;

    setUp(() => sinSqlite = EstudiantesLocalesService(disponible: false));

    ImportarEstudiantesViewModel crearWeb(_RemotoEstudiantes remoto) =>
        ImportarEstudiantesViewModel(
          selector: selector,
          local: sinSqlite,
          sesion: _SesionFalsa(_docente),
          remoto: remoto,
        );

    test('guardar envía las filas válidas directo al servidor, sin SQLite', () async {
      selector.archivo = _excel(_lista);
      final remoto = _RemotoEstudiantes([]);
      final vm = crearWeb(remoto);
      expect(vm.guardadoLocalDisponible, isFalse);

      await vm.elegirArchivo();
      expect(vm.lectura!.validas, hasLength(2));

      expect(await vm.guardar(), isTrue);
      expect(vm.guardado, isTrue);
      expect(vm.guardados, 2);
      expect(vm.errorMessage, isNull);
      expect(vm.guardando, isFalse);
      expect(remoto.enviados.single.map((f) => f['dni']), ['11111111', '22222222']);
      expect(remoto.enviados.single.map((f) => f['grado']), [3, 5]);
    });

    test('muestra los rechazos del servidor y cuenta solo lo aceptado', () async {
      selector.archivo = _excel(_lista);
      final remoto = _RemotoEstudiantes([])
        ..rechazosAlImportar = const [
          RechazoSync(fila: 3, dni: '22222222', motivo: 'El grado 5 no existe'),
        ];
      final vm = crearWeb(remoto);
      await vm.elegirArchivo();

      expect(await vm.guardar(), isTrue);
      expect(vm.guardados, 1);
      expect(vm.rechazadosServidor.single.motivo, 'El grado 5 no existe');
    });

    test('sin internet explica que el navegador lo necesita y no marca nada guardado', () async {
      selector.archivo = _excel(_lista);
      final remoto = _RemotoEstudiantes([])
        ..errorImportar = const ApiException(0, 'Sin conexión con el servidor');
      final vm = crearWeb(remoto);
      await vm.elegirArchivo();

      expect(await vm.guardar(), isFalse);
      expect(vm.errorMessage, 'Necesitas internet para importar desde el navegador');
      expect(vm.guardado, isFalse);
      expect(vm.guardando, isFalse);
    });

    test('un error del servidor muestra su mensaje', () async {
      selector.archivo = _excel(_lista);
      final remoto = _RemotoEstudiantes([])
        ..errorImportar = const ApiException(403, 'Requiere una cuenta de docente');
      final vm = crearWeb(remoto);
      await vm.elegirArchivo();

      expect(await vm.guardar(), isFalse);
      expect(vm.errorMessage, 'Requiere una cuenta de docente');
    });

    test('si el servicio lanza en pleno guardado también se traduce al mensaje claro', () async {
      // `disponible` miente (true) pero la plataforma falla al abrir SQLite.
      final enganoso = _LocalQueFalla();
      selector.archivo = _excel(_lista);
      final vm = ImportarEstudiantesViewModel(
        selector: selector,
        local: enganoso,
        sesion: _SesionFalsa(_docente),
      );
      await vm.elegirArchivo();

      expect(await vm.guardar(), isFalse);
      expect(vm.errorMessage, GuardadoLocalNoDisponible.mensaje);
    });

    group('lista de estudiantes: datos del servidor, filtrados por grado', () {
      late _RemotoEstudiantes remoto;

      setUp(() {
        remoto = _RemotoEstudiantes([
          _alumno('11111111', 'Perez', 'Ana', 3),
          _alumno('22222222', 'Gomez', 'Luis', 5),
          _alumno('33333333', 'Arce', 'Eva', 3),
        ]);
      });

      EstudiantesLocalesViewModel crearWeb() => EstudiantesLocalesViewModel(
            local: sinSqlite,
            sesion: _SesionFalsa(_docente),
            remoto: remoto,
          );

      test('muestra los estudiantes del servidor, sin tocar SQLite', () async {
        final vm = crearWeb();

        await vm.cargar();

        expect(vm.uiState, UiState.success);
        expect(vm.desdeServidor, isTrue);
        expect(vm.puedeImportar, isFalse); // importar guarda en SQLite: solo celular
        expect(vm.items.map((e) => e.dni), ['11111111', '22222222', '33333333']); // orden del servidor
        expect(vm.grados, [3, 5]);
        expect(vm.pendientes, 0);
        expect(vm.items.every((e) => !e.syncPendiente), isTrue);
        expect(remoto.ultimoEstado, 'AC'); // solo activos
        expect(remoto.llamadas, 1);
      });

      test('filtra por grado sin volver a pedir la lista al servidor', () async {
        final vm = crearWeb();
        await vm.cargar();

        await vm.filtrarPorGrado(3);
        expect(vm.gradoSeleccionado, 3);
        expect(vm.items.map((e) => e.dni), ['11111111', '33333333']);

        await vm.filtrarPorGrado(5);
        expect(vm.items.map((e) => e.dni), ['22222222']);

        await vm.filtrarPorGrado(null);
        expect(vm.items, hasLength(3));

        expect(remoto.llamadas, 1); // el filtro es local sobre lo ya descargado
      });

      test('un grado sin estudiantes que ya no existe vuelve a "Todos" al recargar', () async {
        final vm = crearWeb();
        await vm.cargar();
        await vm.filtrarPorGrado(5);

        remoto.lista = [_alumno('11111111', 'Perez', 'Ana', 3)]; // ya no hay de 5.º
        await vm.cargar();

        expect(vm.gradoSeleccionado, isNull);
        expect(vm.items, hasLength(1));
      });

      test('sin estudiantes: estado vacío', () async {
        remoto.lista = [];
        final vm = crearWeb();
        await vm.cargar();
        expect(vm.sinEstudiantes, isTrue);
        expect(vm.grados, isEmpty);
      });

      test('sin internet avisa que en el navegador la lista lo necesita', () async {
        remoto.error = const ApiException(0, 'Sin conexión con el servidor');
        final vm = crearWeb();

        await vm.cargar();

        expect(vm.uiState, UiState.error);
        expect(vm.errorMessage, contains('necesita internet'));
      });

      test('un error del servidor muestra su mensaje', () async {
        remoto.error = const ApiException(401, 'Debes iniciar sesión');
        final vm = crearWeb();

        await vm.cargar();

        expect(vm.uiState, UiState.error);
        expect(vm.errorMessage, 'Debes iniciar sesión');
      });
    });

    test('en el celular la lista sigue siendo local y NO pide nada al servidor', () async {
      final remoto = _RemotoEstudiantes([_alumno('99999999', 'Servidor', 'Dato', 4)]);
      await local.guardarImportados([
        const EstudianteLocal(
          idDocente: 4,
          dni: '11111111',
          nombres: 'Ana',
          apellidos: 'Perez',
          grado: 3,
          fila: 2,
        ),
      ]);
      final vm = EstudiantesLocalesViewModel(
        local: local, // SQLite disponible
        sesion: _SesionFalsa(_docente),
        remoto: remoto,
      );

      await vm.cargar();

      expect(vm.desdeServidor, isFalse);
      expect(vm.puedeImportar, isTrue);
      expect(vm.items.map((e) => e.dni), ['11111111']); // lo local, no lo del servidor
      expect(vm.pendientes, 1);
      expect(remoto.llamadas, 0);
    });
  });

  group('EstudiantesLocalesViewModel (HUD04 / HUD05)', () {
    EstudiantesLocalesViewModel crear() => EstudiantesLocalesViewModel(
          local: local,
          sesion: _SesionFalsa(_docente),
        );

    Future<void> sembrar() => local.guardarImportados([
          const EstudianteLocal(idDocente: 4, dni: '11111111', nombres: 'Ana', apellidos: 'Perez', grado: 3, fila: 2),
          const EstudianteLocal(idDocente: 4, dni: '22222222', nombres: 'Luis', apellidos: 'Gomez', grado: 5, fila: 3),
          const EstudianteLocal(idDocente: 4, dni: '33333333', nombres: 'Eva', apellidos: 'Arce', grado: 3, fila: 4),
        ]);

    test('muestra la lista local completa y los grados sin usar la red', () async {
      // Este ViewModel no tiene servicio remoto: leer la lista nunca necesita internet.
      await sembrar();
      final vm = crear();

      await vm.cargar();

      expect(vm.uiState, UiState.success);
      expect(vm.items.map((e) => e.dni), ['33333333', '22222222', '11111111']); // Arce, Gomez, Perez
      expect(vm.grados, [3, 5]);
      expect(vm.pendientes, 3);
    });

    test('filtra por grado y vuelve a "Todos"', () async {
      await sembrar();
      final vm = crear();
      await vm.cargar();

      await vm.filtrarPorGrado(3);
      expect(vm.items.map((e) => e.dni), ['33333333', '11111111']);
      expect(vm.gradoSeleccionado, 3);

      await vm.filtrarPorGrado(null);
      expect(vm.items, hasLength(3));
    });

    test('un grado sin estudiantes muestra el estado vacío', () async {
      final vm = crear();
      await vm.cargar();
      expect(vm.sinEstudiantes, isTrue);
    });

    test('busca por DNI sobre la lista local y combina con el grado', () async {
      await sembrar();
      final vm = crear(); // sin servicio remoto: no usa red
      await vm.cargar();

      vm.buscarPorDni('2222');
      expect(vm.items.map((e) => e.dni), ['22222222']);

      vm.buscarPorDni('3a3'); // ignora lo que no sea dígito
      expect(vm.busquedaDni, '33');
      expect(vm.items.map((e) => e.dni), ['33333333']);

      await vm.filtrarPorGrado(5); // el 33333333 es de 3.º
      expect(vm.items, isEmpty);
      expect(vm.sinResultadosBusqueda, isTrue);
      expect(vm.sinEstudiantes, isFalse);

      vm.buscarPorDni('');
      expect(vm.items.map((e) => e.dni), ['22222222']);
    });

    group('cambios en el servidor se reflejan en la lista local', () {
      late _RemotoEstudiantes remoto;

      setUp(() => remoto = _RemotoEstudiantes([]));

      EstudiantesLocalesViewModel crearConRemoto() => EstudiantesLocalesViewModel(
            local: local,
            sesion: _SesionFalsa(_docente),
            remoto: remoto,
          );

      Future<List<EstudianteLocal>> filasLocales() => local.listar(4);

      test('eliminar con éxito quita la fila local; sin tocar las demás', () async {
        await sembrar();
        final vm = crearConRemoto();
        await vm.cargar();

        await vm.eliminarEnServidor(_alumno('11111111', 'Perez', 'Ana', 3));

        expect(remoto.borrados, [111]);
        expect((await filasLocales()).map((e) => e.dni), ['33333333', '22222222']);
        expect(vm.items.map((e) => e.dni), ['33333333', '22222222']);
      });

      test('si el servidor falla al eliminar, la lista local no cambia', () async {
        await sembrar();
        remoto.errorDelete = const ApiException(500, 'Error del servidor');
        final vm = crearConRemoto();
        await vm.cargar();

        await expectLater(
          vm.eliminarEnServidor(_alumno('11111111', 'Perez', 'Ana', 3)),
          throwsA(isA<ApiException>()),
        );

        expect(await filasLocales(), hasLength(3));
      });

      test('editar actualiza la fila local sin cambiar pendiente ni fila', () async {
        await sembrar();
        await local.marcarSincronizados(4, ['11111111']);
        final vm = crearConRemoto();

        await vm.reflejarGuardado(_alumno('11111111', 'Perez Soto', 'Ana María', 6));

        final ana = (await filasLocales()).firstWhere((e) => e.dni == '11111111');
        expect(ana.nombres, 'Ana María');
        expect(ana.apellidos, 'Perez Soto');
        expect(ana.grado, 6);
        expect(ana.syncPendiente, isFalse); // sigue como estaba
        expect(ana.fila, 2);
        // Una fila pendiente sigue pendiente aunque se edite.
        await vm.reflejarGuardado(_alumno('22222222', 'Gomez', 'Luis', 4));
        final luis = (await filasLocales()).firstWhere((e) => e.dni == '22222222');
        expect(luis.grado, 4);
        expect(luis.syncPendiente, isTrue);
      });

      test('agregar inserta la fila local como ya sincronizada', () async {
        final vm = crearConRemoto();

        await vm.reflejarGuardado(_alumno('44444444', 'Rios', 'Pía', 2));

        final filas = await filasLocales();
        expect(filas.single.dni, '44444444');
        expect(filas.single.syncPendiente, isFalse);
        expect(await local.contarPendientes(4), 0);
      });

      test('un estudiante inactivo sale de la lista local', () async {
        await sembrar();
        final vm = crearConRemoto();
        final inactivo = Estudiante(
          idEstudiante: 111,
          dni: '11111111',
          nombres: 'Ana',
          apellidos: 'Perez',
          cantidadCopas: 0,
          estado: 'IN',
          idDocente: 4,
          idGrado: 3,
        );

        await vm.reflejarGuardado(inactivo);

        expect((await filasLocales()).map((e) => e.dni), isNot(contains('11111111')));
      });

      test('vincular con éxito agrega la fila local', () async {
        remoto.vinculado = _alumno('55555555', 'Soto', 'Eli', 1);
        final vm = crearConRemoto();

        final e = await vm.vincularPorDni(' 55555555 ');

        expect(e.dni, '55555555');
        expect((await filasLocales()).single.dni, '55555555');
      });

      test('vincular: DNI inexistente muestra su mensaje y no cambia nada', () async {
        remoto.errorVincular = const ApiException(404, 'No hay ningún estudiante con ese DNI');
        final vm = crearConRemoto();

        await expectLater(
          vm.vincularPorDni('55555555'),
          throwsA(isA<ApiException>().having(
            (e) => e.message, 'message', 'No existe un estudiante con ese DNI')),
        );
        expect(await filasLocales(), isEmpty);
      });

      test('vincular: de otro docente muestra su mensaje y no cambia nada', () async {
        remoto.errorVincular =
            const ApiException(409, 'Ese estudiante ya está vinculado a otro docente');
        final vm = crearConRemoto();

        await expectLater(
          vm.vincularPorDni('55555555'),
          throwsA(isA<ApiException>().having((e) => e.message, 'message',
              'Este estudiante ya está asignado a otro docente')),
        );
        expect(await filasLocales(), isEmpty);
      });

      test('vincular valida los 8 dígitos antes de llamar al servidor', () async {
        final vm = crearConRemoto();
        await expectLater(vm.vincularPorDni('123'), throwsA(isA<ApiException>()));
        expect(remoto.llamadas, 0);
      });
    });

    test('solo muestra a los estudiantes del docente de la sesión', () async {
      await sembrar();
      await local.guardarImportados([
        const EstudianteLocal(idDocente: 9, dni: '99999999', nombres: 'Otro', apellidos: 'Docente', grado: 3),
      ]);
      final vm = crear();
      await vm.cargar();
      expect(vm.items.map((e) => e.dni), isNot(contains('99999999')));
    });

    test('al volver a leer tras sincronizar, los pendientes pasan a sincronizados', () async {
      await sembrar();
      final vm = crear();
      await vm.cargar();
      expect(vm.pendientes, 3);

      await local.marcarSincronizados(4, ['11111111', '22222222', '33333333']);
      await vm.cargar(); // lo que hace la pantalla cuando termina un envío

      expect(vm.pendientes, 0);
      expect(vm.items.every((e) => !e.syncPendiente), isTrue);
    });

    test('si el grado filtrado deja de existir vuelve a "Todos"', () async {
      await sembrar();
      final vm = crear();
      await vm.filtrarPorGrado(5);
      expect(vm.items, hasLength(1));

      await local.guardarImportados([
        const EstudianteLocal(idDocente: 4, dni: '22222222', nombres: 'Luis', apellidos: 'Gomez', grado: 3, fila: 3),
      ]);
      await vm.cargar();

      expect(vm.gradoSeleccionado, isNull);
      expect(vm.items, hasLength(3));
    });
  });
}
