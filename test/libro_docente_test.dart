import 'dart:typed_data';

import 'package:flutter_application_01/core/errors.dart';
import 'package:flutter_application_01/models/estudiante_libro.dart';
import 'package:flutter_application_01/models/libro.dart';
import 'package:flutter_application_01/models/material.dart';
import 'package:flutter_application_01/services/almacen_local_service.dart';
import 'package:flutter_application_01/services/estudiante_libro_service.dart';
import 'package:flutter_application_01/services/libro_service.dart';
import 'package:flutter_application_01/services/material_service.dart';
import 'package:flutter_application_01/viewmodels/lector_viewmodel.dart';
import 'package:flutter_application_01/viewmodels/libro_form_viewmodel.dart';
import 'package:flutter_application_01/viewmodels/materiales_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeMaterial extends MaterialService {
  @override
  Future<List<Grado>> grados() async =>
      const [Grado(idGrado: 3, nombres: '3.º grado', nivel: 'Primaria')];

  @override
  Future<List<TipoTexto>> tiposTexto() async => const [
        TipoTexto(idTipoTexto: 1, nombres: 'Narrativo'),
        TipoTexto(idTipoTexto: 2, nombres: 'Informativo'),
      ];

  @override
  Future<List<Categoria>> categoriasDeTipoTexto(int idTipoTexto) async => [
        Categoria(idCategoria: idTipoTexto * 10, nombre: 'Cat $idTipoTexto', idTipoTexto: idTipoTexto),
      ];
}

class _FakeLibros extends LibroService {
  Map<String, Object?>? enviado;
  bool conectado = true;
  final pdfBytes = Uint8List.fromList([37, 80, 68, 70]);
  LibroContenido contenidoServidor = const LibroContenido(
    idLibro: 9,
    titulo: 'Manual',
    categoria: 'Ciencia',
    totalPaginas: 12,
    formato: LibroContenido.formatoPdf,
    paginas: [],
  );

  @override
  Future<LibroCreado> crear({
    required String titulo,
    String? descripcion,
    required int idGrado,
    required int idTipoTexto,
    required int idCategoria,
    required String autorNombres,
    String? autorApellidos,
    String? fechaPublicacion,
    String? texto,
    Uint8List? pdf,
    String? nombrePdf,
  }) async {
    enviado = {
      'titulo': titulo,
      'id_grado': idGrado,
      'id_tipo_texto': idTipoTexto,
      'id_categoria': idCategoria,
      'texto': texto,
      'pdf': pdf,
    };
    return LibroCreado(
      idLibro: 40,
      titulo: titulo,
      edadRecomendada: 8,
      categoria: 'Cat',
      tipoTexto: 'Narrativo',
      autor: autorNombres,
      totalPaginas: 3,
      formato: pdf == null ? 'texto' : 'pdf',
    );
  }

  @override
  Future<LibroContenido> contenido(int idLibro) async => contenidoServidor;

  Object? errorLibros;
  final List<int> categoriasPedidas = [];

  @override
  Future<List<Libro>> librosDeCategoria(int idCategoria) async {
    categoriasPedidas.add(idCategoria);
    if (errorLibros != null) throw errorLibros!;
    if (idCategoria == 99) return const [];
    return const [
      Libro(
        idLibro: 1,
        titulo: 'Ardilla',
        edadRecomendada: 8,
        estado: 'AC',
        idCategoria: 10,
        categoria: 'Cat 1',
        autor: 'Ciro Alegría',
        totalPaginas: 12,
      ),
      Libro(
        idLibro: 2,
        titulo: 'Zorro',
        edadRecomendada: 9,
        estado: 'AC',
        idCategoria: 10,
        categoria: 'Cat 1',
        totalPaginas: 5,
      ),
    ];
  }

  final List<int> paginasPedidas = [];

