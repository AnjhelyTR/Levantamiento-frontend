import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../models/progreso.dart';
import '../../viewmodels/progreso_viewmodel.dart';
import '../../viewmodels/saldo_viewmodel.dart';
import '../widgets/comunes.dart';
import '../widgets/indicador_avance.dart';

/// Mi progreso: copas acumuladas (HUE09), libros terminados y páginas leídas
/// (HUE12) e historial, que se conserva aunque se quiten libros (HUE07/18).
class ProgresoScreen extends StatefulWidget {
  const ProgresoScreen({super.key});

  @override
  State<ProgresoScreen> createState() => _ProgresoScreenState();
}

class _ProgresoScreenState extends State<ProgresoScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargar());
  }

  Future<void> _cargar() async {
    if (!mounted) return;
    final vm = context.read<ProgresoViewModel>();
    final saldo = context.read<SaldoViewModel>();
    await vm.cargarTodo();
    saldo.fijar(vm.copa?.cantidadCopas);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProgresoViewModel>();

    Widget cuerpo;
    if (!vm.tieneDatos && vm.uiState == UiState.error) {
      cuerpo = EstadoMensaje.error(
        mensaje:
            'No pudimos cargar tu progreso. ${mensajeAmable(vm.errorMessage)}',
        alReintentar: _cargar,
      );
    } else if (!vm.tieneDatos) {
      cuerpo = const EstadoCarga(texto: 'Contando tus copas…');
    } else {
      final copa = vm.copa!;
      final estadistica = vm.estadistica!;
      final historial = vm.historial!;
      cuerpo = RefreshIndicator(
        onRefresh: _cargar,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _TarjetaCopas(copa: copa),
            const SizedBox(height: 16),
            const _Titulo('Tu lectura'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: IndicadorAvance(
                  porcentaje: estadistica.porcentajeAvance,
                  detalle: estadistica.paginasTotales == 0
                      ? 'Inicia un libro para comenzar tu avance'
                      : '${estadistica.paginasLeidas} de ${estadistica.paginasTotales} páginas de tus libros iniciados. '
                            'Cada página cuenta tras 2 minutos de lectura registrada.',
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _Dato(
                    icono: Icons.menu_book,
                    valor: '${estadistica.librosTerminados}',
                    etiqueta: 'Libros terminados',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Dato(
                    icono: Icons.auto_stories,
                    valor: '${estadistica.paginasLeidas}',
                    etiqueta: 'Páginas leídas',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _Dato(
                    icono: Icons.timer,
                    valor: '${estadistica.minutosLeidos}',
                    etiqueta: 'Minutos leyendo',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Dato(
                    icono: Icons.quiz,
                    valor: '${estadistica.cuestionariosCompletados}',
                    etiqueta: 'Cuestionarios',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const _Titulo('Tu historial'),
            if (historial.vacio)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Aquí verás todo lo que leas y juegues',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              )
            else ...[
              for (final libro in historial.libros)
                _FilaHistorial(
                  icono: libro.estaTerminado
                      ? Icons.emoji_events
                      : Icons.menu_book,
                  colorIcono: libro.estaTerminado
                      ? ColoresBooki.recompensa
                      : ColoresBooki.primario,
                  titulo: libro.titulo,
                  detalle:
                      '${libro.paginasLeidas} de ${libro.totalPaginas} '
                      'páginas con copa'
                      '${libro.estaTerminado ? ' · Terminado' : ''}'
                      '${libro.descargado ? '' : ' · Ya no está en tu dispositivo'}',
                ),
              for (final juego in historial.juegos)
                _FilaHistorial(
                  icono: Icons.sports_esports,
                  colorIcono: ColoresBooki.primario,
                  titulo: juego.nombre,
                  detalle:
                      'Jugaste ${juego.vecesJugadas} veces · '
                      'Gastaste ${juego.copasGastadas} copas',
                ),
            ],
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi progreso'),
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

class _TarjetaCopas extends StatelessWidget {
  const _TarjetaCopas({required this.copa});

  final CopaSaldo copa;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Icon(
              Icons.emoji_events,
              size: 56,
              color: ColoresBooki.recompensa,
            ),
            const SizedBox(height: 8),
            Text(
              '${copa.cantidadCopas}',
              style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700),
            ),
            const Text('copas para jugar', style: TextStyle(fontSize: 16)),
            const Divider(height: 32),
            _Renglon(
              icono: Icons.auto_stories,
              texto: 'Ganadas leyendo',
              valor: '+${copa.copasLectura}',
            ),
            _Renglon(
              icono: Icons.quiz,
              texto: 'Ganadas en cuestionarios',
              valor: '+${copa.copasCuestionario}',
            ),
            _Renglon(
              icono: Icons.sports_esports,
              texto: 'Gastadas en juegos',
              valor: '−${copa.totalGastadas}',
            ),
          ],
        ),
      ),
    );
  }
}

class _Renglon extends StatelessWidget {
  const _Renglon({
    required this.icono,
    required this.texto,
    required this.valor,
  });

  final IconData icono;
  final String texto;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icono, size: 20, color: ColoresBooki.textoSecundario),
          const SizedBox(width: 8),
          Expanded(child: Text(texto, style: const TextStyle(fontSize: 16))),
          Text(
            valor,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        texto,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({
    required this.icono,
    required this.valor,
    required this.etiqueta,
  });

  final IconData icono;
  final String valor;
  final String etiqueta;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$etiqueta: $valor',
      child: ExcludeSemantics(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Icon(icono, color: ColoresBooki.primario),
                const SizedBox(height: 6),
                Text(
                  valor,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  etiqueta,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FilaHistorial extends StatelessWidget {
  const _FilaHistorial({
    required this.icono,
    required this.colorIcono,
    required this.titulo,
    required this.detalle,
  });

  final IconData icono;
  final Color colorIcono;
  final String titulo;
  final String detalle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: ListTile(
          leading: Icon(icono, color: colorIcono),
          title: Text(
            titulo,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          subtitle: Text(detalle, style: const TextStyle(fontSize: 14)),
        ),
      ),
    );
  }
}
