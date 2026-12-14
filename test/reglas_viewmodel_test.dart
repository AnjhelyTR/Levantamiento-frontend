import 'package:flutter_application_01/core/errors.dart';
import 'package:flutter_application_01/models/estudiante_libro.dart';
import 'package:flutter_application_01/models/juego.dart';
import 'package:flutter_application_01/models/libro.dart';
import 'package:flutter_application_01/models/material.dart';
import 'package:flutter_application_01/services/almacen_local_service.dart';
import 'package:flutter_application_01/services/estudiante_libro_service.dart';
import 'package:flutter_application_01/services/juego_service.dart';
import 'package:flutter_application_01/services/libro_service.dart';
import 'package:flutter_application_01/services/material_service.dart';
import 'package:flutter_application_01/viewmodels/biblioteca_viewmodel.dart';
import 'package:flutter_application_01/viewmodels/juegos_viewmodel.dart';
import 'package:flutter_application_01/viewmodels/lector_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';

const _sinConexion = ApiException(0, 'Sin conexión con el servidor');

Libro _libro({bool descargado = false}) => Libro(
      idLibro: 2,
      titulo: 'El patito feo',
      edadRecomendada: 6,
      estado: 'AC',
      idCategoria: 1,
      categoria: 'Cuentos',
      totalPaginas: 3,
      descargado: descargado,
    );

const _contenido = LibroContenido(
  idLibro: 2,
  titulo: 'El patito feo',
  categoria: 'Cuentos',
  totalPaginas: 3,
  paginas: [
    PaginaContenido(numeroPagina: 1, contenido: 'uno'),
    PaginaContenido(numeroPagina: 2, contenido: 'dos'),
    PaginaContenido(numeroPagina: 3, contenido: 'tres'),
  ],
);

class _FakeAlmacen extends AlmacenLocalService {
  _FakeAlmacen({this.descargarLibros = true});

  bool descargarLibros;
  final Map<int, LibroContenido> contenidos = {};
  List<LecturaPendiente> colaLecturas = [];
  List<int> colaPartidas = [];

  @override
  Future<bool> leerDescargarLibros() async => descargarLibros;

  @override
  Future<void> guardarDescargarLibros(bool descargar) async =>
      descargarLibros = descargar;

  @override
  Future<void> guardarContenido(LibroContenido contenido) async =>
      contenidos[contenido.idLibro] = contenido;

  @override
  Future<LibroContenido?> leerContenido(int idLibro) async => contenidos[idLibro];

  @override
  Future<List<LecturaPendiente>> leerColaLecturas() async => List.of(colaLecturas);

  @override
  Future<void> guardarColaLecturas(List<LecturaPendiente> cola) async =>
      colaLecturas = List.of(cola);

  @override
  Future<void> encolarLectura(LecturaPendiente pendiente) async =>
      colaLecturas.add(pendiente);

  @override
  Future<List<int>> leerColaPartidas() async => List.of(colaPartidas);

  @override
  Future<void> guardarColaPartidas(List<int> cola) async =>
      colaPartidas = List.of(cola);

  @override
  Future<void> encolarPartida(int idJuego) async => colaPartidas.add(idJuego);
}

class _FakeLibroService extends LibroService {
  _FakeLibroService({this.descargasActivas = 0, this.libros = const []});

  int descargasActivas;
  List<Libro> libros;
  final List<int> descargados = [];
  int contenidosPedidos = 0;
  int catalogosPedidos = 0;
  bool conectado = true;
  ApiException? errorAlDescargar;
  bool falloContenido = false;

  /// Último valor de `soloNoDescargados` con que se pidió el catálogo.
  bool? ultimoSoloNoDescargados;

  @override
  Future<Catalogo> catalogo({
    int? idCategoria,
    int? edad,
    String? buscar,
    bool soloNoDescargados = false,
  }) async {
    catalogosPedidos++;
    ultimoSoloNoDescargados = soloNoDescargados;
    if (!conectado) throw _sinConexion;
    return Catalogo(
      libros: soloNoDescargados ? libros.where((l) => !l.descargado).toList() : libros,
      descargasActivas: descargasActivas,
      limiteDescargas: 10,
    );
  }

  @override
  Future<EstudianteLibro> descargar(int idLibro) async {
    if (errorAlDescargar != null) throw errorAlDescargar!;
    descargados.add(idLibro);
    descargasActivas++;
    return EstudianteLibro(
      idEstudiante: 1,
      idLibro: idLibro,
      titulo: 'T',
      totalPaginas: 3,
      estadoDescarga: 'SI',
    );
  }

  @override
  Future<LibroContenido> contenido(int idLibro) async {
    contenidosPedidos++;
    if (falloContenido) throw _sinConexion;
    return _contenido;
  }
}

