import 'package:flutter_application_01/core/errors.dart';
import 'package:flutter_application_01/models/estudiante_libro.dart';
import 'package:flutter_application_01/services/almacen_local_service.dart';
import 'package:flutter_application_01/services/estudiante_libro_service.dart';
import 'package:flutter_application_01/viewmodels/descargas_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';

const _sinConexion = ApiException(0, 'Sin conexión con el servidor');

EstudianteLibro _fila(int id) => EstudianteLibro(
      idEstudiante: 1,
      idLibro: id,
      titulo: 'Libro $id',
      totalPaginas: 5,
      estadoDescarga: 'SI',
    );

class _FakeAlmacen extends AlmacenLocalService {
  final List<int> eliminados = [];

  /// Libros guardados en el dispositivo (los que se ven sin conexión).
  final List<int> ids = [];

  @override
  Future<List<int>> idsDescargados() async => List.of(ids);

  @override
  Future<void> eliminarContenido(int idLibro) async => eliminados.add(idLibro);
}

class _FakeDescargasService extends EstudianteLibroService {
  _FakeDescargasService(this.filas);

  List<EstudianteLibro> filas;
  bool conectado = true;
  final List<int> eliminados = [];

  @override
  Future<Descargas> descargas() async {
    if (!conectado) throw _sinConexion;
    return Descargas(
      libros: filas,
      descargasActivas: filas.length,
      limiteDescargas: 10,
    );
  }

  @override
  Future<void> eliminar(int idLibro) async {
    if (!conectado) throw _sinConexion;
    eliminados.add(idLibro);
    filas = filas.where((f) => f.idLibro != idLibro).toList();
  }
}

void main() {
  group('DescargasViewModel (quitar libros, HUE18)', () {
    test('con internet quita el libro y libera un cupo', () async {
      final servicio = _FakeDescargasService([_fila(1), _fila(2)]);
      final almacen = _FakeAlmacen();
      final vm = DescargasViewModel(service: servicio, almacen: almacen);
      await vm.cargar();

      expect(vm.textoCupo, '2 de 10');
      expect(vm.motivoQuitar, isNull);
      expect(await vm.eliminar(vm.libros.first), isTrue);

      expect(servicio.eliminados, [1]);
      expect(almacen.eliminados, [1]);
      expect(vm.textoCupo, '1 de 10');
      expect(vm.mensajeExito, contains('copas siguen contigo'));
    });

    test('sin internet "Quitar" queda deshabilitado con su motivo', () async {
      final servicio = _FakeDescargasService([_fila(1)])..conectado = false;
      final almacen = _FakeAlmacen();
      final vm = DescargasViewModel(service: servicio, almacen: almacen);
      await vm.cargar();

      // Sin conexión se muestran los libros del dispositivo (vacío en el fake).
      expect(vm.sinConexion, isTrue);
      expect(vm.motivoQuitar, 'Necesitas internet para quitar un libro');

      final libro = _fila(1);
      expect(await vm.eliminar(libro), isFalse);
      expect(vm.errorMessage, 'Necesitas internet para quitar un libro');
      // No se toca nada: ni el servidor ni el archivo local.
      expect(servicio.eliminados, isEmpty);
      expect(almacen.eliminados, isEmpty);
    });

    test('si la conexión se cae durante el borrado conserva el archivo local',
        () async {
      final servicio = _FakeDescargasService([_fila(1)]);
      final almacen = _FakeAlmacen();
      final vm = DescargasViewModel(service: servicio, almacen: almacen);
      await vm.cargar();
      servicio.conectado = false;

      expect(await vm.eliminar(vm.libros.single), isFalse);
      expect(vm.errorMessage, 'Necesitas internet para quitar un libro');
      expect(almacen.eliminados, isEmpty);
      expect(vm.libros, hasLength(1));
    });
  });
}
