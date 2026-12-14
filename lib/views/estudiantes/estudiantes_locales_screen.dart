import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/errors.dart';
import '../../models/estudiante.dart';
import '../../models/estudiante_local.dart';
import '../../viewmodels/estudiantes_locales_viewmodel.dart';
import '../../viewmodels/sincronizacion_viewmodel.dart';
import '../widgets/comunes.dart';
import 'resultado_sincronizacion.dart';

/// Mis estudiantes (HUD05): filtro por grado y búsqueda por DNI sobre la lista
/// del celular, así que consultar funciona sin internet. Agregar, editar y
/// eliminar cambian la lista en el servidor y solo se permiten con internet.
/// Los pendientes se envían solos al volver la conexión (HUD04); esta pantalla
/// se actualiza cuando termina cada envío.
class EstudiantesLocalesScreen extends StatefulWidget {
  const EstudiantesLocalesScreen({super.key});

  /// Agregar, editar y eliminar necesitan el servidor.
  static const avisoSinInternet = 'Necesitas internet para cambiar la lista';

  @override
  State<EstudiantesLocalesScreen> createState() => _EstudiantesLocalesScreenState();
}

class _EstudiantesLocalesScreenState extends State<EstudiantesLocalesScreen> {
  late final SincronizacionViewModel _sync;
  int _versionVista = 0;

