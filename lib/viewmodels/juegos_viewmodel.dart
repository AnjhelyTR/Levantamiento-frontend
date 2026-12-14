import '../core/errors.dart';
import '../models/juego.dart';
import '../services/almacen_local_service.dart';
import '../services/juego_service.dart';
import 'base_viewmodel.dart';

export 'base_viewmodel.dart' show UiState;

/// Lista de juegos con su costo en copas (HUE11) y partidas que se pagan con
/// copas, con o sin conexión (HUE10).
class JuegosViewModel extends BaseViewModel {
  final JuegoService _service;
  final AlmacenLocalService _almacen;

  JuegosViewModel({JuegoService? service, AlmacenLocalService? almacen})
      : _service = service ?? JuegoService(),
        _almacen = almacen ?? AlmacenLocalService();

  List<Juego> juegos = [];

  /// Saldo conocido en el dispositivo; el servidor es la fuente de verdad.
  int? copas;
  int partidasPendientes = 0;
  String? mensajeExito;

  bool get sinJuegos => uiState == UiState.success && juegos.isEmpty;

  bool puedeJugar(Juego juego) =>
      copas == null ? juego.puedeJugar : copas! >= juego.costoCopas;

  /// "Te faltan X copas" cuando el saldo no alcanza.
  String? avisoSaldo(Juego juego) {
    final saldo = copas;
    if (saldo == null || saldo >= juego.costoCopas) return null;
    return 'Te faltan ${juego.costoCopas - saldo} copas';
  }

  Future<void> cargar({int? copasActuales}) async {
    if (copasActuales != null) copas = copasActuales;
    partidasPendientes = (await _almacen.leerColaPartidas()).length;
    await ejecutar(
      () async => juegos = await _service.listar(),
      errorGenerico: 'No se pudieron cargar los juegos',
    );
    if (uiState == UiState.success) await sincronizarPendientes();
  }

  /// Revisa, ANTES de abrir el juego, que el saldo alcance. No cobra nada.
  bool validarInicio(Juego juego) {
    mensajeExito = null;
    errorMessage = null;
    if (puedeJugar(juego)) return true;
    errorMessage = avisoSaldo(juego) ?? 'No te alcanzan las copas';
    notifyListeners();
    return false;
  }

  /// Cobra la partida al TERMINARLA dentro del juego 2D: registra en
  /// `estudiante_juego` y descuenta `cantidad_copas`. Sin conexión descuenta
  /// el saldo local y deja la partida en cola para cobrarla al reconectar.
  Future<bool> cobrarPartida(Juego juego) async {
    mensajeExito = null;
    errorMessage = null;
    try {
      final partida = await _service.jugar(juego.idJuego);
      copas = partida.copasRestantes;
      _sumarPartida(juego, partida.vecesJugadas);
      mensajeExito = 'Se descontaron ${partida.costoPagado} copas';
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      if (e.statusCode == 0 && copas != null) {
        await _almacen.encolarPartida(juego.idJuego);
        partidasPendientes++;
        copas = copas! - juego.costoCopas;
        _sumarPartida(juego, juego.vecesJugadas + 1);
        mensajeExito = 'Partida guardada sin conexión. Se cobrará al reconectar';
        notifyListeners();
        return true;
      }
      errorMessage = e.message;
    } catch (_) {
      errorMessage = 'No se pudo registrar la partida';
    }
    notifyListeners();
    return false;
  }

  void _sumarPartida(Juego juego, int vecesJugadas) {
    juegos = [
      for (final j in juegos)
        j.idJuego == juego.idJuego
            ? Juego(
                idJuego: j.idJuego,
                nombre: j.nombre,
                costoCopas: j.costoCopas,
                vecesJugadas: vecesJugadas,
                copasGastadas: j.copasGastadas + j.costoCopas,
                fechaUltimaPartida: j.fechaUltimaPartida,
                puedeJugar: j.puedeJugar,
              )
            : j,
    ];
  }

  /// Cobra en el servidor las partidas jugadas sin conexión.
  Future<void> sincronizarPendientes() async {
    final cola = await _almacen.leerColaPartidas();
    if (cola.isEmpty) return;
    final restantes = List<int>.from(cola);
    for (final idJuego in cola) {
      try {
        copas = (await _service.jugar(idJuego)).copasRestantes;
      } on ApiException catch (e) {
        if (e.statusCode == 0) break;
      }
      restantes.remove(idJuego);
    }
    await _almacen.guardarColaPartidas(restantes);
    partidasPendientes = restantes.length;
    notifyListeners();
  }
}
