import '../core/errors.dart';
import '../models/estudiante.dart';
import '../services/estudiante_service.dart';
import 'base_viewmodel.dart';

export 'base_viewmodel.dart' show UiState;

/// Lista de estudiantes que gestiona el docente.
class EstudiantesViewModel extends BaseViewModel {
  final EstudianteService _service;

  EstudiantesViewModel({EstudianteService? service})
      : _service = service ?? EstudianteService();

  List<Estudiante> items = [];
  String? mensajeExito;

  Future<void> load() async {
    final exito = await ejecutar(
      () async => items = await _service.fetchAll(estado: 'AC'),
      errorGenerico: 'No se pudo cargar la lista',
    );
    if (!exito) items = [];
  }

  bool vinculando = false;

  /// null si el DNI es válido (exactamente 8 dígitos); si no, el mensaje.
  static String? validarDni(String? valor) {
    final dni = (valor ?? '').trim();
    if (dni.length != 8 || int.tryParse(dni) == null) {
      return 'El DNI debe tener 8 dígitos';
    }
    return null;
  }

  /// Agrega a la lista un estudiante ya registrado, buscándolo por DNI.
  Future<bool> vincular(String dni) async {
    mensajeExito = null;
    errorMessage = validarDni(dni);
    if (errorMessage != null) {
      notifyListeners();
      return false;
    }
    vinculando = true;
    notifyListeners();
    try {
      final estudiante = await _service.vincular(dni.trim());
      items = [...items, estudiante]
        ..sort((a, b) => '${a.apellidos} ${a.nombres}'
            .compareTo('${b.apellidos} ${b.nombres}'));
      mensajeExito = '${estudiante.nombreCompleto} ahora está en tu lista';
      return true;
    } on ApiException catch (e) {
      errorMessage = e.message;
    } catch (_) {
      errorMessage = 'No se pudo vincular al estudiante';
    } finally {
      vinculando = false;
      notifyListeners();
    }
    return false;
  }

  Future<bool> eliminar(Estudiante estudiante) async {
    mensajeExito = null;
    try {
      await _service.delete(estudiante.idEstudiante);
      items = items
          .where((e) => e.idEstudiante != estudiante.idEstudiante)
          .toList();
      mensajeExito = '${estudiante.nombreCompleto} quedó inactivo';
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      errorMessage = e.message;
    } catch (_) {
      errorMessage = 'No se pudo eliminar';
    }
    notifyListeners();
    return false;
  }
}
