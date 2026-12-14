import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../models/libro.dart';
import '../../viewmodels/lector_viewmodel.dart';
import '../../viewmodels/saldo_viewmodel.dart';
import '../widgets/comunes.dart';

/// Lectura de un libro descargado, con o sin conexión (HUE04), y reloj de
/// la página: 1 copa por página nueva con al menos 2 minutos (HUE05).
///
/// Las páginas se pasan deslizando (`PageView`) o con los botones. Un libro
/// PDF se muestra página por página desde memoria, sin guardarlo.
class LectorScreen extends StatefulWidget {
  const LectorScreen({super.key, required this.libro});

  final Libro libro;

  @override
  State<LectorScreen> createState() => _LectorScreenState();
}

class _LectorScreenState extends State<LectorScreen> {
  bool _ocupado = false;
  bool _saliendo = false;
  PageController? _paginas;

  @override
  void dispose() {
    _paginas?.dispose();
    super.dispose();
  }

  PageController _controlador(LectorViewModel vm) =>
      _paginas ??= PageController(initialPage: vm.paginaActual - 1);

  /// Deja el PageView en la página que registró el ViewModel.
  void _sincronizarPagina(LectorViewModel vm) {
    final control = _paginas;
    if (control == null || !control.hasClients) return;
    final indice = vm.paginaActual - 1;
    if ((control.page ?? indice).round() != indice) control.jumpToPage(indice);
  }

