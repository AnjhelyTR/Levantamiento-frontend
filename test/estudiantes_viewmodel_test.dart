import 'package:flutter_application_01/core/errors.dart';
import 'package:flutter_application_01/models/auth.dart';
import 'package:flutter_application_01/models/estudiante.dart';
import 'package:flutter_application_01/services/conexion_service.dart';
import 'package:flutter_application_01/services/estudiante_service.dart';
import 'package:flutter_application_01/services/estudiantes_locales_service.dart';
import 'package:flutter_application_01/services/session_service.dart';
import 'package:flutter_application_01/viewmodels/estudiante_form_viewmodel.dart';
import 'package:flutter_application_01/viewmodels/estudiantes_locales_viewmodel.dart';
import 'package:flutter_application_01/viewmodels/estudiantes_viewmodel.dart';
import 'package:flutter_application_01/viewmodels/sincronizacion_viewmodel.dart';
import 'package:flutter_application_01/views/estudiantes/estudiantes_list_screen.dart';
import 'package:flutter_application_01/views/estudiantes/estudiantes_locales_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeEstudianteService extends EstudianteService {
  _FakeEstudianteService({this.lista = const [], this.error, this.errorDelete});

  List<Estudiante> lista;
  ApiException? error;
  ApiException? errorDelete;
  final List<int> borrados = [];
  String? claveCreada;
  String? claveActualizada = 'sin-llamar';

  @override
  Future<List<Estudiante>> fetchAll({String? estado}) {
    final err = error;
    if (err != null) return Future.error(err);
    return Future.value(lista);
  }

  @override
  Future<void> delete(int id) async {
    final err = errorDelete;
    if (err != null) throw err;
    borrados.add(id);
  }

  ApiException? errorVincular;
  final List<String> vinculados = [];

  @override
  Future<Estudiante> vincular(String dni) async {
    final err = errorVincular;
    if (err != null) throw err;
    vinculados.add(dni);
    return const Estudiante(
      idEstudiante: 2,
      dni: '87654321',
      nombres: 'Beto',
      apellidos: 'Alva',
      idGrado: 2,
      estado: 'AC',
      cantidadCopas: 4,
    );
  }

  @override
  Future<Estudiante> fetchById(int id) async => _ana;

  @override
  Future<Estudiante> create({
    required String dni,
    required String nombres,
    required String apellidos,
    String? fechaNacimiento,
    required String clave,
    required int idGrado,
  }) async {
    claveCreada = clave;
    return _ana;
  }

  @override
  Future<Estudiante> update(
    int id, {
    String? nombres,
    String? apellidos,
    String? fechaNacimiento,
    String? clave,
    int? idGrado,
    String? estado,
  }) async {
    claveActualizada = clave;
    return _ana;
  }
}

const _ana = Estudiante(
  idEstudiante: 1,
  dni: '12345678',
  nombres: 'Ana',
  apellidos: 'Perez',
  idGrado: 3,
  estado: 'AC',
  cantidadCopas: 0,
);

class _SesionDocente extends SessionService {
  @override
  Future<AuthRespuesta?> readSession() async => const AuthRespuesta(
        token: 't',
        rol: 'docente',
        idUsuario: 4,
        nombres: 'Luisa',
        apellidos: 'Rojas',
        correo: 'luisa@gmail.com',
      );
}

class _ConexionFalsa extends ConexionService {
  _ConexionFalsa(this.hay);
  final bool hay;

  @override
  Future<bool> hayConexion() async => hay;

  @override
  Stream<bool> get cambios => const Stream.empty();
}

