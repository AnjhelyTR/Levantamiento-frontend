import '../core/errors.dart';
import '../models/docente.dart';
import '../services/docente_service.dart';
import 'base_viewmodel.dart';

export 'base_viewmodel.dart' show UiState;

/// Lista de docentes (gestión de cuentas).
class DocentesViewModel extends BaseViewModel {
  final DocenteService _service;

  DocentesViewModel({DocenteService? service})
      : _service = service ?? DocenteService();

  List<Docente> items = [];
  String? mensajeExito;

  Future<void> load() async {
    final exito = await ejecutar(
      () async => items = await _service.fetchAll(),
      errorGenerico: 'No se pudo cargar la lista',
    );
    if (!exito) items = [];
  }

  /// Borra tu cuenta. El servidor responde 404 si no es la tuya y 409 si
  /// todavía tiene estudiantes asignados; el motivo queda en [errorMessage].
  Future<bool> eliminar(Docente docente) async {
    mensajeExito = null;
    try {
      await _service.delete(docente.idDocente);
      items = items.where((d) => d.idDocente != docente.idDocente).toList();
      mensajeExito = '${docente.nombreCompleto} fue eliminado';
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