  void _irA(LectorViewModel vm, int numero) {
    final control = _paginas;
    if (control == null || !control.hasClients) return;
    // El cambio se registra en onPageChanged, igual que al deslizar.
    control.animateToPage(
      numero - 1,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final vm = context.read<LectorViewModel>();
      await vm.iniciar(widget.libro);
      if (mounted) _mostrarResultado(vm);
    });
  }

  /// Avisa de la copa ganada o del error, y actualiza el contador de copas.
  void _mostrarResultado(LectorViewModel vm) {
    context.read<SaldoViewModel>().fijar(vm.copasTotales);
    final ganadas = vm.ultimasCopasGanadas ?? 0;
    vm.ultimasCopasGanadas = null;
    if (ganadas > 0) {
      mostrarAviso(context, '¡Ganaste $ganadas copa! 🎉', tipo: TipoAviso.copa);
    } else if (vm.errorMessage != null && vm.tieneContenido) {
      mostrarAviso(context, mensajeAmable(vm.errorMessage), tipo: TipoAviso.error);
      vm.limpiarError();
    }
  }

  Future<void> _cambiar(LectorViewModel vm, Future<void> Function() accion) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    await accion();
    if (!mounted) return;
    setState(() => _ocupado = false);
    _sincronizarPagina(vm);
    _mostrarResultado(vm);
  }

  Future<void> _terminar(LectorViewModel vm) async {
    await _cambiar(vm, vm.registrarPaginaActual);
    if (!mounted) return;
    if (vm.cuestionarioDisponible) {
      _saliendo = true;
      Navigator.pushReplacementNamed(
        context,
        '/cuestionario',
        arguments: widget.libro.idLibro,
      );
    } else {
      if (vm.leyendoSinConexion) {
        mostrarAviso(
          context,
          'Cuando tengas internet podrás hacer el cuestionario',
        );
      }
      await _salir(vm);
    }
  }

  Future<void> _salir(LectorViewModel vm) async {
    if (_saliendo) return;
    _saliendo = true;
    final saldo = context.read<SaldoViewModel>();
    await vm.cerrar();
    saldo.fijar(vm.copasTotales);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<LectorViewModel>();

    Widget cuerpo;
    if (!vm.tieneContenido && vm.uiState == UiState.error) {
      cuerpo = EstadoMensaje.error(
        mensaje: 'No pudimos abrir el libro. ${mensajeAmable(vm.errorMessage)}',
        alReintentar: () => vm.iniciar(widget.libro),
      );
    } else if (!vm.tieneContenido) {
      cuerpo = const EstadoCarga(texto: 'Abriendo tu libro…');
    } else {
      cuerpo = _pagina(vm);
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) _salir(vm);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Salir de la lectura',
            onPressed: () => _salir(vm),
          ),
          title: Text(widget.libro.titulo, overflow: TextOverflow.ellipsis),
          actions: const [ContadorCopas()],
        ),
        body: SafeArea(child: cuerpo),
      ),
    );
  }

  Widget _pagina(LectorViewModel vm) {
    final copaLista = vm.segundosParaCopa == 0;
    final faltan = vm.segundosParaCopa;
    final textoFaltan =
        '${(faltan ~/ 60).toString().padLeft(2, '0')}:${(faltan % 60).toString().padLeft(2, '0')}';

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (vm.leyendoSinConexion)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          const Icon(Icons.wifi_off,
                              color: ColoresBooki.textoSecundario),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              vm.lecturasPendientes > 0
                                  ? 'Sin internet. Guardamos tu lectura para '
                                      'después'
                                  : 'Sin internet. Sigue leyendo',
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Text(
                    vm.textoPagina,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: vm.totalPaginas == 0
                          ? 0
                          : vm.paginaActual / vm.totalPaginas,
                      minHeight: 8,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Semantics(
                    label: copaLista
                        ? 'Copa lista para esta página'
                        : 'Faltan $faltan segundos para la copa',
                    child: ExcludeSemantics(
                      child: Row(
                        children: [
                          Icon(
                            copaLista ? Icons.emoji_events : Icons.timer,
                            color: copaLista
                                ? ColoresBooki.recompensa
                                : ColoresBooki.textoSecundario,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              copaLista
                                  ? '¡Tiempo cumplido! Pasa la página'
                                  : 'Lee con calma: faltan $textoFaltan '
                                      'para tu copa',
                              style: const TextStyle(fontSize: 16),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: vm.esPdf ? _paginasPdf(vm) : _paginasTexto(vm)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.chevron_left),
                      label: const Text('Anterior'),
                      onPressed: (_ocupado || vm.paginaActual <= 1)
                          ? null
                          : () => _irA(vm, vm.paginaActual - 1),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: vm.esUltimaPagina
                        ? FilledButton.icon(
                            icon: const Icon(Icons.flag),
                            label: const Text('Terminar'),
                            onPressed: _ocupado ? null : () => _terminar(vm),
                          )
                        : FilledButton.icon(
                            icon: const Icon(Icons.chevron_right),
                            label: const Text('Siguiente'),
                            onPressed: _ocupado
                                ? null
                                : () => _irA(vm, vm.paginaActual + 1),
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

  /// PageView común: deslizar cambia de página y registra su tiempo.
  Widget _pageView(
    LectorViewModel vm,
    Widget Function(BuildContext context, int numeroPagina) pagina,
  ) {
    // En web y escritorio también se puede deslizar con el mouse.
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        dragDevices: PointerDeviceKind.values.toSet(),
      ),
      child: _pageViewBase(vm, pagina),
    );
  }

  Widget _pageViewBase(
    LectorViewModel vm,
    Widget Function(BuildContext context, int numeroPagina) pagina,
  ) {
    return PageView.builder(
      controller: _controlador(vm),
      physics: _ocupado
          ? const NeverScrollableScrollPhysics()
          : const PageScrollPhysics(),
      itemCount: vm.totalPaginas,
      onPageChanged: (indice) {
        if (indice + 1 != vm.paginaActual) {
          _cambiar(vm, () => vm.irAPagina(indice + 1));
        }
      },
      itemBuilder: (context, indice) => pagina(context, indice + 1),
    );
  }

  Widget _paginasTexto(LectorViewModel vm) {
    return _pageView(
      vm,
      (context, numero) => SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              vm.contenido?.contenidoDe(numero) ?? '',
              style: const TextStyle(
                fontSize: 20,
                height: 1.6,
                color: ColoresBooki.texto,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _paginasPdf(LectorViewModel vm) {
    return _pageView(vm, (context, numero) {
      // Se adelanta la página siguiente para que el cambio sea inmediato.
      if (numero < vm.totalPaginas) vm.imagenPagina(numero + 1);
      return _PaginaPdf(
        key: ValueKey('pdf-$numero'),
        imagen: () => vm.imagenPagina(numero),
      );
    });
  }
}

/// Una página de un libro PDF (imagen en memoria) con zoom.
class _PaginaPdf extends StatefulWidget {
  const _PaginaPdf({super.key, required this.imagen});

  final Future<Uint8List> Function() imagen;

  @override
  State<_PaginaPdf> createState() => _PaginaPdfState();
}

class _PaginaPdfState extends State<_PaginaPdf> {
  late Future<Uint8List> _imagen = widget.imagen();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _imagen,
      builder: (context, estado) {
        if (estado.hasError) {
          return EstadoMensaje.error(
            mensaje: 'No pudimos cargar esta página. Revisa tu internet',
            alReintentar: () => setState(() => _imagen = widget.imagen()),
          );
        }
        final bytes = estado.data;
        if (bytes == null) return const EstadoCarga(texto: 'Cargando página…');
        return InteractiveViewer(
          maxScale: 4,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: [BoxShadow(blurRadius: 4, color: Colors.black26)],
              ),
              child: Image.memory(bytes, fit: BoxFit.contain, gaplessPlayback: true),
            ),
          ),
        );
      },
    );
  }
}
