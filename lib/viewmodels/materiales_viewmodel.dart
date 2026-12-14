import '../core/errors.dart';
import '../models/libro.dart';
import '../models/material.dart';
import '../services/libro_service.dart';
import '../services/material_service.dart';
import 'base_viewmodel.dart';

export 'base_viewmodel.dart' show UiState;

/// Tipos de texto y sus categorías para que el docente elija materiales de
/// enseñanza (HUD02).
class MaterialesViewModel extends BaseViewModel {
  final MaterialService _service;
  final LibroService _libroService;

  MaterialesViewModel({MaterialService? service, LibroService? libroService})
      : _service = service ?? MaterialService(),
        _libroService = libroService ?? LibroService();

  List<TipoTexto> tiposTexto = [];
  TipoTexto? seleccionado;
  List<Categoria> categorias = [];
  bool cargandoCategorias = false;

  /// Categoría elegida y sus libros (solo lectura, de cualquier docente).
  Categoria? categoriaSeleccionada;
  List<Libro> libros = [];
  bool cargandoLibros = false;
  String? errorLibros;

  /// Carga los libros de la categoría. Una respuesta tardía de una categoría
  /// que ya no está elegida se descarta.
  Future<void> elegirCategoria(Categoria categoria) async {
    categoriaSeleccionada = categoria;
    libros = [];
    errorLibros = null;
    cargandoLibros = true;
    notifyListeners();
    try {
      final lista = await _libroService.librosDeCategoria(categoria.idCategoria);
      if (categoriaSeleccionada?.idCategoria == categoria.idCategoria) libros = lista;
    } on ApiException catch (e) {
      if (categoriaSeleccionada?.idCategoria == categoria.idCategoria) {
        errorLibros = e.message;
      }
    } catch (_) {
      if (categoriaSeleccionada?.idCategoria == categoria.idCategoria) {
        errorLibros = 'No se pudieron cargar los libros';
      }
    } finally {
      if (categoriaSeleccionada?.idCategoria == categoria.idCategoria) {
        cargandoLibros = false;
        notifyListeners();
      }
    }
  }

  bool get sinTipos => uiState == UiState.success && tiposTexto.isEmpty;

  Future<void> cargar() async {
    await ejecutar(
      () async => tiposTexto = await _service.tiposTexto(),
      errorGenerico: 'No se pudieron cargar los tipos de texto',
    );
  }

  Future<void> seleccionar(TipoTexto tipo) async {
    seleccionado = tipo;
    categorias = [];
    categoriaSeleccionada = null;
    libros = [];
    errorLibros = null;
    cargandoLibros = false;
    cargandoCategorias = true;
    notifyListeners();
    await ejecutar(
      () async =>
          categorias = await _service.categoriasDeTipoTexto(tipo.idTipoTexto),
      errorGenerico: 'No se pudieron cargar las categorías',
    );
    cargandoCategorias = false;
    notifyListeners();
  }
}
