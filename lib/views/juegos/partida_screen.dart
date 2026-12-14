import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../juegos/catalogo_juegos.dart';
import '../../juegos/juego_booki.dart';
import '../../models/juego.dart';
import '../../viewmodels/juegos_viewmodel.dart';
import '../../viewmodels/saldo_viewmodel.dart';
import '../widgets/comunes.dart';

/// Pantalla jugable de un minijuego 2D (Flame). La partida se cobra solo
/// cuando el juego termina; si el estudiante sale antes, no se cobra (HUE10).
class PartidaScreen extends StatefulWidget {
  const PartidaScreen({super.key, required this.juego, required this.minijuego});

  final Juego juego;
  final MinijuegoInfo minijuego;

  @override
  State<PartidaScreen> createState() => _PartidaScreenState();
}

enum _Fase { jugando, cobrando, cobrada, error }

class _PartidaScreenState extends State<PartidaScreen> {
  late JuegoBooki _juego;
  ResultadoJuego? _resultado;
  _Fase _fase = _Fase.jugando;
  int _partida = 0;

  @override
  void initState() {
    super.initState();
    _juego = widget.minijuego.crear(_alTerminar);
  }

  /// Lo llama el juego 2D al terminar: recién aquí se cobra la partida.
  Future<void> _alTerminar(ResultadoJuego resultado) async {
    if (!mounted) return;
    setState(() {
      _resultado = resultado;
      _fase = _Fase.cobrando;
    });
    final vm = context.read<JuegosViewModel>();
    final saldo = context.read<SaldoViewModel>();
    final exito = await vm.cobrarPartida(widget.juego);
    if (!mounted) return;
    saldo.fijar(vm.copas);
    setState(() => _fase = exito ? _Fase.cobrada : _Fase.error);
  }

  void _jugarOtraVez() {
    final vm = context.read<JuegosViewModel>();
    if (!vm.validarInicio(widget.juego)) {
      mostrarAviso(context, mensajeAmable(vm.errorMessage), tipo: TipoAviso.error);
      return;
    }
    setState(() {
      _resultado = null;
      _fase = _Fase.jugando;
      _partida++;
      _juego = widget.minijuego.crear(_alTerminar);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.juego.nombre),
        actions: const [ContadorCopas()],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Column(
                    children: [
                      Expanded(
                        child: GameWidget(
                          key: ValueKey(_partida),
                          game: _juego,
                          autofocus: true,
                        ),
                      ),
                      // Fuera del área del juego para no tapar la canasta
                      // ni al personaje.
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                        child: Text(
                          'Al terminar se descontarán ${widget.juego.costoCopas} copas. '
                          'Si sales antes, no se cobra.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: ColoresBooki.textoSecundario,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_resultado != null) _tarjetaResultado(_resultado!),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tarjetaResultado(ResultadoJuego resultado) {
    final vm = context.watch<JuegosViewModel>();
    final String detalle = switch (_fase) {
      _Fase.cobrando => 'Registrando tu partida…',
      _Fase.cobrada => vm.mensajeExito ?? 'Partida registrada',
      _Fase.error => mensajeAmable(vm.errorMessage),
      _Fase.jugando => '',
    };

    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black38,
        child: Center(
          child: Card(
            margin: const EdgeInsets.all(24),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    resultado.gano ? Icons.emoji_events : Icons.sentiment_satisfied,
                    size: 56,
                    color: resultado.gano
                        ? ColoresBooki.recompensa
                        : ColoresBooki.primario,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    resultado.mensaje,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${resultado.puntos} puntos',
                    style: const TextStyle(fontSize: 18),
                  ),
                  const SizedBox(height: 12),
                  if (_fase == _Fase.cobrando)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: CircularProgressIndicator(),
                    ),
                  Text(
                    detalle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      color: _fase == _Fase.error
                          ? ColoresBooki.alerta
                          : ColoresBooki.textoSecundario,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      OutlinedButton(
                        onPressed: _fase == _Fase.cobrando
                            ? null
                            : () => Navigator.pop(context),
                        child: const Text('Volver a juegos'),
                      ),
                      if (_fase == _Fase.cobrada)
                        FilledButton.icon(
                          icon: const Icon(Icons.replay),
                          label: Text('Jugar otra vez (${widget.juego.costoCopas})'),
                          onPressed: _jugarOtraVez,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
