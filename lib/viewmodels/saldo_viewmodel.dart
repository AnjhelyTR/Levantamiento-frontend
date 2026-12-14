import 'package:flutter/foundation.dart';

import '../services/estudiante_service.dart';

/// Copas del estudiante visibles en toda la app (contador de la AppBar).
///
/// Se refresca desde el perfil y se actualiza al instante con el saldo que
/// devuelve el servidor al leer, responder un cuestionario o jugar.
class SaldoViewModel extends ChangeNotifier {
  final EstudianteService _service;

  SaldoViewModel({EstudianteService? service})
      : _service = service ?? EstudianteService();

  int? copas;

  Future<void> refrescar() async {
    try {
      copas = (await _service.perfil()).estudiante.cantidadCopas;
      notifyListeners();
    } catch (_) {
      // Sin conexión: se conserva el último saldo conocido.
    }
  }

  void fijar(int? valor) {
    if (valor == null || valor == copas) return;
    copas = valor;
    notifyListeners();
  }

  void limpiar() {
    copas = null;
    notifyListeners();
  }
}
