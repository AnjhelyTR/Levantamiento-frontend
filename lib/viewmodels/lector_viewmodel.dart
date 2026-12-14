import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import '../core/errors.dart';
import '../models/estudiante_libro.dart';
import '../models/libro.dart';
import '../services/almacen_local_service.dart';
import '../services/estudiante_libro_service.dart';
import '../services/libro_service.dart';
import 'base_viewmodel.dart';

export 'base_viewmodel.dart' show UiState;

/// Lectura sin conexión con cola de sincronización (HUE04) y tiempo por
/// página: 1 copa por página nueva con al menos 2 minutos (HUE05).
///
/// Los libros de texto se leen página por página (el servidor ya dividió los
/// textos largos). De los libros PDF se pide cada página como imagen y queda
/// solo en memoria: no se guardan en el dispositivo, así que necesitan
/// internet.
///
/// El tiempo de la página se acumula aquí y se envía al cambiar de página o
/// al cerrar; el servidor decide si corresponde la copa.
class LectorViewModel extends BaseViewModel {
  final LibroService _libroService;
  final EstudianteLibroService _lecturaService;
  final AlmacenLocalService _almacen;

  LectorViewModel({
    LibroService? libroService,
    EstudianteLibroService? lecturaService,
    AlmacenLocalService? almacen,
  })  : _libroService = libroService ?? LibroService(),
        _lecturaService = lecturaService ?? EstudianteLibroService(),
        _almacen = almacen ?? AlmacenLocalService();

  /// Segundos mínimos en una página nueva para ganar la copa.
  static const int segundosPorCopa = 120;

  /// Tope de segundos por registro que acepta el servidor.
  static const int segundosMaximos = 3600;

  Libro? libro;
  LibroContenido? contenido;

  /// Páginas de un libro PDF ya pedidas (imágenes en memoria).
  final Map<int, Future<Uint8List>> _paginasPdf = {};
  bool _pdfDisponible = false;

  /// Imagen de la página [numero] de un libro PDF. Se pide una sola vez; si
  /// falla se olvida para poder reintentar. No avisa a los oyentes, así que
  /// la vista puede llamarla mientras construye.
  Future<Uint8List> imagenPagina(int numero) {
    final idLibro = libro!.idLibro;
    return _paginasPdf.putIfAbsent(numero, () {
      final pedido = _libroService.paginaPdf(idLibro, numero);
      pedido.then<void>((_) {}, onError: (Object _) {
        _paginasPdf.remove(numero);
      });
      return pedido;
    });
  }
  int paginaActual = 1;
  int segundosPagina = 0;

  bool leyendoSinConexion = false;
  bool cuestionarioDisponible = false;
  int lecturasPendientes = 0;
  int? ultimasCopasGanadas;
  int? copasTotales;

  Timer? _reloj;

  bool get esPdf => contenido?.esPdf ?? false;

  int get totalPaginas {
    final actual = contenido;
    if (actual == null) return 0;
    if (actual.esPdf) return _pdfDisponible ? actual.totalPaginas : 0;
    return actual.paginas.length;
  }

  bool get tieneContenido => totalPaginas > 0;

  bool get esUltimaPagina => tieneContenido && paginaActual >= totalPaginas;

  /// Segundos que faltan para ganar la copa de esta página.
  int get segundosParaCopa =>
      segundosPagina >= segundosPorCopa ? 0 : segundosPorCopa - segundosPagina;

  String get tiempoPagina {
    final minutos = (segundosPagina ~/ 60).toString().padLeft(2, '0');
    final segundos = (segundosPagina % 60).toString().padLeft(2, '0');
    return '$minutos:$segundos';
  }

  String get textoPagina => 'Página $paginaActual de $totalPaginas';

  String? get contenidoPagina => contenido?.contenidoDe(paginaActual);