  @override
  void initState() {
    super.initState();
    _sync = context.read<SincronizacionViewModel>();
    _versionVista = _sync.version;
    _sync.addListener(_alCambiarSincronizacion);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _sync.limpiarResultado();
      await context.read<EstudiantesLocalesViewModel>().cargar(); // primero lo local
      await _sync.refrescarPendientes();
      if (mounted && _sync.pendientes > 0 && !_sync.sinConexion) {
        await _sync.sincronizar();
      }
    });
  }

  /// Terminó un envío: la lista local pudo cambiar (pendiente → sincronizado).
  void _alCambiarSincronizacion() {
    if (_sync.version == _versionVista) return;
    _versionVista = _sync.version;
    if (mounted) context.read<EstudiantesLocalesViewModel>().cargar();
  }

  @override
  void dispose() {
    _sync.removeListener(_alCambiarSincronizacion);
    super.dispose();
  }

  Future<void> _importar() async {
    await Navigator.pushNamed(context, '/estudiantes/importar');
    if (!mounted) return;
    context.read<EstudiantesLocalesViewModel>().cargar();
    _sync.refrescarPendientes();
  }

  static const _avisoSinInternet = EstudiantesLocalesScreen.avisoSinInternet;

  /// "Agregar": elegir entre crear uno nuevo o vincular uno ya registrado.
  Future<void> _agregar() async {
    final opcion = await showModalBottomSheet<String>(
      context: context,
      builder: (hoja) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.person_add),
              title: const Text('Nuevo estudiante'),
              onTap: () => Navigator.pop(hoja, 'nuevo'),
            ),
            ListTile(
              leading: const Icon(Icons.person_search),
              title: const Text('Vincular por DNI'),
              subtitle: const Text('Estudiante ya registrado y sin docente'),
              onTap: () => Navigator.pop(hoja, 'vincular'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (opcion == 'nuevo') await _nuevo();
    if (opcion == 'vincular') await _vincular();
  }

  Future<void> _nuevo() async {
    final vm = context.read<EstudiantesLocalesViewModel>();
    final guardado = await Navigator.pushNamed(context, '/estudiantes/form');
    if (guardado is Estudiante) {
      await vm.reflejarGuardado(guardado);
    } else if (mounted) {
      await vm.cargar();
    }
  }

  Future<void> _vincular() async {
    final dni = await showDialog<String>(
      context: context,
      builder: (_) => const _DialogoVincular(),
    );
    if (dni == null || !mounted) return;
    final vm = context.read<EstudiantesLocalesViewModel>();
    try {
      final e = await vm.vincularPorDni(dni);
      if (mounted) {
        mostrarAviso(context, '${e.nombreCompleto} ahora está en tu lista',
            tipo: TipoAviso.exito);
      }
    } on ApiException catch (e) {
      if (mounted) mostrarAviso(context, e.message, tipo: TipoAviso.error);
    } catch (_) {
      if (mounted) {
        mostrarAviso(context, 'No se pudo vincular al estudiante',
            tipo: TipoAviso.error);
      }
    }
  }

  /// Busca al estudiante en el servidor por su DNI (la lista local no guarda
  /// el id del servidor). `null` si no está allí o falló la consulta.
  Future<Estudiante?> _resolver(EstudianteLocal local) async {
    final vm = context.read<EstudiantesLocalesViewModel>();
    try {
      final remoto = await vm.buscarEnServidor(local.dni);
      if (!mounted) return null;
      if (remoto == null) {
        mostrarAviso(
          context,
          'Este estudiante aún no está en el servidor. Espera a que se sincronice.',
          tipo: TipoAviso.error,
        );
      }
      return remoto;
    } on ApiException catch (e) {
      if (mounted) {
        mostrarAviso(context, mensajeAmable(e.message), tipo: TipoAviso.error);
      }
    } catch (_) {
      if (mounted) {
        mostrarAviso(context, 'No se pudo completar la acción', tipo: TipoAviso.error);
      }
    }
    return null;
  }

  Future<void> _editar(EstudianteLocal local) async {
    final remoto = await _resolver(local);
    if (remoto == null || !mounted) return;
    final vm = context.read<EstudiantesLocalesViewModel>();
    final guardado = await Navigator.pushNamed(
      context,
      '/estudiantes/form',
      arguments: remoto.idEstudiante,
    );
    if (guardado is Estudiante) {
      await vm.reflejarGuardado(guardado);
    } else if (mounted) {
      await vm.cargar();
    }
  }

  Future<void> _eliminar(EstudianteLocal local) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: const Text('Eliminar estudiante'),
        content: Text(
          '¿Eliminar a ${local.nombreCompleto}? '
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

    final remoto = await _resolver(local);
    if (remoto == null || !mounted) return;
    final vm = context.read<EstudiantesLocalesViewModel>();
    try {
      await vm.eliminarEnServidor(remoto);
      if (mounted) {
        mostrarAviso(context, '${local.nombreCompleto} quedó inactivo',
            tipo: TipoAviso.exito);
      }
    } on ApiException catch (e) {
      if (mounted) {
        mostrarAviso(context, mensajeAmable(e.message), tipo: TipoAviso.error);
      }
    } catch (_) {
      if (mounted) {
        mostrarAviso(context, 'No se pudo eliminar', tipo: TipoAviso.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<EstudiantesLocalesViewModel>();
    final sync = context.watch<SincronizacionViewModel>();
    final conInternet = !sync.sinConexion;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis estudiantes'),
        actions: [
          // Importar guarda en SQLite: solo existe en el celular.
          if (vm.puedeImportar)
            IconButton(
              icon: const Icon(Icons.upload_file),
              tooltip: 'Importar Excel',
              onPressed: _importar,
            ),
        ],
      ),
      floatingActionButton: Tooltip(
        message: conInternet ? 'Agregar estudiante' : _avisoSinInternet,
        child: FloatingActionButton.extended(
          onPressed: conInternet ? _agregar : null,
          icon: const Icon(Icons.person_add),
          label: const Text('Agregar'),
        ),
      ),
      body: SafeArea(child: _cuerpo(vm, sync, conInternet)),
    );
  }

  Widget _cuerpo(
    EstudiantesLocalesViewModel vm,
    SincronizacionViewModel sync,
    bool conInternet,
  ) {
    if (vm.uiState == UiState.loading && vm.items.isEmpty && !sync.sincronizando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (vm.uiState == UiState.error) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(vm.errorMessage ?? 'Error'),
            const SizedBox(height: 12),
            FilledButton(onPressed: vm.cargar, child: const Text('Reintentar')),
          ],
        ),
      );
    }

    final hayEstado =
        sync.sincronizando || sync.pendientes > 0 || sync.resultado != null;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          children: [
            if (vm.desdeServidor)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Semantics(
                  liveRegion: true,
                  child: Row(
                    children: [
                      const Icon(Icons.cloud_outlined, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Datos del servidor. En el celular esta lista se guarda '
                          'y se puede ver sin internet.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (hayEstado)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: EstadoSincronizacion(sync: sync),
                  ),
                ),
              ),
            if (!conInternet)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Semantics(
                  liveRegion: true,
                  child: Row(
                    children: [
                      const Icon(Icons.wifi_off, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _avisoSinInternet,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: TextField(
                keyboardType: TextInputType.number,
                maxLength: 8,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Buscar por DNI',
                  prefixIcon: Icon(Icons.search),
                  counterText: '',
                ),
                onChanged: vm.buscarPorDni,
              ),
            ),
            if (vm.grados.isNotEmpty)
              SizedBox(
                height: 56,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('Todos'),
                        selected: vm.gradoSeleccionado == null,
                        onSelected: (_) => vm.filtrarPorGrado(null),
                      ),
                    ),
                    for (final grado in vm.grados)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text('$grado°'),
                          selected: vm.gradoSeleccionado == grado,
                          onSelected: (_) => vm.filtrarPorGrado(grado),
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(child: _lista(vm, conInternet)),
          ],
        ),
      ),
    );
  }

  Widget _lista(EstudiantesLocalesViewModel vm, bool conInternet) {
    if (vm.sinResultadosBusqueda) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No hay estudiantes con el DNI ${vm.busquedaDni}',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (vm.sinEstudiantes) {
      final filtrado = vm.gradoSeleccionado != null;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                filtrado
                    ? 'No hay estudiantes en ${vm.gradoSeleccionado}°'
                    : vm.desdeServidor
                        ? 'Todavía no tienes estudiantes registrados'
                        : 'Aún no importaste estudiantes',
                textAlign: TextAlign.center,
              ),
              if (!filtrado && vm.puedeImportar) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Importar Excel'),
                  onPressed: _importar,
                ),
              ],
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: vm.cargar,
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 88),
        itemCount: vm.items.length,
        itemBuilder: (context, i) {
          final e = vm.items[i];
          return _FilaEstudiante(
            estudiante: e,
            conInternet: conInternet,
            alEditar: () => _editar(e),
            alEliminar: () => _eliminar(e),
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
      title: const Text('Vincular por DNI'),
      content: Form(
        key: _formulario,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Escribe el DNI del estudiante que ya tiene cuenta en Booki '
              'y no tiene docente asignado.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _dni,
              autofocus: true,
              keyboardType: TextInputType.number,
              maxLength: 8,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'DNI'),
              validator: EstudiantesLocalesViewModel.validarDni,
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

class _FilaEstudiante extends StatelessWidget {
  const _FilaEstudiante({
    required this.estudiante,
    required this.conInternet,
    required this.alEditar,
    required this.alEliminar,
  });

  final EstudianteLocal estudiante;
  final bool conInternet;
  final VoidCallback alEditar;
  final VoidCallback alEliminar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final String? estado = estudiante.fueRechazado
        ? 'Rechazado: ${estudiante.rechazo}'
        : estudiante.syncPendiente
            ? 'Pendiente de sincronizar'
            : null;

    return ListTile(
      title: Text(estudiante.nombreCompleto),
      subtitle: Text(
        'DNI ${estudiante.dni} · ${estudiante.grado}°'
        '${estado == null ? '' : '\n$estado'}',
        style: estudiante.fueRechazado ? TextStyle(color: tema.colorScheme.error) : null,
      ),
      isThreeLine: estado != null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            estudiante.fueRechazado
                ? Icons.block
                : estudiante.syncPendiente
                    ? Icons.cloud_upload_outlined
                    : Icons.cloud_done,
            color: estudiante.fueRechazado
                ? tema.colorScheme.error
                : estudiante.syncPendiente
                    ? null
                    : Colors.green.shade700,
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: conInternet
                ? 'Editar'
                : EstudiantesLocalesScreen.avisoSinInternet,
            onPressed: conInternet ? alEditar : null,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: conInternet
                ? 'Eliminar'
                : EstudiantesLocalesScreen.avisoSinInternet,
            onPressed: conInternet ? alEliminar : null,
          ),
        ],
      ),
    );
  }
}
