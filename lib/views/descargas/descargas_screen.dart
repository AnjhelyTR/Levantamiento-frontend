import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../models/estudiante_libro.dart';
import '../../models/libro.dart';
import '../../viewmodels/descargas_viewmodel.dart';
import '../widgets/comunes.dart';

/// Mis libros: los descargados, el contador "7 de 10" (HUE13) y quitar un
/// libro conservando avance y copas (HUE15/18). Funciona sin conexión.
class DescargasScreen extends StatefulWidget {
  const DescargasScreen({super.key});

  @override
  State<DescargasScreen> createState() => _DescargasScreenState();
}

class _DescargasScreenState extends State<DescargasScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<DescargasViewModel>().cargar();
    });
  }

  Future<void> _leer(DescargasViewModel vm, EstudianteLibro fila) async {
    await Navigator.pushNamed(
      context,
      '/lector',
      arguments: Libro.paraLeer(
        idLibro: fila.idLibro,
        titulo: fila.titulo,
        totalPaginas: fila.totalPaginas,
        paginaActual: fila.paginaActual,
      ),
    );
    if (mounted) vm.cargar();
  }

  Future<void> _cuestionario(DescargasViewModel vm, EstudianteLibro fila) async {
    await Navigator.pushNamed(context, '/cuestionario', arguments: fila.idLibro);
    if (mounted) vm.cargar();
  }

  Future<void> _quitar(DescargasViewModel vm, EstudianteLibro fila) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        icon: const Icon(Icons.delete_outline, size: 36),
        title: const Text('Quitar libro'),
        content: Text(vm.confirmacion(fila), style: const TextStyle(fontSize: 16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogo, false),
            child: const Text('No, dejarlo'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogo, true),
            child: const Text('Sí, quitar'),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;
    final exito = await vm.eliminar(fila);
    if (!mounted) return;
    mostrarAviso(
      context,
      exito ? (vm.mensajeExito ?? 'Libro quitado') : mensajeAmable(vm.errorMessage),
      tipo: exito ? TipoAviso.exito : TipoAviso.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DescargasViewModel>();

    Widget cuerpo;
    if (vm.libros.isEmpty && vm.uiState == UiState.loading) {
      cuerpo = const EstadoCarga(texto: 'Buscando tus libros…');
    } else if (vm.uiState == UiState.error && vm.libros.isEmpty) {
      cuerpo = EstadoMensaje.error(
        mensaje: 'No pudimos cargar tus libros. ${mensajeAmable(vm.errorMessage)}',
        alReintentar: vm.cargar,
      );
    } else {
      cuerpo = RefreshIndicator(
        onRefresh: vm.cargar,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (vm.sinConexion)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: _Franja(
                  icono: Icons.wifi_off,
                  texto: 'Estás sin internet. Sigue con tus libros descargados',
                ),
              ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: IndicadorCupo(
                  descargasActivas: vm.descargasActivas,
                  limiteDescargas: vm.limiteDescargas,
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (vm.sinLibros)
              Padding(
                padding: const EdgeInsets.only(top: 32),
                child: EstadoMensaje(
                  icono: Icons.menu_book,
                  mensaje: 'Aún no tienes libros descargados',
                  textoBoton: vm.sinConexion ? null : 'Explorar libros',
                  alPulsar: vm.sinConexion
                      ? null
                      : () => Navigator.pushReplacementNamed(
                            context,
                            '/biblioteca',
                          ),
                ),
              )
            else
              for (final fila in vm.libros) ...[
                _TarjetaDescarga(
                  fila: fila,
                  sinConexion: vm.sinConexion,
                  motivoQuitar: vm.motivoQuitar,
                  alLeer: () => _leer(vm, fila),
                  alCuestionario: () => _cuestionario(vm, fila),
                  alQuitar: () => _quitar(vm, fila),
                ),
                const SizedBox(height: 12),
              ],
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis libros'),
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

class _TarjetaDescarga extends StatelessWidget {
  const _TarjetaDescarga({
    required this.fila,
    required this.sinConexion,
    required this.motivoQuitar,
    required this.alLeer,
    required this.alCuestionario,
    required this.alQuitar,
  });

  final EstudianteLibro fila;
  final bool sinConexion;
  final String? motivoQuitar;
  final VoidCallback alLeer;
  final VoidCallback alCuestionario;
  final VoidCallback alQuitar;

  @override
  Widget build(BuildContext context) {
    final avance =
        fila.totalPaginas == 0 ? 0.0 : fila.paginasLeidas / fila.totalPaginas;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.menu_book, color: ColoresBooki.primario),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    fila.titulo,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (fila.estaTerminado)
                  const Icon(Icons.emoji_events, color: ColoresBooki.recompensa),
              ],
            ),
            if (!sinConexion) ...[
              const SizedBox(height: 8),
              Text(
                fila.estaTerminado
                    ? 'Libro terminado'
                    : 'Copas ganadas en ${fila.paginasLeidas} de '
                        '${fila.totalPaginas} páginas',
                style: const TextStyle(fontSize: 14),
              ),
              if (!fila.estaTerminado) ...[
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: avance.clamp(0.0, 1.0),
                    minHeight: 8,
                  ),
                ),
              ],
            ],
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(Icons.auto_stories),
              label: const Text('Leer'),
              onPressed: alLeer,
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (!sinConexion && fila.puedeHacerCuestionario)
                  TextButton.icon(
                    icon: const Icon(Icons.quiz),
                    label: const Text('Cuestionario'),
                    onPressed: alCuestionario,
                  )
                else
                  const SizedBox.shrink(),
                // Sin internet no se puede quitar (HUE18): el botón queda
                // deshabilitado y se explica el motivo.
                TextButton.icon(
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Quitar'),
                  onPressed: motivoQuitar == null ? alQuitar : null,
                ),
              ],
            ),
            if (motivoQuitar != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    const Icon(Icons.info_outline,
                        size: 18, color: ColoresBooki.alerta),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        motivoQuitar!,
                        textAlign: TextAlign.end,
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

class _Franja extends StatelessWidget {
  const _Franja({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: ColoresBooki.primario.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icono, color: ColoresBooki.primario),
            const SizedBox(width: 8),
            Expanded(child: Text(texto, style: const TextStyle(fontSize: 16))),
          ],
        ),
      ),
    );
  }
}
