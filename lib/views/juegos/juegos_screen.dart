import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../juegos/catalogo_juegos.dart';
import '../../models/juego.dart';
import '../../viewmodels/juegos_viewmodel.dart';
import '../../viewmodels/saldo_viewmodel.dart';
import '../widgets/comunes.dart';
import 'partida_screen.dart';

/// Lista de juegos con su costo en copas (HUE11). Tocar un juego solo
/// revisa el saldo y abre el minijuego 2D; la partida se cobra al terminarla
/// dentro del juego, con o sin conexión (HUE10).
class JuegosScreen extends StatefulWidget {
  const JuegosScreen({super.key});

  @override
  State<JuegosScreen> createState() => _JuegosScreenState();
}

class _JuegosScreenState extends State<JuegosScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargar());
  }

  Future<void> _cargar() async {
    if (!mounted) return;
    final saldo = context.read<SaldoViewModel>();
    final vm = context.read<JuegosViewModel>();
    await saldo.refrescar();
    await vm.cargar(copasActuales: saldo.copas);
    saldo.fijar(vm.copas);
  }

  Future<void> _jugar(JuegosViewModel vm, Juego juego) async {
    final minijuego = minijuegoDe(juego.idJuego);
    if (minijuego == null) {
      mostrarAviso(context, 'Este juego todavía no está disponible');
      return;
    }
    if (!vm.validarInicio(juego)) {
      mostrarAviso(context, mensajeAmable(vm.errorMessage), tipo: TipoAviso.error);
      return;
    }
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        icon: Icon(minijuego.icono, size: 36, color: ColoresBooki.primario),
        title: Text('Jugar ${juego.nombre}'),
        content: Text(
          '${minijuego.descripcion}.\n\nAl terminar la partida se descontarán '
          '${juego.costoCopas} copas.',
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogo, false),
            child: const Text('Ahora no'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogo, true),
            child: const Text('¡A jugar!'),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;

    // El minijuego comparte este ViewModel: al terminar cobra la partida y
    // la lista y el saldo quedan al día al volver.
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ChangeNotifierProvider<JuegosViewModel>.value(
          value: vm,
          child: PartidaScreen(juego: juego, minijuego: minijuego),
        ),
      ),
    );
    if (!mounted) return;
    context.read<SaldoViewModel>().fijar(vm.copas);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<JuegosViewModel>();

    Widget cuerpo;
    if (vm.juegos.isEmpty && vm.uiState == UiState.error) {
      cuerpo = EstadoMensaje.error(
        mensaje: 'No pudimos cargar los juegos. ${mensajeAmable(vm.errorMessage)}',
        alReintentar: _cargar,
      );
    } else if (vm.sinJuegos) {
      cuerpo = const EstadoMensaje(
        icono: Icons.sports_esports,
        mensaje: 'Todavía no hay juegos. ¡Vuelve pronto!',
      );
    } else if (vm.juegos.isEmpty) {
      cuerpo = const EstadoCarga(texto: 'Buscando juegos…');
    } else {
      cuerpo = RefreshIndicator(
        onRefresh: _cargar,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (vm.partidasPendientes > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    const Icon(Icons.wifi_off,
                        color: ColoresBooki.textoSecundario),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Tienes ${vm.partidasPendientes} partidas por cobrar '
                        'cuando vuelva el internet',
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ],
                ),
              ),
            for (final juego in vm.juegos) ...[
              _TarjetaJuego(
                juego: juego,
                minijuego: minijuegoDe(juego.idJuego),
                puedeJugar: vm.puedeJugar(juego),
                aviso: vm.avisoSaldo(juego),
                alJugar: () => _jugar(vm, juego),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Juegos'),
        actions: const [ContadorCopas()],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: cuerpo,
          ),
        ),
      ),
    );
  }
}

class _TarjetaJuego extends StatelessWidget {
  const _TarjetaJuego({
    required this.juego,
    required this.minijuego,
    required this.puedeJugar,
    required this.aviso,
    required this.alJugar,
  });

  final Juego juego;
  final MinijuegoInfo? minijuego;
  final bool puedeJugar;
  final String? aviso;
  final VoidCallback alJugar;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(minijuego?.icono ?? Icons.sports_esports,
                    size: 32, color: ColoresBooki.primario),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    juego.nombre,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Semantics(
                  label: 'Cuesta ${juego.costoCopas} copas por partida',
                  child: ExcludeSemantics(
                    child: Row(
                      children: [
                        const Icon(Icons.emoji_events,
                            color: ColoresBooki.recompensa),
                        const SizedBox(width: 4),
                        Text(
                          '${juego.costoCopas}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (minijuego != null) ...[
              const SizedBox(height: 4),
              Text(minijuego!.descripcion, style: const TextStyle(fontSize: 15)),
            ],
            const SizedBox(height: 4),
            Text(
              '${juego.costoCopas} copas por partida'
              '${juego.vecesJugadas > 0 ? ' · Jugaste ${juego.vecesJugadas} veces' : ''}',
              style: const TextStyle(
                fontSize: 14,
                color: ColoresBooki.textoSecundario,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(Icons.play_arrow),
              label: Text(minijuego == null ? 'Próximamente' : 'Jugar'),
              onPressed: (puedeJugar && minijuego != null) ? alJugar : null,
            ),
            if (aviso != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline,
                        size: 20, color: ColoresBooki.alerta),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '$aviso para jugar este juego',
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
