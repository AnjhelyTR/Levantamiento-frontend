import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../models/libro.dart';
import '../../viewmodels/biblioteca_viewmodel.dart';
import '../widgets/comunes.dart';
import 'libro_detalle_screen.dart';

/// Catálogo por categoría y edad (HUE02) con el contador de cupo y la opción
/// "Descargar libros" / "No descargar libros" (HUE13/14).
class BibliotecaScreen extends StatefulWidget {
  const BibliotecaScreen({super.key});

  @override
  State<BibliotecaScreen> createState() => _BibliotecaScreenState();
}

class _BibliotecaScreenState extends State<BibliotecaScreen> {
  final _buscarController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<BibliotecaViewModel>().cargar();
    });
  }

  @override
  void dispose() {
    _buscarController.dispose();
    super.dispose();
  }

  void _filtrar(BibliotecaViewModel vm, {int? idCategoria}) {
    vm.filtrar(idCategoria: idCategoria, buscar: _buscarController.text);
  }

  Future<void> _cambiarOpcion(BibliotecaViewModel vm, bool descargar) async {
    await vm.cambiarDescargarLibros(descargar);
    if (!mounted) return;
    mostrarAviso(
      context,
      descargar
          ? 'Descargar libros: ya puedes bajar libros nuevos'
          : 'No descargar libros: usa los que ya están en tu dispositivo',
    );
  }

  void _abrir(BibliotecaViewModel vm, Libro libro) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: vm,
          child: LibroDetalleScreen(idLibro: libro.idLibro),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<BibliotecaViewModel>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Biblioteca'),
        actions: const [ContadorCopas()],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          IndicadorCupo(
                            descargasActivas: vm.descargasActivas,
                            limiteDescargas: vm.limiteDescargas,
                          ),
                          if (vm.sinConexion) ...[
                            const SizedBox(height: 12),
                            const _BannerSinInternet(),
                          ],
                          const SizedBox(height: 12),
                          Semantics(
                            label: vm.descargarLibros
                                ? 'Descargar libros activado'
                                : 'Descargar libros desactivado',
                            child: SegmentedButton<bool>(
                              segments: const [
                                ButtonSegment(
                                  value: true,
                                  icon: Icon(Icons.download),
                                  label: Text('Descargar libros'),
                                ),
                                ButtonSegment(
                                  value: false,
                                  icon: Icon(Icons.wifi_off),
                                  label: Text('No descargar libros'),
                                ),
                              ],
                              selected: {vm.descargarLibros},
                              onSelectionChanged: (seleccion) =>
                                  _cambiarOpcion(vm, seleccion.first),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: _buscarController,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Busca por título, autor o categoría',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        tooltip: 'Borrar búsqueda',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _buscarController.clear();
                          _filtrar(vm, idCategoria: vm.idCategoria);
                        },
                      ),
                    ),
                    onSubmitted: (_) => _filtrar(vm, idCategoria: vm.idCategoria),
                  ),
                ),
                if (vm.categorias.isNotEmpty)
                  SizedBox(
                    height: 56,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding:
                          const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: const Text('Todos'),
                            selected: vm.idCategoria == null,
                            onSelected: (_) => _filtrar(vm),
                          ),
                        ),
                        for (final categoria in vm.categorias)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(categoria.nombre),
                              selected: vm.idCategoria == categoria.idCategoria,
                              onSelected: (_) => _filtrar(
                                vm,
                                idCategoria: categoria.idCategoria,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                Expanded(child: _lista(vm)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _lista(BibliotecaViewModel vm) {
    if (vm.libros.isEmpty && vm.uiState == UiState.loading) {
      return const EstadoCarga(texto: 'Buscando libros…');
    }
    if (vm.libros.isEmpty && vm.uiState == UiState.error) {
      return EstadoMensaje.error(
        mensaje: 'No pudimos cargar los libros. ${mensajeAmable(vm.errorMessage)}',
        alReintentar: vm.cargar,
      );
    }
    if (vm.sinResultados) {
      final buscado = _buscarController.text.trim();
      return EstadoMensaje(
        icono: Icons.menu_book,
        mensaje: buscado.isEmpty
            ? 'No hay libros nuevos por descargar. Mira los que ya tienes en Mis libros'
            : 'No encontramos libros con "$buscado"',
      );
    }
    return RefreshIndicator(
      onRefresh: vm.cargar,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: vm.libros.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, i) => TarjetaLibro(
          libro: vm.libros[i],
          alPulsar: () => _abrir(vm, vm.libros[i]),
        ),
      ),
    );
  }
}

/// Aviso de que descargar libros nuevos necesita internet (HUE17).
class _BannerSinInternet extends StatelessWidget {
  const _BannerSinInternet();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: ColoresBooki.alerta.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(
          children: [
            Icon(Icons.wifi_off, color: ColoresBooki.alerta),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                BibliotecaViewModel.textoNecesitaInternet,
                style: TextStyle(fontSize: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta de libro: portada, título, autor, categoría y su estado.
class TarjetaLibro extends StatelessWidget {
  const TarjetaLibro({super.key, required this.libro, required this.alPulsar});

  final Libro libro;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alPulsar,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 72,
                height: 104,
                decoration: BoxDecoration(
                  color: ColoresBooki.primario.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.menu_book,
                  size: 36,
                  color: ColoresBooki.primario,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      libro.titulo,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if ((libro.autor ?? '').isNotEmpty)
                      Text(
                        libro.autor!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          color: ColoresBooki.textoSecundario,
                        ),
                      ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        _Etiqueta(icono: Icons.category, texto: libro.categoria),
                        _Etiqueta(
                          icono: Icons.cake,
                          texto: 'Desde ${libro.edadRecomendada} años',
                        ),
                        if (libro.terminado)
                          const _Etiqueta(
                            icono: Icons.emoji_events,
                            texto: 'Terminado',
                            color: ColoresBooki.exito,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _Etiqueta extends StatelessWidget {
  const _Etiqueta({
    required this.icono,
    required this.texto,
    this.color = ColoresBooki.textoSecundario,
  });

  final IconData icono;
  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 16, color: color),
        const SizedBox(width: 4),
        Text(texto, style: const TextStyle(fontSize: 14)),
      ],
    );
  }
}
