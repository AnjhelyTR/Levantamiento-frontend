import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../viewmodels/materiales_viewmodel.dart';

/// Libros de la categoría elegida (solo lectura: no hay acción al tocarlos).
class _Libros extends StatelessWidget {
  const _Libros({required this.vm});

  final MaterialesViewModel vm;

  @override
  Widget build(BuildContext context) {
    if (vm.cargandoLibros) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (vm.errorLibros != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          vm.errorLibros!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      );
    }
    if (vm.libros.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('Esta categoría todavía no tiene libros'),
      );
    }
    return Column(
      children: [
        const Divider(height: 1),
        for (final libro in vm.libros)
          ListTile(
            leading: const Icon(Icons.menu_book),
            title: Text(libro.titulo),
            subtitle: Text(
              '${(libro.autor ?? '').isEmpty ? 'Autor sin registrar' : libro.autor}'
              ' · ${libro.totalPaginas} páginas'
              ' · ${libro.edadRecomendada} años',
            ),
          ),
      ],
    );
  }
}

/// Tipos de texto y sus categorías para elegir materiales (HUD02).
class MaterialesScreen extends StatefulWidget {
  const MaterialesScreen({super.key});

  @override
  State<MaterialesScreen> createState() => _MaterialesScreenState();
}

class _MaterialesScreenState extends State<MaterialesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<MaterialesViewModel>().cargar();
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MaterialesViewModel>();
    final tema = Theme.of(context);

    Widget cuerpo;
    if (vm.tiposTexto.isEmpty && vm.uiState == UiState.loading) {
      cuerpo = const Center(child: CircularProgressIndicator());
    } else if (vm.tiposTexto.isEmpty && vm.uiState == UiState.error) {
      cuerpo = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(vm.errorMessage ?? 'Error', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: vm.cargar, child: const Text('Reintentar')),
          ],
        ),
      );
    } else if (vm.sinTipos) {
      cuerpo = const Center(child: Text('Todavía no hay tipos de texto'));
    } else {
      cuerpo = ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Tipo de texto', style: tema.textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tipo in vm.tiposTexto)
                ChoiceChip(
                  label: Text(tipo.nombres),
                  selected: vm.seleccionado?.idTipoTexto == tipo.idTipoTexto,
                  onSelected: (_) => vm.seleccionar(tipo),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (vm.seleccionado == null)
            const Text('Elige un tipo de texto para ver sus categorías')
          else ...[
            if ((vm.seleccionado!.descripcion ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(vm.seleccionado!.descripcion!),
              ),
            Text('Categorías', style: tema.textTheme.titleMedium),
            const SizedBox(height: 8),
            if (vm.cargandoCategorias)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (vm.uiState == UiState.error)
              Text(
                vm.errorMessage ?? 'Error',
                style: TextStyle(color: tema.colorScheme.error),
              )
            else if (vm.categorias.isEmpty)
              const Text('Este tipo de texto no tiene categorías')
            else
              for (final categoria in vm.categorias)
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.category),
                        title: Text(categoria.nombre),
                        subtitle: (categoria.descripcion ?? '').isEmpty
                            ? null
                            : Text(categoria.descripcion!),
                        selected: vm.categoriaSeleccionada?.idCategoria ==
                            categoria.idCategoria,
                        onTap: () => vm.elegirCategoria(categoria),
                      ),
                      if (vm.categoriaSeleccionada?.idCategoria ==
                          categoria.idCategoria)
                        _Libros(vm: vm),
                    ],
                  ),
                ),
          ],
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Materiales de enseñanza')),
      body: SafeArea(child: cuerpo),
    );
  }
}
