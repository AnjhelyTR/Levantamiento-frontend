import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../models/libro.dart';
import '../../viewmodels/biblioteca_viewmodel.dart';
import '../widgets/comunes.dart';

/// Detalle de un libro (HUE03): título, descripción, autor y categoría, con
/// la acción que toca según su estado: Descargar, Leer o Cuestionario.
class LibroDetalleScreen extends StatefulWidget {
  const LibroDetalleScreen({super.key, required this.idLibro});

  final int idLibro;

  @override
  State<LibroDetalleScreen> createState() => _LibroDetalleScreenState();
}

class _LibroDetalleScreenState extends State<LibroDetalleScreen> {
  bool _descargando = false;

  Future<void> _descargar(BibliotecaViewModel vm, Libro libro) async {
    setState(() => _descargando = true);
    final exito = await vm.descargar(libro);
    if (!mounted) return;
    setState(() => _descargando = false);
    if (exito) {
      // El libro ya no está en el catálogo (HUE17): se vuelve a la lista y
      // se avisa; lo descargado se encuentra en "Mis libros".
      mostrarAviso(context, vm.mensajeExito ?? 'Libro descargado',
          tipo: TipoAviso.exito);
      Navigator.pop(context);
    } else {
      mostrarAviso(context, mensajeAmable(vm.errorMessage), tipo: TipoAviso.error);
      vm.limpiarError();
    }
  }

  Future<void> _leer(BibliotecaViewModel vm, Libro libro) async {
    await Navigator.pushNamed(context, '/lector', arguments: libro);
    if (mounted) vm.cargar();
  }

  Future<void> _cuestionario(BibliotecaViewModel vm, Libro libro) async {
    await Navigator.pushNamed(context, '/cuestionario', arguments: libro.idLibro);
    if (mounted) vm.cargar();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<BibliotecaViewModel>();
    final libro =
        vm.libros.where((l) => l.idLibro == widget.idLibro).firstOrNull;

    if (libro == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Libro')),
        body: vm.uiState == UiState.loading
            ? const EstadoCarga()
            : EstadoMensaje(
                icono: Icons.menu_book,
                mensaje: 'Este libro ya no está en la lista',
                textoBoton: 'Volver a la biblioteca',
                alPulsar: () => Navigator.pop(context),
              ),
      );
    }

    final motivo = libro.descargado ? null : vm.motivoBloqueo(libro);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Libro'),
        actions: const [ContadorCopas()],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Center(
                  child: Container(
                    width: 120,
                    height: 170,
                    decoration: BoxDecoration(
                      color: ColoresBooki.primario.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(Icons.menu_book,
                        size: 64, color: ColoresBooki.primario),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  libro.titulo,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                ),
                if ((libro.autor ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Autor: ${libro.autor}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      color: ColoresBooki.textoSecundario,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(
                      avatar: const Icon(Icons.category, size: 18),
                      label: Text(libro.categoria),
                    ),
                    Chip(
                      avatar: const Icon(Icons.cake, size: 18),
                      label: Text('Desde ${libro.edadRecomendada} años'),
                    ),
                    Chip(
                      avatar: const Icon(Icons.auto_stories, size: 18),
                      label: Text('${libro.totalPaginas} páginas'),
                    ),
                  ],
                ),
                if ((libro.descripcion ?? '').isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    libro.descripcion!,
                    style: const TextStyle(fontSize: 18, height: 1.6),
                  ),
                ],
                if (libro.paginasLeidas > 0) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.emoji_events,
                          color: ColoresBooki.recompensa),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Ganaste copas en ${libro.paginasLeidas} de '
                          '${libro.totalPaginas} páginas',
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 24),
                if (!libro.descargado) ...[
                  IndicadorCupo(
                    descargasActivas: vm.descargasActivas,
                    limiteDescargas: vm.limiteDescargas,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    icon: _descargando
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download),
                    label: const Text('Descargar'),
                    onPressed: (motivo != null || _descargando)
                        ? null
                        : () => _descargar(vm, libro),
                  ),
                  if (motivo != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline,
                              color: ColoresBooki.alerta),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(motivo,
                                style: const TextStyle(fontSize: 16)),
                          ),
                        ],
                      ),
                    ),
                ] else ...[
                  FilledButton.icon(
                    icon: const Icon(Icons.auto_stories),
                    label: Text(libro.paginasLeidas > 0 ? 'Seguir leyendo' : 'Leer'),
                    onPressed: () => _leer(vm, libro),
                  ),
                  if (libro.puedeHacerCuestionario) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.quiz),
                      label: Text(libro.terminado
                          ? 'Repetir el cuestionario'
                          : 'Hacer el cuestionario'),
                      onPressed: () => _cuestionario(vm, libro),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