/// Solo la baja (`DELETE`) que usa el rollback de una descarga fallida.
class _FakeBajaService extends EstudianteLibroService {
  _FakeBajaService(this._libros, {this.falla = false});

  final _FakeLibroService _libros;
  final bool falla;
  final List<int> eliminados = [];

  @override
  Future<void> eliminar(int idLibro) async {
    if (falla) throw _sinConexion;
    eliminados.add(idLibro);
    _libros.descargasActivas--;
  }
}

class _FakeMaterialService extends MaterialService {
  @override
  Future<List<Categoria>> categorias() async =>
      const [Categoria(idCategoria: 1, nombre: 'Cuentos', idTipoTexto: 1)];
}

class _FakeLecturaService extends EstudianteLibroService {
  bool conectado = true;
  final List<(int, int)> enviadas = [];

  @override
  Future<LecturaRespuesta> registrarLectura({
    required int idLibro,
    required int numeroPagina,
    required int segundos,
  }) async {
    if (!conectado) throw _sinConexion;
    enviadas.add((numeroPagina, segundos));
    return LecturaRespuesta(
      idLibro: idLibro,
      numeroPagina: numeroPagina,
      copasGanadas: segundos >= 120 ? 1 : 0,
      copasTotales: 4,
      paginasLeidas: numeroPagina,
      paginaActual: numeroPagina,
      tiempoLectura: segundos,
      cuestionarioDisponible: numeroPagina == 3,
    );
  }
}

class _FakeJuegoService extends JuegoService {
  _FakeJuegoService({this.saldo = 10});

  int saldo;
  bool conectado = true;
  int cobradas = 0;

  @override
  Future<List<Juego>> listar() async => const [
        Juego(idJuego: 1, nombre: 'Rompecabezas', costoCopas: 5, puedeJugar: true),
        Juego(idJuego: 3, nombre: 'Adivina la palabra', costoCopas: 10),
      ];

  @override
  Future<Partida> jugar(int idJuego) async {
    if (!conectado) throw _sinConexion;
    const costo = 5;
    if (saldo < costo) {
      throw const ApiException(409, 'Te faltan 2 copas para jugar este juego');
    }
    saldo -= costo;
    cobradas++;
    return Partida(
      idJuego: idJuego,
      nombre: 'Rompecabezas',
      costoPagado: costo,
      copasRestantes: saldo,
      vecesJugadas: cobradas,
      copasGastadas: cobradas * costo,
    );
  }
}

