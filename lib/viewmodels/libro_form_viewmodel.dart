import 'dart:typed_data';

import '../core/errors.dart';
import '../models/libro.dart';
import '../models/material.dart';
import '../services/libro_service.dart';
import '../services/material_service.dart';
import 'base_viewmodel.dart';

export 'base_viewmodel.dart' show UiState;

enum OrigenContenido { pdf, texto }

/// Formulario del docente para registrar un libro (`libro` + `autor_libro`)
/// con grado, tipo de texto y categoría, subiendo un PDF o pegando texto.
class LibroFormViewModel extends BaseViewModel {
  final LibroService _libroService;
  final MaterialService _materialService;

  LibroFormViewModel({LibroService? libroService, MaterialService? materialService})
      : _libroService = libroService ?? LibroService(),
        _materialService = materialService ?? MaterialService();

  /// Igual que el backend: el texto pegado debe tener al menos esto.
  static const minCaracteresTexto = 50;

  /// Igual que el backend: tamaño máximo del PDF.
  static const maxBytesPdf = 25 * 1024 * 1024;

  List<Grado> grados = [];
  List<TipoTexto> tiposTexto = [];
  List<Categoria> categorias = [];

  int? idGrado;
  int? idTipoTexto;
  int? idCategoria;
  OrigenContenido origen = OrigenContenido.texto;

  Uint8List? pdf;
  String? nombrePdf;

  bool cargandoCategorias = false;
  bool guardando = false;
  LibroCreado? creado;

  bool get catalogosListos => grados.isNotEmpty && tiposTexto.isNotEmpty;

  Future<void> cargar() async {
    await ejecutar(
      () async {
        final resultados = await Future.wait([
          _materialService.grados(),
          _materialService.tiposTexto(),
        ]);
        grados = resultados[0] as List<Grado>;
        tiposTexto = resultados[1] as List<TipoTexto>;
      },
      errorGenerico: 'No se pudieron cargar los grados y tipos de texto',
    );
  }

  void elegirGrado(int? id) {
    idGrado = id;
    notifyListeners();
  }

  void elegirCategoria(int? id) {
    idCategoria = id;
    notifyListeners();
  }

  /// Al cambiar el tipo de texto se cargan solo sus categorías.
  Future<void> elegirTipoTexto(int? id) async {
    if (id == idTipoTexto) return;
    idTipoTexto = id;
    idCategoria = null;
    categorias = [];
    if (id == null) {
      notifyListeners();
      return;
    }
    cargandoCategorias = true;
    notifyListeners();
    try {
      final lista = await _materialService.categoriasDeTipoTexto(id);
      if (idTipoTexto == id) categorias = lista;
    } on ApiException catch (e) {
      errorMessage = e.message;
    } catch (_) {
      errorMessage = 'No se pudieron cargar las categorías';
    } finally {
      cargandoCategorias = false;
      notifyListeners();
    }
  }

  void elegirOrigen(OrigenContenido valor) {
    origen = valor;
    notifyListeners();
  }

  /// Guarda el PDF elegido. Devuelve el error si no sirve (o null si sí).
  String? fijarPdf(Uint8List bytes, String nombre) {
    if (!nombre.toLowerCase().endsWith('.pdf')) return 'Elige un archivo PDF';
    if (bytes.length > maxBytesPdf) return 'El PDF no puede pasar de 25 MB';
    pdf = bytes;
    nombrePdf = nombre;
    notifyListeners();
    return null;
  }

  void quitarPdf() {
    pdf = null;
    nombrePdf = null;
    notifyListeners();
  }

  /// Valida y envía el libro. Devuelve true si quedó registrado.
  Future<bool> guardar({
    required String titulo,
    required String descripcion,
    required String autorNombres,
    required String autorApellidos,
    String? fechaPublicacion,
    required String texto,
  }) async {
    creado = null;
    final error = _validar(titulo: titulo, autorNombres: autorNombres, texto: texto);
    if (error != null) {
      errorMessage = error;
      notifyListeners();
      return false;
    }
    guardando = true;
    errorMessage = null;
    notifyListeners();
    try {
      creado = await _libroService.crear(
        titulo: titulo.trim(),
        descripcion: descripcion.trim(),
        idGrado: idGrado!,
        idTipoTexto: idTipoTexto!,
        idCategoria: idCategoria!,
        autorNombres: autorNombres.trim(),
        autorApellidos: autorApellidos.trim(),
        fechaPublicacion: fechaPublicacion,
        texto: origen == OrigenContenido.texto ? texto.trim() : null,
        pdf: origen == OrigenContenido.pdf ? pdf : null,
        nombrePdf: nombrePdf,
      );
      return true;
    } on ApiException catch (e) {
      errorMessage = e.message;
    } catch (_) {
      errorMessage = 'No se pudo registrar el libro';
    } finally {
      guardando = false;
      notifyListeners();
    }
    return false;
  }

  String? _validar({
    required String titulo,
    required String autorNombres,
    required String texto,
  }) {
    if (titulo.trim().isEmpty) return 'Escribe el título del libro';
    if (autorNombres.trim().isEmpty) return 'Escribe el nombre del autor';
    if (idGrado == null) return 'Elige el grado';
    if (idTipoTexto == null) return 'Elige el tipo de texto';
    if (idCategoria == null) return 'Elige la categoría';
    if (origen == OrigenContenido.pdf && pdf == null) return 'Sube el PDF del libro';
    if (origen == OrigenContenido.texto &&
        texto.trim().length < minCaracteresTexto) {
      return 'El texto debe tener al menos $minCaracteresTexto caracteres';
    }
    return null;
  }
}
