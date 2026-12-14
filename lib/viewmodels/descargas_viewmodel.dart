import '../core/constantes.dart';
import '../core/errors.dart';
import '../models/estudiante_libro.dart';
import '../services/almacen_local_service.dart';
import '../services/estudiante_libro_service.dart';
import 'base_viewmodel.dart';

export 'base_viewmodel.dart' show UiState;

/// Libros descargados, contador "7 de 10" y eliminación que conserva el
/// avance y las copas (HUE13/15/18). Sin conexión muestra los libros
/// guardados en el dispositivo (HUE04).
class DescargasViewModel extends BaseViewModel {
  final EstudianteLibroService _service;
  final AlmacenLocalService _almacen;

  DescargasViewModel({
    EstudianteLibroService? service,
    AlmacenLocalService? almacen,
  })  : _service = service ?? EstudianteLibroService(),
        _almacen = almacen ?? AlmacenLocalService();

  List<EstudianteLibro> libros = [];
  int descargasActivas = 0;
  int limiteDescargas = limiteDescargasPorDefecto;
  bool sinConexion = false;
  String? mensajeExito;

  String get textoCupo => '$descargasActivas de $limiteDescargas';

  bool get cupoLleno => descargasActivas >= limiteDescargas;

  bool get sinLibros => uiState == UiState.success && libros.isEmpty;

  Future<void> cargar() async {
    uiState = UiState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      final datos = await _service.descargas();
      libros = datos.libros;
      descargasActivas = datos.descargasActivas;
      limiteDescargas = datos.limiteDescargas;
      sinConexion = false;
      uiState = UiState.success;
    } on ApiException catch (e) {
      if (e.statusCode == 0) {
        await _cargarDelDispositivo();
      } else {
        errorMessage = e.message;
        uiState = UiState.error;
      }
    } catch (_) {
      errorMessage = 'No se pudieron cargar tus libros';
      uiState = UiState.error;
    }
    notifyListeners();
  }

  /// Sin conexión: arma la lista con el contenido guardado en el dispositivo.
  Future<void> _cargarDelDispositivo() async {
    final locales = <EstudianteLibro>[];
    for (final idLibro in await _almacen.idsDescargados()) {
      final contenido = await _almacen.leerContenido(idLibro);
      if (contenido == null) continue;
      locales.add(
        EstudianteLibro(
          idEstudiante: 0,
          idLibro: contenido.idLibro,
          titulo: contenido.titulo,
          totalPaginas: contenido.esPdf
              ? contenido.totalPaginas
              : contenido.paginas.length,
          estadoDescarga: 'SI',
        ),
      );
    }
    libros = locales;
    descargasActivas = locales.length;
    sinConexion = true;
    uiState = UiState.success;
  }

  /// Quitar un libro exige internet (HUE18): mismo texto en el botón y en el
  /// error si la llamada falla.
  static const textoNecesitaInternet = 'Necesitas internet para quitar un libro';

  /// Motivo por el que "Quitar" está deshabilitado, o `null` si se puede.
  String? get motivoQuitar => sinConexion ? textoNecesitaInternet : null;

  /// Texto de confirmación antes de eliminar.
  String confirmacion(EstudianteLibro libro) =>
      '¿Quitar "${libro.titulo}"? Tu avance y tus copas se conservan';

  Future<bool> eliminar(EstudianteLibro libro) async {
    mensajeExito = null;
    errorMessage = null;
    if (sinConexion) {
      errorMessage = textoNecesitaInternet;
      notifyListeners();
      return false;
    }
    try {
      await _service.eliminar(libro.idLibro);
      await _almacen.eliminarContenido(libro.idLibro);
      libros = libros.where((e) => e.idLibro != libro.idLibro).toList();
      descargasActivas = libros.length;
      mensajeExito = 'Quitaste "${libro.titulo}". Tus copas siguen contigo';
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      errorMessage = e.statusCode == 0 ? textoNecesitaInternet : e.message;
    } catch (_) {
      errorMessage = 'No se pudo quitar el libro';
    }
    notifyListeners();
    return false;
  }
}
