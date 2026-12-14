import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/estudiante.dart';
import '../../viewmodels/estudiantes_viewmodel.dart';
import '../widgets/comunes.dart';

/// Estudiantes vinculados al docente logueado: crear, editar, eliminar
/// (lógico) y vincular a un estudiante ya registrado por su DNI.
class EstudiantesListScreen extends StatefulWidget {
  const EstudiantesListScreen({super.key});

  @override
  State<EstudiantesListScreen> createState() => _EstudiantesListScreenState();
}

class _EstudiantesListScreenState extends State<EstudiantesListScreen> {
  @override
  void initState() {
    super.initState();
    // La carga avisa a los oyentes: no puede correr durante el primer build
    // (provocaba "Assertion failed: !_dirty is not true").
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<EstudiantesViewModel>().load();
    });
  }

  Future<void> _confirmarYEliminar(Estudiante estudiante) async {
    final vm = context.read<EstudiantesViewModel>();
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: const Text('Eliminar estudiante'),
        content: Text(
          '¿Eliminar a ${estudiante.nombreCompleto}? '
          'Quedará inactivo (no podrá iniciar sesión).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogo, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogo, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmado != true || !mounted) return;
    final exito = await vm.eliminar(estudiante);
    if (!mounted) return;
    mostrarAviso(
      context,
      exito ? (vm.mensajeExito ?? 'Listo') : mensajeAmable(vm.errorMessage),
      tipo: exito ? TipoAviso.exito : TipoAviso.error,
    );
  }

  Future<void> _vincular() async {
    final vm = context.read<EstudiantesViewModel>();
    final dni = await showDialog<String>(
      context: context,
      builder: (_) => const _DialogoVincular(),
    );
    if (dni == null || !mounted) return;
    final exito = await vm.vincular(dni);
    if (!mounted) return;
    mostrarAviso(
      context,
      exito ? (vm.mensajeExito ?? 'Listo') : mensajeAmable(vm.errorMessage),
      tipo: exito ? TipoAviso.exito : TipoAviso.error,
    );
  }

  Future<void> _abrirFormulario({int? id}) async {
    await Navigator.pushNamed(context, '/estudiantes/form', arguments: id);
    if (mounted) await context.read<EstudiantesViewModel>().load();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<EstudiantesViewModel>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis estudiantes'),
        actions: [
          IconButton(
            tooltip: 'Vincular estudiante por DNI',
            icon: const Icon(Icons.person_search),
            onPressed: vm.vinculando ? null : _vincular,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirFormulario(),
        icon: const Icon(Icons.person_add),
        label: const Text('Nuevo estudiante'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: _cuerpo(vm),
          ),
        ),
      ),
    );
  }

  Widget _cuerpo(EstudiantesViewModel vm) {
    if (vm.items.isEmpty && vm.uiState == UiState.error) {
      return EstadoMensaje.error(
        mensaje: 'No pudimos cargar tus estudiantes. ${mensajeAmable(vm.errorMessage)}',
        alReintentar: vm.load,
      );
    }
    if (vm.items.isEmpty && vm.uiState != UiState.success) {
      return const EstadoCarga(texto: 'Buscando a tus estudiantes…');
    }
    if (vm.items.isEmpty) {
      return EstadoMensaje(
        icono: Icons.groups,
        mensaje: 'Todavía no tienes estudiantes. Crea uno nuevo o vincula '
            'a un estudiante ya registrado con su DNI.',
        textoBoton: 'Vincular por DNI',
        alPulsar: _vincular,
      );
    }

    return RefreshIndicator(
      onRefresh: vm.load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
        itemCount: vm.items.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, i) {
          final e = vm.items[i];
          return ListTile(
            leading: CircleAvatar(child: Text(e.nombres.characters.first)),
            title: Text(e.nombreCompleto),
            subtitle: Text(
              'DNI ${e.dni} · ${e.grado ?? '${e.idGrado}.º grado'} · '
              '${e.cantidadCopas} copas',
            ),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Eliminar',
              onPressed: () => _confirmarYEliminar(e),
            ),
            onTap: () => _abrirFormulario(id: e.idEstudiante),
          );
        },
      ),
    );
  }
}

/// Pide el DNI (8 dígitos) del estudiante ya registrado.
class _DialogoVincular extends StatefulWidget {
  const _DialogoVincular();

  @override
  State<_DialogoVincular> createState() => _DialogoVincularState();
}

class _DialogoVincularState extends State<_DialogoVincular> {
  final _formulario = GlobalKey<FormState>();
  final _dni = TextEditingController();

  @override
  void dispose() {
    _dni.dispose();
    super.dispose();
  }

  void _aceptar() {
    if (_formulario.currentState?.validate() ?? false) {
      Navigator.pop(context, _dni.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Vincular estudiante'),
      content: Form(
        key: _formulario,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Escribe el DNI del estudiante que ya tiene cuenta en Booki.'),
            const SizedBox(height: 12),
            TextFormField(
              controller: _dni,
              autofocus: true,
              keyboardType: TextInputType.number,
              maxLength: 8,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'DNI'),
              validator: EstudiantesViewModel.validarDni,
              onFieldSubmitted: (_) => _aceptar(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _aceptar, child: const Text('Vincular')),
      ],
    );
  }
}
