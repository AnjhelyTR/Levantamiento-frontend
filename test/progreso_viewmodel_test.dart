import 'package:flutter_application_01/core/errors.dart';
import 'package:flutter_application_01/models/estudiante.dart';
import 'package:flutter_application_01/models/estudiante_libro.dart';
import 'package:flutter_application_01/models/libro.dart';
import 'package:flutter_application_01/models/progreso.dart';
import 'package:flutter_application_01/services/almacen_local_service.dart';
import 'package:flutter_application_01/services/estudiante_libro_service.dart';
import 'package:flutter_application_01/services/estudiante_service.dart';
import 'package:flutter_application_01/viewmodels/descargas_viewmodel.dart';
import 'package:flutter_application_01/viewmodels/progreso_viewmodel.dart';
import 'package:flutter_application_01/viewmodels/saldo_viewmodel.dart';
import 'package:flutter_application_01/views/widgets/indicador_avance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _sinConexion = ApiException(0, 'Sin conexión con el servidor');

class _FakeEstudianteService extends EstudianteService {
  _FakeEstudianteService({this.copas = 7, this.error});

  int copas;
  ApiException? error;

  @override
  Future<Perfil> perfil() async {
    final err = error;
    if (err != null) throw err;
    return Perfil(
      estudiante: Estudiante(
        idEstudiante: 1,
        dni: '12345678',
        nombres: 'Ana',
        apellidos: 'Perez',
        cantidadCopas: copas,
        estado: 'AC',
        idGrado: 3,
      ),
      descargasActivas: 7,
      limiteDescargas: 10,
    );
  }

  @override
  Future<CopaSaldo> copa() async {
    final err = error;
    if (err != null) throw err;
    return CopaSaldo(
      cantidadCopas: copas,
      copasLectura: 4,
      copasCuestionario: 5,
      totalGanadas: 9,
      totalGastadas: 2,
    );
  }

  @override
  Future<Estadistica> estadistica() async =>
      const Estadistica(librosTerminados: 1, paginasLeidas: 4);

  @override
  Future<Historial> historial() async => const Historial();
}

class _FakeDescargasService extends EstudianteLibroService {
  _FakeDescargasService({this.conectado = true});

  bool conectado;

  @override
  Future<Descargas> descargas() async {
    if (!conectado) throw _sinConexion;
    return const Descargas(
      libros: [
        EstudianteLibro(
          idEstudiante: 1,
          idLibro: 2,
          titulo: 'El patito feo',
          totalPaginas: 5,
          estadoDescarga: 'SI',
        ),
      ],
      descargasActivas: 1,
      limiteDescargas: 10,
    );
  }

  @override
  Future<void> eliminar(int idLibro) async {
    if (!conectado) throw _sinConexion;
  }
}

class _FakeAlmacen extends AlmacenLocalService {
  final Map<int, LibroContenido> contenidos = {
    2: const LibroContenido(
      idLibro: 2,
      titulo: 'El patito feo',
      categoria: 'Cuentos',
      totalPaginas: 2,
      paginas: [
        PaginaContenido(numeroPagina: 1, contenido: 'uno'),
        PaginaContenido(numeroPagina: 2, contenido: 'dos'),
      ],
    ),
  };

  @override
  Future<List<int>> idsDescargados() async => contenidos.keys.toList();

  @override
  Future<LibroContenido?> leerContenido(int idLibro) async => contenidos[idLibro];

  @override
  Future<void> eliminarContenido(int idLibro) async => contenidos.remove(idLibro);
}

