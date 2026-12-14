import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../models/cuestionario.dart';
import '../../viewmodels/cuestionario_viewmodel.dart';
import '../../viewmodels/saldo_viewmodel.dart';
import '../widgets/comunes.dart';

/// Cuestionario al terminar un libro (HUE06): 5 copas la primera vez que se
/// completa (HUE08).
class CuestionarioScreen extends StatefulWidget {
  const CuestionarioScreen({super.key, required this.idLibro});

  final int idLibro;

  @override
  State<CuestionarioScreen> createState() => _CuestionarioScreenState();
}

class _CuestionarioScreenState extends State<CuestionarioScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CuestionarioViewModel>().cargar(widget.idLibro);
    });
  }

  Future<void> _enviar(CuestionarioViewModel vm) async {
    final exito = await vm.enviar();
    if (!mounted) return;
    if (exito) {
      context.read<SaldoViewModel>().fijar(vm.resultado?.copasTotales);
    } else {
      mostrarAviso(context, mensajeAmable(vm.errorMessage), tipo: TipoAviso.error);
      vm.limpiarError();
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CuestionarioViewModel>();

    Widget cuerpo;
    if (vm.resultado != null) {
      cuerpo = _resultado(vm.resultado!);
    } else if (vm.cuestionario == null && vm.uiState == UiState.error) {
      cuerpo = EstadoMensaje(
        icono: Icons.quiz,
        mensaje: mensajeAmable(vm.errorMessage),
        textoBoton: 'Volver',
        alPulsar: () => Navigator.pop(context),
      );
    } else if (vm.cuestionario == null) {
      cuerpo = const EstadoCarga(texto: 'Preparando tus preguntas…');
    } else if (vm.preguntas.isEmpty) {
      cuerpo = EstadoMensaje(
        icono: Icons.quiz,
        mensaje: 'Este libro no tiene preguntas',
        textoBoton: 'Volver',
        alPulsar: () => Navigator.pop(context),
      );
    } else {
      cuerpo = _pregunta(vm);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cuestionario'),
        actions: const [ContadorCopas()],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: cuerpo,
          ),
        ),
      ),
    );
  }

  Widget _pregunta(CuestionarioViewModel vm) {
    final pregunta = vm.preguntaActual!;
    final elegida = vm.opcionElegida(pregunta);

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (vm.cuestionario!.yaCompletado)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline,
                          color: ColoresBooki.textoSecundario),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Ya ganaste las copas de este cuestionario. '
                          'Puedes practicar otra vez',
                          style: TextStyle(fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),
              Text(
                vm.textoProgreso,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (vm.indice + 1) / vm.preguntas.length,
                  minHeight: 8,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                pregunta.enunciado,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              for (final opcion in pregunta.opciones)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _TarjetaOpcion(
                    opcion: opcion,
                    elegida: elegida == opcion.idOpcion,
                    alPulsar: vm.enviando ? null : () => vm.elegir(pregunta, opcion),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.chevron_left),
                  label: const Text('Anterior'),
                  onPressed: vm.indice == 0 || vm.enviando ? null : vm.anterior,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: vm.esUltima
                    ? FilledButton.icon(
                        icon: vm.enviando
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.check),
                        label: const Text('Terminar'),
                        onPressed: (!vm.todasRespondidas || vm.enviando)
                            ? null
                            : () => _enviar(vm),
                      )
                    : FilledButton.icon(
                        icon: const Icon(Icons.chevron_right),
                        label: const Text('Siguiente'),
                        onPressed: elegida == null ? null : vm.siguiente,
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _resultado(CuestionarioResultado resultado) {
    final ganoCopas = resultado.copasGanadas > 0;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 16),
        Icon(
          ganoCopas ? Icons.emoji_events : Icons.check_circle,
          size: 96,
          color: ganoCopas ? ColoresBooki.recompensa : ColoresBooki.exito,
        ),
        const SizedBox(height: 16),
        Semantics(
          liveRegion: true,
          child: Text(
            ganoCopas ? '¡Muy bien! +${resultado.copasGanadas} copas' : '¡Muy bien!',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Acertaste ${resultado.aciertos} de ${resultado.total} preguntas\n'
          'Nota: ${resultado.nota.toStringAsFixed(2)} / 20 · Nivel ${resultado.nivel}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18),
        ),
        const SizedBox(height: 8),
        Text(
          ganoCopas
              ? 'Terminaste el libro. Ahora tienes ${resultado.copasTotales} copas'
              : 'Las copas de este cuestionario ya eran tuyas',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            color: ColoresBooki.textoSecundario,
          ),
        ),
        const SizedBox(height: 32),
        Center(
          child: SizedBox(
            width: 320,
            child: FilledButton.icon(
              icon: const Icon(Icons.arrow_back),
              label: const Text('Volver'),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ),
      ],
    );
  }
}

class _TarjetaOpcion extends StatelessWidget {
  const _TarjetaOpcion({
    required this.opcion,
    required this.elegida,
    required this.alPulsar,
  });

  final Opcion opcion;
  final bool elegida;
  final VoidCallback? alPulsar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: elegida,
      child: Material(
        color: elegida
            ? ColoresBooki.primario.withValues(alpha: 0.12)
            : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: elegida ? ColoresBooki.primario : Colors.black12,
            width: elegida ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: alPulsar,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Icon(
                  elegida
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: elegida
                      ? ColoresBooki.primario
                      : ColoresBooki.textoSecundario,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(opcion.texto, style: const TextStyle(fontSize: 18)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