  @override
  Future<Uint8List> paginaPdf(int idLibro, int numero) async {
    if (!conectado) throw const ApiException(0, 'Sin conexión con el servidor');
    paginasPedidas.add(numero);
    return pdfBytes;
  }
}

class _FakeAlmacen extends AlmacenLocalService {
  final Map<int, LibroContenido> contenidos = {};

  @override
  Future<void> guardarContenido(LibroContenido contenido) async =>
      contenidos[contenido.idLibro] = contenido;

  @override
  Future<LibroContenido?> leerContenido(int idLibro) async => contenidos[idLibro];

  @override
  Future<List<LecturaPendiente>> leerColaLecturas() async => [];
}

class _FakeLecturas extends EstudianteLibroService {}

const _textoLargo =
    'Había una vez una biblioteca enorme donde los libros hablaban de noche.';

void main() {
  group('MaterialesViewModel (libros por categoría, solo lectura)', () {
    const categoria = Categoria(idCategoria: 10, nombre: 'Cat 1', idTipoTexto: 1);

    test('al elegir una categoría carga sus libros, con estado de carga', () async {
      final libros = _FakeLibros();
      final vm = MaterialesViewModel(service: _FakeMaterial(), libroService: libros);
      final carga = <bool>[];
      vm.addListener(() => carga.add(vm.cargandoLibros));

      await vm.elegirCategoria(categoria);

      expect(carga, [true, false]);
      expect(libros.categoriasPedidas, [10]);
      expect(vm.libros.map((l) => l.titulo), ['Ardilla', 'Zorro']);
      expect(vm.libros.first.autor, 'Ciro Alegría');
      expect(vm.libros.first.totalPaginas, 12);
      expect(vm.libros.first.edadRecomendada, 8);
      expect(vm.errorLibros, isNull);
    });

    test('una categoría sin libros deja la lista vacía y sin error', () async {
      final vm = MaterialesViewModel(service: _FakeMaterial(), libroService: _FakeLibros());
      await vm.elegirCategoria(const Categoria(idCategoria: 99, nombre: 'Vacía', idTipoTexto: 1));
      expect(vm.libros, isEmpty);
      expect(vm.errorLibros, isNull);
      expect(vm.cargandoLibros, isFalse);
    });

    test('si falla la carga muestra el error y no deja libros', () async {
      final libros = _FakeLibros()
        ..errorLibros = const ApiException(0, 'Sin conexión con el servidor');
      final vm = MaterialesViewModel(service: _FakeMaterial(), libroService: libros);

      await vm.elegirCategoria(categoria);

      expect(vm.errorLibros, 'Sin conexión con el servidor');
      expect(vm.libros, isEmpty);
      expect(vm.cargandoLibros, isFalse);
    });

    test('cambiar de tipo de texto limpia la categoría y sus libros', () async {
      final vm = MaterialesViewModel(service: _FakeMaterial(), libroService: _FakeLibros());
      await vm.elegirCategoria(categoria);

      await vm.seleccionar(const TipoTexto(idTipoTexto: 2, nombres: 'Informativo'));

      expect(vm.categoriaSeleccionada, isNull);
      expect(vm.libros, isEmpty);
    });
  });

  group('LibroFormViewModel (docente agrega libros)', () {
    Future<LibroFormViewModel> listo(_FakeLibros libros) async {
      final vm = LibroFormViewModel(libroService: libros, materialService: _FakeMaterial());
      await vm.cargar();
      return vm;
    }

    Future<bool> guardar(LibroFormViewModel vm, {String texto = _textoLargo}) =>
        vm.guardar(
          titulo: 'El cuento largo',
          descripcion: '',
          autorNombres: 'Ana',
          autorApellidos: '',
          texto: texto,
        );

    test('carga grados y tipos de texto, y categorías según el tipo', () async {
      final vm = await listo(_FakeLibros());
      expect(vm.catalogosListos, isTrue);

      await vm.elegirTipoTexto(2);
      expect(vm.categorias.single.idCategoria, 20);

      vm.elegirCategoria(20);
      await vm.elegirTipoTexto(1);
      expect(vm.idCategoria, isNull, reason: 'cambiar el tipo limpia la categoría');
      expect(vm.categorias.single.idCategoria, 10);
    });

    test('exige grado, tipo de texto y categoría', () async {
      final libros = _FakeLibros();
      final vm = await listo(libros);

      expect(await guardar(vm), isFalse);
      expect(vm.errorMessage, 'Elige el grado');
      expect(libros.enviado, isNull);
    });

    test('envía el texto pegado con grado, tipo y categoría', () async {
      final libros = _FakeLibros();
      final vm = await listo(libros);
      vm.elegirGrado(3);
      await vm.elegirTipoTexto(1);
      vm.elegirCategoria(10);

      expect(await guardar(vm, texto: 'corto'), isFalse);
      expect(vm.errorMessage, contains('al menos 50'));

      expect(await guardar(vm), isTrue);
      expect(libros.enviado, containsPair('id_categoria', 10));
      expect(libros.enviado!['texto'], _textoLargo);
      expect(libros.enviado!['pdf'], isNull);
      expect(vm.creado!.idLibro, 40);
    });

    test('en modo PDF exige el archivo y no envía texto', () async {
      final libros = _FakeLibros();
      final vm = await listo(libros);
      vm
        ..elegirGrado(3)
        ..elegirOrigen(OrigenContenido.pdf);
      await vm.elegirTipoTexto(1);
      vm.elegirCategoria(10);

      expect(await guardar(vm), isFalse);
      expect(vm.errorMessage, 'Sube el PDF del libro');

      expect(vm.fijarPdf(Uint8List(10), 'foto.png'), 'Elige un archivo PDF');
      expect(vm.fijarPdf(Uint8List(10), 'libro.PDF'), isNull);
      expect(await guardar(vm), isTrue);
      expect(libros.enviado!['texto'], isNull);
      expect((libros.enviado!['pdf'] as Uint8List).length, 10);
    });
  });

  group('LectorViewModel con libros PDF', () {
    const libro = Libro(
      idLibro: 9,
      titulo: 'Manual',
      edadRecomendada: 8,
      estado: 'AC',
      idCategoria: 1,
      categoria: 'Ciencia',
      totalPaginas: 12,
      descargado: true,
      paginaActual: 4,
    );

    test('pide cada página como imagen, una sola vez, y no guarda el PDF',
        () async {
      final libros = _FakeLibros();
      final almacen = _FakeAlmacen();
      final vm = LectorViewModel(
        libroService: libros,
        lecturaService: _FakeLecturas(),
        almacen: almacen,
      );
      addTearDown(vm.dispose);

      await vm.iniciar(libro);
      expect(vm.esPdf, isTrue);
      expect(vm.totalPaginas, 12);
      expect(vm.paginaActual, 4);
      expect(libros.paginasPedidas, [4], reason: 'abre en la página guardada');

      expect(await vm.imagenPagina(4), libros.pdfBytes);
      await vm.imagenPagina(5);
      expect(libros.paginasPedidas, [4, 5], reason: 'la página 4 ya estaba en memoria');

      await vm.cerrar();
      expect(almacen.contenidos[9]!.paginas, isEmpty, reason: 'no guarda el PDF');
    });

    test('sin internet avisa que el PDF necesita conexión', () async {
      final libros = _FakeLibros()..conectado = false;
      final vm = LectorViewModel(
        libroService: libros,
        lecturaService: _FakeLecturas(),
        almacen: _FakeAlmacen(),
      );
      addTearDown(vm.dispose);

      await vm.iniciar(libro);

      expect(vm.uiState, UiState.error);
      expect(vm.errorMessage, 'Los libros PDF se leen con internet');
      expect(vm.tieneContenido, isFalse);
    });
  });
}