void main() {
  group('BibliotecaViewModel (cupo de 10 y opción de descarga)', () {
    BibliotecaViewModel crear(
      _FakeLibroService libros,
      _FakeAlmacen almacen, {
      _FakeBajaService? baja,
    }) =>
        BibliotecaViewModel(
          libroService: libros,
          estudianteLibroService: baja ?? _FakeBajaService(libros),
          materialService: _FakeMaterialService(),
          almacen: almacen,
        );

    test('muestra el indicador "7 de 10" y carga las categorías', () async {
      final vm = crear(
        _FakeLibroService(descargasActivas: 7, libros: [_libro()]),
        _FakeAlmacen(),
      );

      await vm.cargar();

      expect(vm.textoCupo, '7 de 10');
      expect(vm.cupoLleno, isFalse);
      expect(vm.categorias.single.nombre, 'Cuentos');
      expect(vm.puedeDescargar(vm.libros.single), isTrue);
    });

    test('con 10 libros la descarga queda bloqueada con aviso', () async {
      final libros = _FakeLibroService(descargasActivas: 10, libros: [_libro()]);
      final vm = crear(libros, _FakeAlmacen());
      await vm.cargar();

      expect(vm.puedeDescargar(_libro()), isFalse);
      expect(await vm.descargar(_libro()), isFalse);
      expect(vm.errorMessage, contains('Elimina uno para descargar otro'));
      expect(libros.descargados, isEmpty);
    });

    test('"No descargar libros" impide descargar aunque haya cupo', () async {
      final libros = _FakeLibroService(descargasActivas: 2, libros: [_libro()]);
      final vm = crear(libros, _FakeAlmacen(descargarLibros: false));
      await vm.cargar();

      expect(await vm.descargar(_libro()), isFalse);
      expect(vm.errorMessage, contains('No descargar libros'));
      expect(libros.descargados, isEmpty);
    });

    test('descargar guarda el contenido en el dispositivo', () async {
      final libros = _FakeLibroService(descargasActivas: 2, libros: [_libro()]);
      final almacen = _FakeAlmacen();
      final vm = crear(libros, almacen);
      await vm.cargar();

      expect(await vm.descargar(_libro()), isTrue);
      expect(libros.descargados, [2]);
      expect(almacen.contenidos[2]?.paginas, hasLength(3));
      expect(vm.textoCupo, '3 de 10');
    });

    test('sin internet avisa y deshabilita la descarga', () async {
      final libros = _FakeLibroService(descargasActivas: 2, libros: [_libro()])
        ..conectado = false;
      final vm = crear(libros, _FakeAlmacen());
      await vm.cargar();

      expect(vm.sinConexion, isTrue);
      expect(vm.puedeDescargar(_libro()), isFalse);
      expect(vm.motivoBloqueo(_libro()), 'Necesitas internet');
      expect(await vm.descargar(_libro()), isFalse);
      expect(libros.descargados, isEmpty);

      libros.conectado = true;
      await vm.cargar();
      expect(vm.sinConexion, isFalse);
      expect(vm.puedeDescargar(vm.libros.single), isTrue);
    });

    test('el catálogo oculta los libros ya descargados (HUE17)', () async {
      final libros = _FakeLibroService(
        libros: [_libro(descargado: true), _libro()],
      );
      final vm = crear(libros, _FakeAlmacen());
      await vm.cargar();

      expect(libros.ultimoSoloNoDescargados, isTrue);
      expect(vm.libros, hasLength(1));
      expect(vm.libros.single.descargado, isFalse);
      // Defensa: si aun así llegara uno descargado, no se puede volver a bajar.
      expect(vm.motivoBloqueo(_libro(descargado: true)), 'Ya tienes este libro descargado');
    });

    test('tras descargar, el libro sale del catálogo y el contador sube', () async {
      final libros = _FakeLibroService(descargasActivas: 2, libros: [_libro()]);
      final vm = crear(libros, _FakeAlmacen());
      await vm.cargar();
      expect(vm.libros, hasLength(1));

      // El servidor ahora lo marca como descargado y deja de ofrecerlo.
      libros.libros = [_libro(descargado: true)];
      expect(await vm.descargar(_libro()), isTrue);

      expect(vm.libros, isEmpty);
      expect(vm.sinResultados, isTrue);
      expect(vm.textoCupo, '3 de 10');
    });

    test('si falla guardar el contenido revierte la descarga en el servidor',
        () async {
      final libros = _FakeLibroService(descargasActivas: 2, libros: [_libro()])
        ..falloContenido = true;
      final baja = _FakeBajaService(libros);
      final almacen = _FakeAlmacen();
      final vm = crear(libros, almacen, baja: baja);
      await vm.cargar();

      expect(await vm.descargar(_libro()), isFalse);
      expect(baja.eliminados, [2]);
      expect(almacen.contenidos, isEmpty);
      expect(vm.textoCupo, '2 de 10'); // el cupo vuelve a quedar libre
      expect(vm.errorMessage, contains('No se pudo guardar el libro'));
    });

    test('si el rollback también falla lo dice de forma explícita', () async {
      final libros = _FakeLibroService(descargasActivas: 2, libros: [_libro()])
        ..falloContenido = true;
      final baja = _FakeBajaService(libros, falla: true);
      final vm = crear(libros, _FakeAlmacen(), baja: baja);
      await vm.cargar();

      expect(await vm.descargar(_libro()), isFalse);
      expect(baja.eliminados, isEmpty);
      expect(vm.errorMessage, contains('tampoco liberar su cupo'));
      expect(vm.errorMessage, contains('Mis libros'));
      expect(vm.textoCupo, '3 de 10'); // refleja lo que cuenta el servidor
    });

    test('un 409 refresca el contador y conserva el aviso del servidor',
        () async {
      final libros = _FakeLibroService(descargasActivas: 9, libros: [_libro()]);
      final vm = crear(libros, _FakeAlmacen());
      await vm.cargar();
      expect(vm.textoCupo, '9 de 10');

      // Otro dispositivo llenó el cupo: la app aún cree que hay lugar.
      libros
        ..descargasActivas = 10
        ..errorAlDescargar = const ApiException(
          409,
          'Ya tienes 10 libros descargados. Elimina uno para descargar otro.',
        );
      final antes = libros.catalogosPedidos;

      expect(await vm.descargar(_libro()), isFalse);
      expect(libros.catalogosPedidos, antes + 1);
      expect(vm.textoCupo, '10 de 10');
      expect(vm.cupoLleno, isTrue);
      expect(vm.errorMessage, contains('Elimina uno para descargar otro'));
    });
  });

  group('LectorViewModel (lectura sin conexión)', () {
    test('abre el libro guardado sin pedirlo al servidor', () async {
      final libros = _FakeLibroService();
      final almacen = _FakeAlmacen()..contenidos[2] = _contenido;
      final vm = LectorViewModel(
        libroService: libros,
        lecturaService: _FakeLecturaService(),
        almacen: almacen,
      );

      await vm.iniciar(_libro(descargado: true));
      addTearDown(vm.dispose);

      expect(vm.uiState, UiState.success);
      expect(vm.contenidoPagina, 'uno');
      expect(libros.contenidosPedidos, 0);
    });

    test('envía el tiempo de la página al avanzar', () async {
      final lecturas = _FakeLecturaService();
      final vm = LectorViewModel(
        libroService: _FakeLibroService(),
        lecturaService: lecturas,
        almacen: _FakeAlmacen()..contenidos[2] = _contenido,
      );
      await vm.iniciar(_libro(descargado: true));
      addTearDown(vm.dispose);

      for (var i = 0; i < 120; i++) {
        vm.tic();
      }
      expect(vm.segundosParaCopa, 0);
      await vm.paginaSiguiente();

      expect(lecturas.enviadas, [(1, 120)]);
      expect(vm.ultimasCopasGanadas, 1);
      expect(vm.paginaActual, 2);
      expect(vm.segundosPagina, 0);
    });

    test('sin conexión deja la lectura en cola y la envía al reconectar',
        () async {
      final lecturas = _FakeLecturaService()..conectado = false;
      final almacen = _FakeAlmacen()..contenidos[2] = _contenido;
      final vm = LectorViewModel(
        libroService: _FakeLibroService(),
        lecturaService: lecturas,
        almacen: almacen,
      );
      await vm.iniciar(_libro(descargado: true));
      addTearDown(vm.dispose);

      for (var i = 0; i < 130; i++) {
        vm.tic();
      }
      await vm.paginaSiguiente();

      expect(vm.leyendoSinConexion, isTrue);
      expect(vm.lecturasPendientes, 1);
      expect(almacen.colaLecturas.single.segundos, 130);
      expect(vm.paginaActual, 2); // se sigue leyendo sin conexión

      lecturas.conectado = true;
      await vm.sincronizarPendientes();

      expect(lecturas.enviadas, [(1, 130)]);
      expect(almacen.colaLecturas, isEmpty);
      expect(vm.lecturasPendientes, 0);
      expect(vm.leyendoSinConexion, isFalse);
    });
  });

  group('JuegosViewModel (partidas pagadas con copas)', () {
    test('abrir un juego no cobra: solo revisa el saldo', () async {
      final service = _FakeJuegoService(saldo: 10);
      final vm = JuegosViewModel(service: service, almacen: _FakeAlmacen());
      await vm.cargar(copasActuales: 10);

      expect(vm.validarInicio(vm.juegos.first), isTrue);
      expect(vm.copas, 10);
      expect(service.cobradas, 0);
    });

    test('terminar la partida la cobra y actualiza el saldo', () async {
      final service = _FakeJuegoService(saldo: 10);
      final vm = JuegosViewModel(service: service, almacen: _FakeAlmacen());
      await vm.cargar(copasActuales: 10);

      expect(await vm.cobrarPartida(vm.juegos.first), isTrue);
      expect(vm.copas, 5);
      expect(service.cobradas, 1);
      expect(vm.juegos.first.vecesJugadas, 1);
      expect(vm.mensajeExito, 'Se descontaron 5 copas');
    });

    test('sin copas suficientes avisa cuántas faltan y no abre el juego',
        () async {
      final service = _FakeJuegoService(saldo: 3);
      final vm = JuegosViewModel(service: service, almacen: _FakeAlmacen());
      await vm.cargar(copasActuales: 3);

      expect(vm.avisoSaldo(vm.juegos.first), 'Te faltan 2 copas');
      expect(vm.validarInicio(vm.juegos.first), isFalse);
      expect(vm.errorMessage, 'Te faltan 2 copas');
      expect(service.cobradas, 0);
    });

    test('si al terminar ya no alcanza, el servidor rechaza el cobro',
        () async {
      final service = _FakeJuegoService(saldo: 3);
      final vm = JuegosViewModel(service: service, almacen: _FakeAlmacen());
      await vm.cargar(copasActuales: 10);

      expect(await vm.cobrarPartida(vm.juegos.first), isFalse);
      expect(vm.errorMessage, 'Te faltan 2 copas para jugar este juego');
      expect(service.cobradas, 0);
    });

    test('sin conexión la partida queda en cola y se cobra al reconectar',
        () async {
      final service = _FakeJuegoService(saldo: 10);
      final almacen = _FakeAlmacen();
      final vm = JuegosViewModel(service: service, almacen: almacen);
      await vm.cargar(copasActuales: 10);

      service.conectado = false;
      expect(await vm.cobrarPartida(vm.juegos.first), isTrue);
      expect(vm.copas, 5);
      expect(almacen.colaPartidas, [1]);
      expect(service.cobradas, 0);

      service.conectado = true;
      await vm.sincronizarPendientes();

      expect(service.cobradas, 1);
      expect(almacen.colaPartidas, isEmpty);
      expect(vm.partidasPendientes, 0);
    });
  });
}
