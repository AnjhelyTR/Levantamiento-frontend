import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/docente.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/docentes_viewmodel.dart';
import '../../viewmodels/saldo_viewmodel.dart';
import '../../viewmodels/sincronizacion_viewmodel.dart';

class DocentesListScreen extends StatefulWidget {
  const DocentesListScreen({super.key});

  @override
  State<DocentesListScreen> createState() => _DocentesListScreenState();
}

class _DocentesListScreenState extends State<DocentesListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<DocentesViewModel>().load();
    });
  }

  Future<void> _confirmarYEliminar(Docente docente) async {
    final vm = context.read<DocentesViewModel>();
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar mi cuenta'),
        content: Text(
          '¿Eliminar la cuenta de ${docente.nombreCompleto}? '
          'Esta acción no se puede deshacer y cerrará tu sesión.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmado != true || !mounted) return;
    final auth = context.read<AuthViewModel>();
    final saldo = context.read<SaldoViewModel>();
    final sync = context.read<SincronizacionViewModel>();
    final exito = await vm.eliminar(docente);
    if (!mounted) return;
    if (!exito) {
      // Con estudiantes asignados el servidor no borra nada y dice qué hacer.
      final mensaje = vm.errorMessage;
      if (mensaje != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mensaje)));
      }
      return;
    }
    // La cuenta ya no existe: se cierra la sesión.
    await auth.logout();
    saldo.limpiar();
    await sync.refrescarPendientes();
    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
    }
  }

  Future<void> _abrirFormulario({int? id}) async {
    await Navigator.pushNamed(context, '/docentes/form', arguments: id);
    if (mounted) context.read<DocentesViewModel>().load();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DocentesViewModel>();

    return Scaffold(
      appBar: AppBar(title: const Text('Mi cuenta')),
      body: _cuerpo(context, vm),
    );
  }

  Widget _cuerpo(BuildContext context, DocentesViewModel vm) {
    if (vm.uiState == UiState.loading && vm.items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (vm.uiState == UiState.error && vm.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                vm.errorMessage ?? 'Error',
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => vm.load(),
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    // Cada docente solo ve (y gestiona) su propia cuenta.
    final miId = context.read<AuthViewModel>().sesion?.idUsuario;
    final propios = vm.items.where((d) => d.idDocente == miId).toList();

    if (propios.isEmpty) {
      return const Center(child: Text('No se encontró tu cuenta'));
    }

    return RefreshIndicator(
      onRefresh: vm.load,
      child: ListView.builder(
        itemCount: propios.length,
        itemBuilder: (context, i) {
          final d = propios[i];
          return ListTile(
            title: Text(d.nombreCompleto),
            subtitle: Text(d.correo),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Chip(
                  label: Text(d.activo ? 'Activo' : 'Inactivo'),
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Editar mi cuenta',
                  onPressed: () => _abrirFormulario(id: d.idDocente),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Eliminar mi cuenta',
                  onPressed: () => _confirmarYEliminar(d),
                ),
              ],
            ),
            onTap: () => _abrirFormulario(id: d.idDocente),
          );
        },
      ),
    );
  }
}