void main() {
  group('SaldoViewModel', () {
    test('refrescar trae las copas del perfil', () async {
      final vm = SaldoViewModel(service: _FakeEstudianteService(copas: 7));
      await vm.refrescar();
      expect(vm.copas, 7);
    });

    test('sin conexión conserva el último saldo conocido', () async {
      final service = _FakeEstudianteService(copas: 7);
      final vm = SaldoViewModel(service: service);
      await vm.refrescar();

      service.error = _sinConexion;
      await vm.refrescar();

      expect(vm.copas, 7);
    });

    test('fijar avisa solo cuando el saldo cambia', () {
      final vm = SaldoViewModel(service: _FakeEstudianteService());
      var avisos = 0;
      vm.addListener(() => avisos++);

      vm.fijar(5);
      vm.fijar(5);
      vm.fijar(null);

      expect(vm.copas, 5);
      expect(avisos, 1);
    });
  });

  group('ProgresoViewModel', () {
    test('cargarTodo trae copas, estadísticas e historial', () async {
      final vm = ProgresoViewModel(service: _FakeEstudianteService(copas: 7));

      await vm.cargarTodo();

      expect(vm.uiState, UiState.success);
      expect(vm.tieneDatos, isTrue);
      expect(vm.cantidadCopas, 7);
      expect(vm.estadistica?.librosTerminados, 1);
      expect(vm.historial?.vacio, isTrue);
    });

    test('error → sin datos y con mensaje', () async {
      final vm = ProgresoViewModel(
        service: _FakeEstudianteService(error: _sinConexion),
      );

      await vm.cargarTodo();

      expect(vm.uiState, UiState.error);
      expect(vm.tieneDatos, isFalse);
      expect(vm.errorMessage, 'Sin conexión con el servidor');
    });
  });

  group('DescargasViewModel', () {
    test('con conexión muestra el contador del servidor', () async {
      final vm = DescargasViewModel(
        service: _FakeDescargasService(),
        almacen: _FakeAlmacen(),
      );

      await vm.cargar();

      expect(vm.textoCupo, '1 de 10');
      expect(vm.sinConexion, isFalse);
    });

    test('sin conexión muestra los libros guardados en el dispositivo',
        () async {
      final vm = DescargasViewModel(
        service: _FakeDescargasService(conectado: false),
        almacen: _FakeAlmacen(),
      );

      await vm.cargar();

      expect(vm.uiState, UiState.success);
      expect(vm.sinConexion, isTrue);
      expect(vm.libros.single.titulo, 'El patito feo');
      expect(vm.libros.single.totalPaginas, 2);
    });

    test('quitar un libro lo saca de la lista y del dispositivo', () async {
      final almacen = _FakeAlmacen();
      final vm = DescargasViewModel(
        service: _FakeDescargasService(),
        almacen: almacen,
      );
      await vm.cargar();

      expect(await vm.eliminar(vm.libros.single), isTrue);
      expect(vm.libros, isEmpty);
      expect(vm.textoCupo, '0 de 10');
      expect(almacen.contenidos, isEmpty);
      expect(vm.mensajeExito, contains('Tus copas siguen contigo'));
    });

    test('sin conexión no se puede quitar un libro', () async {
      final almacen = _FakeAlmacen();
      final vm = DescargasViewModel(
        service: _FakeDescargasService(conectado: false),
        almacen: almacen,
      );
      await vm.cargar();

      expect(await vm.eliminar(vm.libros.single), isFalse);
      expect(vm.errorMessage, 'Necesitas internet para quitar un libro');
      expect(almacen.contenidos, hasLength(1));
    });

    test('sin conexión "Quitar" se deshabilita y explica el motivo', () async {
      final vm = DescargasViewModel(
        service: _FakeDescargasService(conectado: false),
        almacen: _FakeAlmacen(),
      );
      await vm.cargar();
      expect(vm.motivoQuitar, 'Necesitas internet para quitar un libro');

      final conectado = DescargasViewModel(
        service: _FakeDescargasService(),
        almacen: _FakeAlmacen(),
      );
      await conectado.cargar();
      expect(conectado.motivoQuitar, isNull);
    });
  });

  group('IndicadorAvance', () {
    testWidgets('El porcentaje se muestra en texto y en una barra accesible', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: IndicadorAvance(porcentaje: 65, detalle: '13 de 20 páginas'),
          ),
        ),
      );
      expect(find.text('65.0 %'), findsOneWidget);
      expect(find.text('13 de 20 páginas'), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
            .value,
        .65,
      );
    });
  });
}
