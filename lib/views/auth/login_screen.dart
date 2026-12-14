import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../viewmodels/auth_viewmodel.dart';

/// Inicio de sesión: estudiante con DNI y clave (HUE01) o docente con correo
/// de Gmail y contraseña (HUD01).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _dniController = TextEditingController();
  final _claveController = TextEditingController();
  final _correoController = TextEditingController();
  final _contrasenaController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _esDocente = false;
  bool _entrando = false; // evita navegar dos veces a /home

  @override
  void dispose() {
    _dniController.dispose();
    _claveController.dispose();
    _correoController.dispose();
    _contrasenaController.dispose();
    super.dispose();
  }

  void _intentarLogin() {
    if (!_formKey.currentState!.validate()) return;
    final vm = context.read<AuthViewModel>();
    if (_esDocente) {
      vm.loginDocente(
        correo: _correoController.text.trim(),
        contrasena: _contrasenaController.text,
      );
    } else {
      vm.login(
        dni: _dniController.text.trim(),
        clave: _claveController.text.trim(),
      );
    }
  }

  String? _validarDni(String? valor) =>
      AuthViewModel.dniValido(valor?.trim() ?? '')
          ? null
          : 'El DNI debe tener 8 dígitos';

  String? _validarClave(String? valor) =>
      AuthViewModel.claveValida(valor?.trim() ?? '')
          ? null
          : 'La clave debe tener 8 dígitos';

  String? _validarCorreo(String? valor) =>
      AuthViewModel.correoValido(valor ?? '')
          ? null
          : 'Escribe tu correo de Gmail';

  String? _validarContrasena(String? valor) =>
      (valor ?? '').isEmpty ? 'Escribe tu contraseña' : null;

  List<Widget> _camposEstudiante(bool cargando) => [
        Text('DNI', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 8),
        TextFormField(
          controller: _dniController,
          enabled: !cargando,
          keyboardType: TextInputType.number,
          maxLength: 8,
          decoration: const InputDecoration(
            hintText: '8 dígitos',
            counterText: '',
          ),
          validator: _validarDni,
        ),
        const SizedBox(height: 16),
        Text('Clave', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 8),
        TextFormField(
          controller: _claveController,
          enabled: !cargando,
          keyboardType: TextInputType.number,
          maxLength: 8,
          obscureText: true,
          enableSuggestions: false,
          autofillHints: null,
          decoration: const InputDecoration(
            hintText: '8 dígitos',
            counterText: '',
          ),
          validator: _validarClave,
        ),
      ];

  List<Widget> _camposDocente(bool cargando) => [
        Text('Correo de Gmail', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 8),
        TextFormField(
          controller: _correoController,
          enabled: !cargando,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(hintText: 'nombre@gmail.com'),
          validator: _validarCorreo,
        ),
        const SizedBox(height: 16),
        Text('Contraseña', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 8),
        TextFormField(
          controller: _contrasenaController,
          enabled: !cargando,
          obscureText: true,
          enableSuggestions: false,
          autofillHints: null,
          decoration: const InputDecoration(hintText: 'Tu contraseña'),
          validator: _validarContrasena,
        ),
      ];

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

    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(Icons.menu_book, size: 64, color: colorScheme.primary),
                    const SizedBox(height: 8),
                    Text(
                      'Booki',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Iniciar sesión',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 24),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(
                          value: false,
                          icon: Icon(Icons.child_care),
                          label: Text('Estudiante'),
                        ),
                        ButtonSegment(
                          value: true,
                          icon: Icon(Icons.school),
                          label: Text('Docente'),
                        ),
                      ],
                      selected: {_esDocente},
                      onSelectionChanged: cargando
                          ? null
                          : (seleccion) {
                              vm.limpiarError();
                              setState(() => _esDocente = seleccion.first);
                            },
                    ),
                    const SizedBox(height: 24),
                    ...(_esDocente
                        ? _camposDocente(cargando)
                        : _camposEstudiante(cargando)),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed: cargando ? null : _intentarLogin,
                        child: cargando
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Iniciar sesión'),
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
                            style: TextStyle(color: colorScheme.error),
                          ),
                        ),
                      ),
                    const SizedBox(height: 32),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '¿No tienes cuenta?',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        TextButton(
                          onPressed: cargando
                              ? null
                              : () => Navigator.pushNamed(
                                    context,
                                    _esDocente
                                        ? '/registro-docente'
                                        : '/registro',
                                  ),
                          child: const Text('Crear cuenta'),
                        ),
                      ],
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