/// Abre "Mis estudiantes" (sin SQLite: la lista viene del servicio falso).
Future<void> _abrirMisEstudiantes(
  WidgetTester tester, {
  required bool conInternet,
}) async {
  final local = EstudiantesLocalesService(disponible: false);
  final sync = SincronizacionViewModel(
    conexion: _ConexionFalsa(conInternet),
    local: local,
    sesion: _SesionDocente(),
  );
  await sync.iniciar();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SincronizacionViewModel>.value(value: sync),
        ChangeNotifierProvider(
          create: (_) => EstudiantesLocalesViewModel(
            local: local,
            sesion: _SesionDocente(),
            remoto: _FakeEstudianteService(lista: const [_ana]),
          ),
        ),
      ],
      child: const MaterialApp(home: EstudiantesLocalesScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('EstudiantesViewModel', () {
    test('load pasa loading → success', () async {
      final vm = EstudiantesViewModel(
        service: _FakeEstudianteService(lista: const [_ana]),
      );
      final estados = <UiState>[];
      vm.addListener(() => estados.add(vm.uiState));

      await vm.load();

      expect(estados, [UiState.loading, UiState.success]);
      expect(vm.items.single.dni, '12345678');
    });

    test('load con error → uiState=error y lista vacía', () async {
      final vm = EstudiantesViewModel(
        service: _FakeEstudianteService(
          error: const ApiException(403, 'Requiere una cuenta de docente'),
        ),
      );

      await vm.load();

      expect(vm.uiState, UiState.error);
      expect(vm.errorMessage, 'Requiere una cuenta de docente');
      expect(vm.items, isEmpty);
    });

    test('eliminar quita al estudiante de la lista y confirma', () async {
      final service = _FakeEstudianteService(lista: const [_ana]);
      final vm = EstudiantesViewModel(service: service);
      await vm.load();

      final exito = await vm.eliminar(_ana);

      expect(exito, isTrue);
      expect(service.borrados, [1]);
      expect(vm.items, isEmpty);
      expect(vm.mensajeExito, 'Ana Perez quedó inactivo');
    });

    test('eliminar con error conserva la lista', () async {
      final vm = EstudiantesViewModel(
        service: _FakeEstudianteService(
          lista: const [_ana],
          errorDelete: const ApiException(404, 'Estudiante no encontrado'),
        ),
      );
      await vm.load();

      expect(await vm.eliminar(_ana), isFalse);
      expect(vm.items, hasLength(1));
      expect(vm.errorMessage, 'Estudiante no encontrado');
    });
  });

  group('EstudiantesViewModel.vincular (por DNI)', () {
    test('valida 8 dígitos antes de llamar al servidor', () async {
      final service = _FakeEstudianteService();
      final vm = EstudiantesViewModel(service: service);

      expect(await vm.vincular('1234'), isFalse);
      expect(await vm.vincular('abcdefgh'), isFalse);
      expect(vm.errorMessage, 'El DNI debe tener 8 dígitos');
      expect(service.vinculados, isEmpty);
    });

    test('agrega al estudiante a la lista ordenada por apellido', () async {
      final service = _FakeEstudianteService(lista: const [_ana]);
      final vm = EstudiantesViewModel(service: service);
      await vm.load();

      expect(await vm.vincular(' 87654321 '), isTrue);
      expect(service.vinculados, ['87654321']);
      expect(vm.items.map((e) => e.nombres), ['Beto', 'Ana']);
      expect(vm.mensajeExito, 'Beto Alva ahora está en tu lista');
      expect(vm.vinculando, isFalse);
    });

    test('muestra el motivo si el servidor lo rechaza', () async {
      final service = _FakeEstudianteService()
        ..errorVincular =
            const ApiException(409, 'Ese estudiante ya está vinculado a otro docente');
      final vm = EstudiantesViewModel(service: service);

      expect(await vm.vincular('87654321'), isFalse);
      expect(vm.errorMessage, 'Ese estudiante ya está vinculado a otro docente');
      expect(vm.items, isEmpty);
    });
  });

  group('EstudianteFormViewModel', () {
    Future<bool> guardar(EstudianteFormViewModel vm, String clave) => vm.guardar(
          dni: '12345678',
          nombres: 'Ana',
          apellidos: 'Perez',
          clave: clave,
          idGrado: 3,
        );

    test('crear exige una clave de 8 dígitos', () async {
      final service = _FakeEstudianteService();
      final vm = EstudianteFormViewModel(service: service);

      expect(await guardar(vm, '1234'), isFalse);
      expect(vm.errorMessage, 'La clave debe tener 8 dígitos');
      expect(service.claveCreada, isNull);

      expect(await guardar(vm, '12345678'), isTrue);
      expect(service.claveCreada, '12345678');
    });

    test('editar con la clave vacía no la cambia', () async {
      final service = _FakeEstudianteService();
      final vm = EstudianteFormViewModel(service: service);
      await vm.cargar(1);

      expect(await guardar(vm, ''), isTrue);
      expect(service.claveActualizada, isNull);
    });
  });

  group('EstudiantesListScreen', () {
    testWidgets('carga la lista sin notificar durante el build (!_dirty)',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider(
            create: (_) => EstudiantesViewModel(
              service: _FakeEstudianteService(lista: const [_ana]),
            ),
            child: const EstudiantesListScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Ana Perez'), findsOneWidget);
      expect(find.byTooltip('Vincular estudiante por DNI'), findsOneWidget);
    });
  });

  group('EstudiantesLocalesScreen (Mis estudiantes)', () {
    const aviso = 'Necesitas internet para cambiar la lista';

    testWidgets('sin internet: consulta y busca por DNI, pero no deja cambiar la lista',
        (tester) async {
      await _abrirMisEstudiantes(tester, conInternet: false);

      expect(find.text('Perez, Ana'), findsOneWidget); // la lista se ve
      expect(find.text(aviso), findsOneWidget);

      final agregar =
          tester.widget<FloatingActionButton>(find.byType(FloatingActionButton));
      expect(agregar.onPressed, isNull);
      for (final icono in [Icons.edit_outlined, Icons.delete_outline]) {
        final boton =
            tester.widget<IconButton>(find.widgetWithIcon(IconButton, icono));
        expect(boton.onPressed, isNull);
        expect(boton.tooltip, aviso);
      }

      await tester.enterText(find.byType(TextField), '9999');
      await tester.pump();
      expect(find.text('Perez, Ana'), findsNothing);
      expect(find.text('No hay estudiantes con el DNI 9999'), findsOneWidget);
    });

    testWidgets('con internet: agregar, editar y eliminar están habilitados',
        (tester) async {
      await _abrirMisEstudiantes(tester, conInternet: true);

      expect(find.text(aviso), findsNothing);
      expect(
        tester
            .widget<FloatingActionButton>(find.byType(FloatingActionButton))
            .onPressed,
        isNotNull,
      );
      expect(
        tester
            .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.edit_outlined))
            .onPressed,
        isNotNull,
      );
    });

    testWidgets('"Agregar" ofrece nuevo estudiante y vincular por DNI (valida 8 dígitos)',
        (tester) async {
      await _abrirMisEstudiantes(tester, conInternet: true);

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(find.text('Nuevo estudiante'), findsOneWidget);
      await tester.tap(find.text('Vincular por DNI'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField), '123');
      await tester.tap(find.text('Vincular'));
      await tester.pump();
      expect(find.text('El DNI debe tener 8 dígitos'), findsOneWidget);
    });
  });
}
