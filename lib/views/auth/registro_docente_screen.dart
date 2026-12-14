import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/institucion.dart';
import '../../services/institucion_service.dart';
import '../../viewmodels/auth_viewmodel.dart';

/// Registro del docente con correo de Gmail y contraseña (HUD01).
class RegistroDocenteScreen extends StatefulWidget {
  const RegistroDocenteScreen({super.key});

  @override
  State<RegistroDocenteScreen> createState() => _RegistroDocenteScreenState();
}

class _RegistroDocenteScreenState extends State<RegistroDocenteScreen> {
  final _nombresController = TextEditingController();
  final _apellidosController = TextEditingController();
  final _correoController = TextEditingController();
  final _contrasenaController = TextEditingController();
  final _confirmarController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _entrando = false; // evita navegar dos veces a /home
  List<Institucion> _instituciones = [];
  int? _idInstitucion;
  String? _errorInstituciones;

  @override
  void initState() {
    super.initState();
    _cargarInstituciones();
  }

  Future<void> _cargarInstituciones() async {
    try {
      final lista = await InstitucionService().fetchAll(estado: 'AC');
      if (!mounted) return;
      setState(() {
        _instituciones = lista;
        _errorInstituciones = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorInstituciones = 'No se pudieron cargar las instituciones');
    }
  }

  @override
  void dispose() {
    _nombresController.dispose();
    _apellidosController.dispose();
    _correoController.dispose();
    _contrasenaController.dispose();
    _confirmarController.dispose();
    super.dispose();
  }

  String? _requerido(String? valor) =>
      (valor == null || valor.trim().isEmpty) ? 'Este campo es obligatorio' : null;

  void _intentarRegistro() {
    if (!_formKey.currentState!.validate()) return;
    context.read<AuthViewModel>().registerDocente(
          nombres: _nombresController.text,
          apellidos: _apellidosController.text,
          correo: _correoController.text,
          contrasena: _contrasenaController.text,
          confirmarContrasena: _confirmarController.text,
          idInstitucion: _idInstitucion,
        );
  }

  Widget _campo(
    String etiqueta,
    TextEditingController controller, {
    required bool habilitado,
    required String? Function(String?) validator,
    bool oculto = false,
    TextInputType? teclado,
    String? pista,
    String? ayuda,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(etiqueta, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          enabled: habilitado,
          obscureText: oculto,
          // En los campos de contraseña `null` desactiva el autofill de Android
          // (la lista vacía, el valor por defecto, lo deja activo).
          enableSuggestions: !oculto,
          autofillHints: oculto ? null : const <String>[],
          keyboardType: teclado,
          decoration: InputDecoration(
            hintText: pista,
            helperText: ayuda,
            helperMaxLines: 2,
            errorMaxLines: 3,
          ),
          validator: validator,
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AuthViewModel>();
    final cargando = vm.uiState == UiState.loading;

    if (vm.uiState == UiState.success && vm.isAuthenticated && !_entrando) {
      _entrando = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.pushNamedAndRemoveUntil(context, '/home', (_) => false);
      });
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Crear cuenta de docente')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _campo('Nombres *', _nombresController,
                        habilitado: !cargando, validator: _requerido),
                    _campo('Apellidos *', _apellidosController,
                        habilitado: !cargando, validator: _requerido),
                    _campo(
                      'Correo de Gmail *',
                      _correoController,
                      habilitado: !cargando,
                      teclado: TextInputType.emailAddress,
                      pista: 'nombre@gmail.com',
                      validator: (valor) =>
                          AuthViewModel.correoValido(valor ?? '')
                              ? null
                              : 'El correo debe ser una cuenta de Gmail',
                    ),
                    _campo(
                      'Contraseña *',
                      _contrasenaController,
                      habilitado: !cargando,
                      oculto: true,
                      pista: 'Mínimo 8 caracteres',
                      ayuda: 'Al menos 8 caracteres, con una mayúscula, '
                          'una minúscula y un número',
                      validator: (valor) =>
                          AuthViewModel.contrasenaRegistroDocenteValida(valor ?? '')
                              ? null
                              : AuthViewModel.mensajeContrasenaRegistroDocente,
                    ),
                    _campo(
                      'Confirmar contraseña *',
                      _confirmarController,
                      habilitado: !cargando,
                      oculto: true,
                      validator: (valor) => valor == _contrasenaController.text
                          ? null
                          : 'Las contraseñas no coinciden',
                    ),
                    Text('Institución educativa *',
                        style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<int>(
                      initialValue: _idInstitucion,
                      isExpanded: true,
                      hint: Text(_errorInstituciones ?? 'Selecciona una institución'),
                      items: _instituciones
                          .map((i) => DropdownMenuItem(
                                value: i.idInstitucion,
                                child: Text(i.nombre, overflow: TextOverflow.ellipsis),
                              ))
                          .toList(),
                      onChanged: cargando
                          ? null
                          : (valor) => setState(() => _idInstitucion = valor),
                      validator: (valor) =>
                          valor == null ? 'Selecciona tu institución' : null,
                    ),
                    if (_errorInstituciones != null)
                      TextButton(
                        onPressed: _cargarInstituciones,
                        child: const Text('Reintentar'),
                      ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed: cargando ? null : _intentarRegistro,
                        child: cargando
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Crear cuenta'),
                      ),
                    ),
                    if (vm.errorMessage != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            vm.errorMessage!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