  /// Abre el libro: primero lo guardado en el dispositivo y, si no está,
  /// lo pide al servidor y lo guarda.
  Future<void> iniciar(Libro libroAbierto) async {
    libro = libroAbierto;
    await ejecutar(
      () async {
        var local = await _almacen.leerContenido(libroAbierto.idLibro);
        if (local == null || (!local.esPdf && local.paginas.isEmpty)) {
          local = await _libroService.contenido(libroAbierto.idLibro);
          await _almacen.guardarContenido(local);
        }
        contenido = local;
        _pdfDisponible = false;
        final paginas = local.esPdf ? local.totalPaginas : local.paginas.length;
        paginaActual = libroAbierto.paginaActual.clamp(1, max(1, paginas));
        if (local.esPdf) {
          // La primera página confirma que hay conexión para leer el PDF.
          try {
            await imagenPagina(paginaActual);
          } on ApiException catch (e) {
            if (e.statusCode == 0) {
              throw const ApiException(0, 'Los libros PDF se leen con internet');
            }
            rethrow;
          }
          _pdfDisponible = true;
        }
        segundosPagina = 0;
        lecturasPendientes = (await _almacen.leerColaLecturas()).length;
      },
      errorGenerico: 'No se pudo abrir el libro',
    );
    if (uiState == UiState.success) {
      _iniciarReloj();
      await sincronizarPendientes();
    }
  }

  void _iniciarReloj() {
    _reloj?.cancel();
    _reloj = Timer.periodic(const Duration(seconds: 1), (_) => tic());
  }

  /// Suma un segundo a la página actual (lo llama el reloj).
  void tic() {
    segundosPagina++;
    notifyListeners();
  }

  Future<void> paginaSiguiente() => irAPagina(paginaActual + 1);

  Future<void> paginaAnterior() => irAPagina(paginaActual - 1);

  /// Registra el tiempo de la página actual y pasa a [numero].
  Future<void> irAPagina(int numero) async {
    if (!tieneContenido || numero < 1 || numero > totalPaginas) return;
    await registrarPaginaActual();
    paginaActual = numero;
    segundosPagina = 0;
    notifyListeners();
  }

  /// Envía el tiempo de la página actual. Sin conexión lo deja en cola.
  Future<void> registrarPaginaActual() async {
    final idLibro = libro?.idLibro;
    if (idLibro == null || segundosPagina < 1) return;
    final pendiente = LecturaPendiente(
      idLibro: idLibro,
      numeroPagina: paginaActual,
      segundos: segundosPagina.clamp(1, segundosMaximos),
    );
    segundosPagina = 0;
    try {
      _aplicar(await _enviar(pendiente));
      leyendoSinConexion = false;
    } on ApiException catch (e) {
      if (e.statusCode == 0) {
        await _almacen.encolarLectura(pendiente);
        lecturasPendientes++;
        leyendoSinConexion = true;
      } else {
        errorMessage = e.message;
      }
    }
    notifyListeners();
  }

  Future<LecturaRespuesta> _enviar(LecturaPendiente lectura) =>
      _lecturaService.registrarLectura(
        idLibro: lectura.idLibro,
        numeroPagina: lectura.numeroPagina,
        segundos: lectura.segundos,
      );

  void _aplicar(LecturaRespuesta respuesta) {
    ultimasCopasGanadas = respuesta.copasGanadas;
    copasTotales = respuesta.copasTotales;
    if (respuesta.idLibro == libro?.idLibro) {
      cuestionarioDisponible = respuesta.cuestionarioDisponible;
    }
  }

  /// Envía en orden las lecturas guardadas sin conexión. Se detiene en la
  /// primera que no llega (sigue sin conexión) y descarta las que el servidor
  /// rechaza por regla de negocio.
  Future<void> sincronizarPendientes() async {
    final cola = await _almacen.leerColaLecturas();
    if (cola.isEmpty) return;
    final restantes = List<LecturaPendiente>.from(cola);
    for (final lectura in cola) {
      try {
        _aplicar(await _enviar(lectura));
      } on ApiException catch (e) {
        if (e.statusCode == 0) break;
      }
      restantes.remove(lectura);
    }
    await _almacen.guardarColaLecturas(restantes);
    lecturasPendientes = restantes.length;
    leyendoSinConexion = restantes.isNotEmpty;
    notifyListeners();
  }

  /// Registra la página abierta antes de salir de la pantalla.
  Future<void> cerrar() async {
    _reloj?.cancel();
    _reloj = null;
    await registrarPaginaActual();
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }
}
