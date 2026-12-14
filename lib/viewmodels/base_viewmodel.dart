import 'package:flutter/foundation.dart';

import '../core/errors.dart';
import '../core/ui_state.dart';

export '../core/ui_state.dart';

/// Base de los ViewModels: estado de pantalla, mensaje de error y un envoltorio
/// para las llamadas al servicio (loading → success | error).
abstract class BaseViewModel extends ChangeNotifier {
  UiState uiState = UiState.idle;
  String? errorMessage;

  bool get cargando => uiState == UiState.loading;

  /// Ejecuta [accion] avisando `loading` y luego `success` o `error`.
  /// Devuelve `true` si terminó bien.
  @protected
  Future<bool> ejecutar(
    Future<void> Function() accion, {
    String errorGenerico = 'Ocurrió un error inesperado',
  }) async {
    uiState = UiState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      await accion();
      uiState = UiState.success;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      errorMessage = e.message;
    } catch (_) {
      errorMessage = errorGenerico;
    }
    uiState = UiState.error;
    notifyListeners();
    return false;
  }

  /// Error de validación local (sin llamar al servidor).
  @protected
  void fallar(String mensaje) {
    errorMessage = mensaje;
    uiState = UiState.error;
    notifyListeners();
  }

  void limpiarError() {
    if (errorMessage != null) {
      errorMessage = null;
      notifyListeners();
    }
  }
}
