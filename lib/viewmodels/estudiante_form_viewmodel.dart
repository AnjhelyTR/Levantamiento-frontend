import '../models/estudiante.dart';
import '../services/estudiante_service.dart';
import 'base_viewmodel.dart';

export 'base_viewmodel.dart' show UiState;

/// Alta y edición de un estudiante por el docente.
class EstudianteFormViewModel extends BaseViewModel {
  final EstudianteService _service;

  EstudianteFormViewModel({EstudianteService? service})
      : _service = service ?? EstudianteService();

  Estudiante? estudiante;
  bool get esEdicion => estudiante != null;

  static bool dniValido(String dni) => RegExp(r'^\d{8}$').hasMatch(dni);

  static bool claveValida(String clave) => RegExp(r'^\d{8}$').hasMatch(clave);

  Future<void> cargar(int id) async {
    await ejecutar(
      () async => estudiante = await _service.fetchById(id),
      errorGenerico: 'No se pudo cargar el estudiante',
    );
  }

  /// En edición, una [clave] vacía significa "no cambiarla".
  Future<bool> guardar({
    required String dni,
    required String nombres,
    required String apellidos,
    String? fechaNacimiento,
    required String clave,
    required int idGrado,
    String? estado,
  }) async {
    if (!dniValido(dni)) {
      fallar('El DNI debe tener 8 dígitos');
      return false;
    }
    if (nombres.trim().isEmpty || apellidos.trim().isEmpty) {
      fallar('Nombres y apellidos son obligatorios');
      return false;
    }
    final cambiaClave = !esEdicion || clave.isNotEmpty;
    if (cambiaClave && !claveValida(clave)) {
      fallar('La clave debe tener 8 dígitos');
      return false;
    }

    return ejecutar(
      () async {
        final actual = estudiante;
        estudiante = actual != null
            ? await _service.update(
                actual.idEstudiante,
                nombres: nombres.trim(),
                apellidos: apellidos.trim(),
                fechaNacimiento: fechaNacimiento,
                clave: clave.isEmpty ? null : clave,
                idGrado: idGrado,
                estado: estado,
              )
            : await _service.create(
                dni: dni,
                nombres: nombres.trim(),
                apellidos: apellidos.trim(),
                fechaNacimiento: fechaNacimiento,
                clave: clave,
                idGrado: idGrado,
              );
      },
      errorGenerico: 'No se pudo guardar',
    );
  }
}
