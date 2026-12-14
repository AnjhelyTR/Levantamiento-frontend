import 'package:flutter/foundation.dart';

import '../core/constantes.dart';
import '../core/errors.dart';
import '../models/libro.dart';
import '../models/material.dart';
import '../services/almacen_local_service.dart';
import '../services/estudiante_libro_service.dart';
import '../services/libro_service.dart';
import '../services/material_service.dart';
import 'base_viewmodel.dart';

export 'base_viewmodel.dart' show UiState;

/// Catálogo por categoría y edad (HUE02/03) y descarga con cupo de 10
/// (HUE13/14/16/17/19). Descargar requiere internet (HUE17).
class BibliotecaViewModel extends BaseViewModel {
  final LibroService _libroService;
  final EstudianteLibroService _estudianteLibroService;
  final MaterialService _materialService;
  final AlmacenLocalService _almacen;

  BibliotecaViewModel({
    LibroService? libroService,
    EstudianteLibroService? estudianteLibroService,
    MaterialService? materialService,
    AlmacenLocalService? almacen,
  })  : _libroService = libroService ?? LibroService(),
        _estudianteLibroService =
            estudianteLibroService ?? EstudianteLibroService(),
        _materialService = materialService ?? MaterialService(),
        _almacen = almacen ?? AlmacenLocalService();

  static const textoNecesitaInternet = 'Necesitas internet';

  List<Libro> libros = [];
  List<Categoria> categorias = [];
  int descargasActivas = 0;
  int limiteDescargas = limiteDescargasPorDefecto;

  /// `true` si la última carga del catálogo falló por falta de conexión.
  bool sinConexion = false;

  int? idCategoria;
  int? edad;
  String buscar = '';

  /// Opción "Descargar libros" (true) / "No descargar libros" (false).
  bool descargarLibros = true;
  String? mensajeExito;

  /// Indicador tipo "7 de 10".
  String get textoCupo => '$descargasActivas de $limiteDescargas';

  bool get cupoLleno => descargasActivas >= limiteDescargas;

  bool get sinResultados => uiState == UiState.success && libros.isEmpty;

  /// El botón Descargar solo se activa con la opción encendida, cupo libre y
  /// el libro aún sin descargar.
  bool puedeDescargar(Libro libro) =>
      descargarLibros && !sinConexion && !cupoLleno && !libro.descargado;

  /// Motivo por el que no se puede descargar, para mostrarlo junto al botón.
  String? motivoBloqueo(Libro libro) {
    if (libro.descargado) return 'Ya tienes este libro descargado';
    if (sinConexion) return textoNecesitaInternet;
    if (!descargarLibros) return 'Tienes elegido "No descargar libros"';
    if (cupoLleno) {
      return 'Ya tienes $limiteDescargas libros. Elimina uno para descargar otro';
    }
    return null;
  }

  Future<void> cargar() async {
    descargarLibros = await _almacen.leerDescargarLibros();
    await ejecutar(
      () async {
        try {
          final catalogo = await _libroService.catalogo(
            idCategoria: idCategoria,
            edad: edad,
            buscar: buscar,
            // HUE17: el catálogo solo ofrece lo que aún no se tiene; lo
            // descargado se ve en "Mis libros".
            soloNoDescargados: true,
          );
          libros = catalogo.libros;
          descargasActivas = catalogo.descargasActivas;
          limiteDescargas = catalogo.limiteDescargas;
          if (categorias.isEmpty) {
            categorias = await _materialService.categorias();
          }
          sinConexion = false;
        } on ApiException catch (e) {
          // statusCode 0 = no hubo respuesta del servidor (sin internet).
          sinConexion = e.statusCode == 0;
          rethrow;
        }
      },
      errorGenerico: 'No se pudo cargar la biblioteca',
    );
  }

  Future<void> filtrar({int? idCategoria, int? edad, String? buscar}) {
    this.idCategoria = idCategoria;
    this.edad = edad;
    this.buscar = buscar ?? '';
    return cargar();
  }

  Future<void> cambiarDescargarLibros(bool valor) async {
    descargarLibros = valor;
    await _almacen.guardarDescargarLibros(valor);
    notifyListeners();
  }

  /// Descarga el libro y guarda su contenido en el dispositivo (HUE04/17).
  Future<bool> descargar(Libro libro) async {
    mensajeExito = null;
    final motivo = motivoBloqueo(libro);
    if (motivo != null) {
      errorMessage = motivo;
      notifyListeners();
      return false;
    }
    try {
      await _libroService.descargar(libro.idLibro);
    } on ApiException catch (e) {
      if (e.statusCode == 0) {
        sinConexion = true;
        errorMessage = textoNecesitaInternet;
      } else if (e.statusCode == 409) {
        // El cupo o el estado del libro cambiaron: se refresca el contador y
        // se conserva el aviso del servidor (cargar() limpia errorMessage).
        await cargar();
        errorMessage = e.message;
      } else {
        errorMessage = e.message;
      }
      notifyListeners();
      return false;
    } catch (_) {
      errorMessage = 'No se pudo descargar el libro';
      notifyListeners();
      return false;
    }

    // El servidor ya contó la descarga: si no se puede guardar el contenido en
    // el dispositivo, se revierte para no gastar un cupo sin tener el libro.
    // De un libro PDF solo se guardan sus datos: el PDF se lee en línea.
    final LibroContenido contenido;
    try {
      contenido = await _libroService.contenido(libro.idLibro);
      await _almacen.guardarContenido(contenido);
    } catch (_) {
      await _revertirDescarga(libro);
      return false;
    }

    mensajeExito = contenido.esPdf
        ? '"${libro.titulo}" ya está en tus libros (se lee con internet)'
        : '"${libro.titulo}" ya está en tu dispositivo';
    await cargar();
    return true;
  }

  /// Quita en el servidor una descarga cuyo contenido no llegó al dispositivo.
  Future<void> _revertirDescarga(Libro libro) async {
    try {
      await _estudianteLibroService.eliminar(libro.idLibro);
      errorMessage = 'No se pudo guardar el libro. Intenta de nuevo';
    } catch (e) {
      debugPrint(
        '[BibliotecaViewModel] INCONSISTENCIA: el libro ${libro.idLibro} '
        '("${libro.titulo}") quedó contado como descargado en el servidor '
        'pero sin contenido local, y el rollback falló: $e',
      );
      errorMessage =
          'No se pudo guardar "${libro.titulo}" y tampoco liberar su cupo. '
          'Ve a Mis libros y quítalo para recuperar el espacio';
    }
    // Refleja el estado real del servidor (cupo y etiqueta "En tu dispositivo").
    final mensaje = errorMessage;
    await cargar();
    errorMessage = mensaje;
    notifyListeners();
  }
}
