import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/docente_form_viewmodel.dart';

class DocenteFormScreen extends StatefulWidget {
  const DocenteFormScreen({super.key});

  @override
  State<DocenteFormScreen> createState() => _DocenteFormScreenState();
}

class _DocenteFormScreenState extends State<DocenteFormScreen> {
  final _nombresController = TextEditingController();
  final _apellidosController = TextEditingController();
  final _correoController = TextEditingController();
  final _contrasenaController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  int? _idInstitucion;
  String _estado = 'AC';
  bool _datosCargados = false;
  bool _iniciado = false;

  @override
  void dispose() {
    _nombresController.dispose();
    _apellidosController.dispose();
    _correoController.dispose();
    _contrasenaController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_iniciado) return;
    _iniciado = true;
    final idArg = ModalRoute.of(context)?.settings.arguments;
    final vm = context.read<DocenteFormViewModel>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) vm.iniciar(id: idArg is int ? idArg : null);
    });
  }

  void _rellenar(DocenteFormViewModel vm) {
    if (_datosCargados || vm.docente == null) return;
    final d = vm.docente!;
    _nombresController.text = d.nombres;
    _apellidosController.text = d.apellidos;
    _correoController.text = d.correo;
    _estado = d.estado;
    _idInstitucion = d.idInstitucion;
    _datosCargados = true;
  }

  String? _requerido(String? valor) =>
      (valor == null || valor.trim().isEmpty) ? 'Este campo es obligatorio' : null;

  Future<void> _guardar(DocenteFormViewModel vm) async {
    if (!_formKey.currentState!.validate()) return;

    final exito = await vm.guardar(
      nombres: _nombresController.text,
      apellidos: _apellidosController.text,
      correo: _correoController.text,
      contrasena: _contrasenaController.text,
      idInstitucion: _idInstitucion,
      estado: vm.esEdicion ? _estado : null,
    );

    if (!mounted) return;
    if (exito) {
      Navigator.pop(context, true);
    } else if (vm.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(vm.errorMessage!)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DocenteFormViewModel>();
    final idArg = ModalRoute.of(context)?.settings.arguments;

    if (vm.esEdicion) _rellenar(vm);

    final cargandoDatosIniciales = vm.uiState == UiState.loading &&
        vm.instituciones.isEmpty &&
        !(idArg is int && _datosCargados);
    final errorInicial = vm.uiState == UiState.error &&
        vm.instituciones.isEmpty &&
        !vm.esEdicion;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          idArg is int ? 'Editar docente' : 'Nuevo docente',
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: cargandoDatosIniciales
                  ? const Center(child: CircularProgressIndicator())
                  : errorInicial
                      ? _errorCarga(context, vm, idArg)
                      : _formulario(context, vm),
            ),
          ),
        ),
      ),
    );
  }

  Widget _errorCarga(BuildContext context, DocenteFormViewModel vm, Object? idArg) {
    return Column(
      children: [
        Text(
          vm.errorMessage ?? 'Error',
          textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => vm.iniciar(id: idArg is int ? idArg : null),
          child: const Text('Reintentar'),
        ),
      ],
    );
  }

  Widget _formulario(BuildContext context, DocenteFormViewModel vm) {
    final cargando = vm.uiState == UiState.loading;
    final etiqueta = Theme.of(context).textTheme.bodyMedium;

    // Si la institución del docente ya no está activa, se conserva visible.
    final ids = vm.instituciones.map((i) => i.idInstitucion).toSet();
    final seleccionFuera = _idInstitucion != null && !ids.contains(_idInstitucion);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Nombres *', style: etiqueta),
          const SizedBox(height: 8),
          TextFormField(
            controller: _nombresController,
            enabled: !cargando,
            decoration: const InputDecoration(hintText: 'Nombres'),
            validator: _requerido,
          ),
          const SizedBox(height: 16),
          Text('Apellidos *', style: etiqueta),
          const SizedBox(height: 8),
          TextFormField(
            controller: _apellidosController,
            enabled: !cargando,
            decoration: const InputDecoration(hintText: 'Apellidos'),
            validator: _requerido,
          ),
          const SizedBox(height: 16),
          Text('Correo de Gmail *', style: etiqueta),
          const SizedBox(height: 8),
          TextFormField(
            controller: _correoController,
            enabled: !cargando,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(hintText: 'nombre@gmail.com'),
            validator: (valor) => AuthViewModel.correoValido(valor?.trim() ?? '')
                ? null
                : 'El correo debe ser una cuenta de Gmail',
          ),
          const SizedBox(height: 16),
          Text(
            vm.esEdicion
                ? 'Contraseña (vacío = no cambiar)'
                : 'Contraseña (mínimo 6 caracteres) *',
            style: etiqueta,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _contrasenaController,
            enabled: !cargando,
            obscureText: true,
            enableSuggestions: false,
            autofillHints: null,
            decoration: InputDecoration(
              hintText: vm.esEdicion
                  ? 'Déjalo vacío para no cambiarla'
                  : 'Mínimo 6 caracteres',
            ),
            validator: (valor) {
              if (vm.esEdicion && (valor == null || valor.isEmpty)) return null;
              return AuthViewModel.contrasenaDocenteValida(valor ?? '')
                  ? null
                  : 'La contraseña debe tener al menos 6 caracteres';
            },
          ),
          const SizedBox(height: 16),
          Text('Institución educativa *', style: etiqueta),
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            validator: (valor) => valor == null ? 'Selecciona una institución' : null,
            initialValue: _idInstitucion,
            hint: const Text('Selecciona una institución'),
            isExpanded: true,
            items: [
              if (seleccionFuera)
                DropdownMenuItem(
                  value: _idInstitucion,
                  child: Text('Institución #$_idInstitucion'),
                ),
              ...vm.instituciones.map(
                (i) => DropdownMenuItem(
                  value: i.idInstitucion,
                  child: Text(i.nombre, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
            onChanged: cargando ? null : (valor) => setState(() => _idInstitucion = valor),
          ),
          if (vm.esEdicion) ...[
            const SizedBox(height: 16),
            Text('Estado', style: etiqueta),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'AC', label: Text('Activo')),
                ButtonSegment(value: 'IN', label: Text('Inactivo')),
              ],
              selected: {_estado},
              onSelectionChanged: cargando
                  ? null
                  : (seleccion) => setState(() => _estado = seleccion.first),
            ),
          ],
          const SizedBox(height: 24),
          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: cargando ? null : () => _guardar(vm),
              child: cargando
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Guardar'),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
