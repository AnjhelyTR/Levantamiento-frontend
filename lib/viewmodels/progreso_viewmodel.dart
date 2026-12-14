import '../models/estudiante.dart';
import '../models/progreso.dart';
import '../services/estudiante_service.dart';
import 'base_viewmodel.dart';

export 'base_viewmodel.dart' show UiState;

/// Progreso del estudiante: perfil y cupo (HUE13), copas (HUE09),
/// estadísticas (HUE12) e historial que se conserva al eliminar libros
/// (HUE07/18).
class ProgresoViewModel extends BaseViewModel {
  final EstudianteService _service;

  ProgresoViewModel({EstudianteService? service})
      : _service = service ?? EstudianteService();

  Perfil? perfil;
  CopaSaldo? copa;
  Estadistica? estadistica;
  Historial? historial;

  int get cantidadCopas =>
      copa?.cantidadCopas ?? perfil?.estudiante.cantidadCopas ?? 0;

  String get textoCupo => perfil?.textoCupo ?? '';

  bool get tieneDatos => copa != null && estadistica != null && historial != null;

  /// Carga copas, estadísticas e historial de una vez.
  Future<void> cargarTodo() => ejecutar(
        () async {
          copa = await _service.copa();
          estadistica = await _service.estadistica();
          historial = await _service.historial();
        },
        errorGenerico: 'No pudimos cargar tu progreso',
      );

  Future<void> cargarPerfil() => ejecutar(
        () async => perfil = await _service.perfil(),
        errorGenerico: 'No se pudo cargar tu perfil',
      );
}
