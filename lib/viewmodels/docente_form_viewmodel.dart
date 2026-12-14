import '../models/docente.dart';
import '../models/institucion.dart';
import '../services/docente_service.dart';
import '../services/institucion_service.dart';
import 'auth_viewmodel.dart';
import 'base_viewmodel.dart';

export 'base_viewmodel.dart' show UiState;

/// Alta y edición de un docente.
class DocenteFormViewModel extends BaseViewModel {
  final DocenteService _service;
  final InstitucionService _institucionService;

  DocenteFormViewModel({
    DocenteService? service,
    InstitucionService? institucionService,
  })  : _service = service ?? DocenteService(),
        _institucionService = institucionService ?? InstitucionService();

  Docente? docente;
  List<Institucion> instituciones = [];

  bool get esEdicion => docente != null;

  /// Carga las instituciones y, si se edita, el docente (todo en una sola
  /// fase de `loading`).
  Future<void> iniciar({int? id}) async {
    await ejecutar(
      () async {
        instituciones = await _institucionService.fetchAll(estado: 'AC');
        if (id != null) docente = await _service.fetchById(id);
      },
      errorGenerico: 'No se pudieron cargar los datos',
    );
  }

  /// En edición, una [contrasena] vacía significa "no cambiarla".
  Future<bool> guardar({
    required String nombres,
    required String apellidos,
    required String correo,
    required String contrasena,
    int? idInstitucion,
    String? estado,
  }) async {
    if (nombres.trim().isEmpty || apellidos.trim().isEmpty) {
      fallar('Nombres y apellidos son obligatorios');
      return false;
    }
    if (!AuthViewModel.correoValido(correo.trim())) {
      fallar('El correo debe ser una cuenta de Gmail');
      return false;
    }
    final cambiaContrasena = !esEdicion || contrasena.isNotEmpty;
    if (cambiaContrasena && !AuthViewModel.contrasenaDocenteValida(contrasena)) {
      fallar('La contraseña debe tener al menos 6 caracteres');
      return false;
    }

    return ejecutar(
      () async {
        final actual = docente;
        docente = actual != null
            ? await _service.update(
                actual.idDocente,
                nombres: nombres.trim(),
                apellidos: apellidos.trim(),
                correo: correo.trim(),
                contrasena: contrasena.isEmpty ? null : contrasena,
                estado: estado,
                idInstitucion: idInstitucion,
              )
            : await _service.create(
                nombres: nombres.trim(),
                apellidos: apellidos.trim(),
                correo: correo.trim(),
                contrasena: contrasena,
                idInstitucion: idInstitucion,
              );
      },
      errorGenerico: 'No se pudo guardar',
    );
  }
}
