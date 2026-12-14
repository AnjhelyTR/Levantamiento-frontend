import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/saldo_viewmodel.dart';
import '../../viewmodels/sincronizacion_viewmodel.dart';
import '../widgets/comunes.dart';

/// Pantalla de inicio: muestra las opciones según el rol de la sesión.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (context.read<AuthViewModel>().esDocente) {
        _sincronizarPendientes();
      } else {
        context.read<SaldoViewModel>().refrescar();
      }
    });
  }

  /// Al entrar como docente (p. ej. tras iniciar sesión con internet ya
  /// encendido) envía lo que haya quedado pendiente.
  Future<void> _sincronizarPendientes() async {
    final sync = context.read<SincronizacionViewModel>();
    await sync.refrescarPendientes();
    if (mounted && sync.pendientes > 0 && !sync.sinConexion) await sync.sincronizar();
  }

  Future<bool> _confirmarCierreConPendientes(int pendientes) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: const Text('¿Cerrar sesión?'),
        content: Text(
          'Tienes $pendientes '
          '${pendientes == 1 ? 'estudiante' : 'estudiantes'} sin enviar al '
          'servidor. Seguirán guardados en este dispositivo y se enviarán '
          'cuando vuelvas a iniciar sesión con internet.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogo, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogo, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    return confirmado == true && mounted;
  }

  Future<void> _cerrarSesion() async {
    final auth = context.read<AuthViewModel>();
    final saldo = context.read<SaldoViewModel>();
    final sync = context.read<SincronizacionViewModel>();
    // Si hay estudiantes sin enviar, se avisa que siguen guardados y se
    // enviarán al volver a iniciar sesión con internet.
    if (sync.pendientes > 0 && !await _confirmarCierreConPendientes(sync.pendientes)) {
      return;
    }
    await auth.logout();
    saldo.limpiar();
    await sync.refrescarPendientes(); // sin sesión de docente: 0 pendientes
    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
    }
  }

  Future<void> _ir(String ruta) async {
    await Navigator.pushNamed(context, ruta);
    if (mounted) context.read<SaldoViewModel>().refrescar();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AuthViewModel>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Booki'),
        actions: [
          if (!vm.esDocente) const ContadorCopas(),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Cerrar sesión',
            onPressed: _cerrarSesion,
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: vm.esDocente ? _docente(vm) : _estudiante(vm),
            ),
          ),
        ),
      ),
    );
  }

  Widget _saludo(String titulo, String detalle) {
    return Column(
      children: [
        const Icon(Icons.menu_book, size: 64, color: ColoresBooki.primario),
        const SizedBox(height: 12),
        Text(
          titulo,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          detalle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            color: ColoresBooki.textoSecundario,
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _estudiante(AuthViewModel vm) {
    final nombre = vm.sesion?.nombres ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _saludo(
          nombre.isEmpty ? '¡Hola!' : '¡Hola, $nombre!',
          '¿Qué quieres hacer hoy?',
        ),
        _Acceso(
          icono: Icons.local_library,
          titulo: 'Biblioteca',
          detalle: 'Busca libros nuevos para ti',
          alPulsar: () => _ir('/biblioteca'),
        ),
        _Acceso(
          icono: Icons.auto_stories,
          titulo: 'Mis libros',
          detalle: 'Lee tus libros, también sin internet',
          alPulsar: () => _ir('/descargas'),
        ),
        _Acceso(
          icono: Icons.sports_esports,
          titulo: 'Juegos',
          detalle: 'Usa tus copas para jugar',
          alPulsar: () => _ir('/juegos'),
        ),
        _Acceso(
          icono: Icons.emoji_events,
          colorIcono: ColoresBooki.recompensa,
          titulo: 'Mi progreso',
          detalle: 'Mira tus copas y lo que has leído',
          alPulsar: () => _ir('/progreso'),
        ),
      ],
    );
  }

  Widget _docente(AuthViewModel vm) {
    final sync = context.watch<SincronizacionViewModel>();
    final detalleLista = sync.pendientes == 0
        ? (kIsWeb
            ? 'Consulta tu lista por grado'
            : 'Consulta tu lista, también sin internet')
        : '${sync.pendientes} pendientes de sincronizar'
            '${sync.sinConexion ? ' · sin internet' : ''}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _saludo(
          vm.nombre.isEmpty ? 'Bienvenido a Booki' : vm.nombre,
          'Docente · ${vm.correo ?? ''}',
        ),
        _Acceso(
          icono: Icons.category,
          titulo: 'Materiales de enseñanza',
          detalle: 'Tipos de texto y sus categorías',
          alPulsar: () => Navigator.pushNamed(context, '/materiales'),
        ),
        _Acceso(
          icono: Icons.upload_file,
          titulo: 'Importar estudiantes',
          detalle: 'Sube tu Excel, también sin internet',
          alPulsar: () => Navigator.pushNamed(context, '/estudiantes/importar'),
        ),
        _Acceso(
          icono: Icons.groups,
          titulo: 'Mis estudiantes',
          detalle: detalleLista,
          alPulsar: () => Navigator.pushNamed(context, '/estudiantes/locales'),
        ),
        _Acceso(
          icono: Icons.badge,
          titulo: 'Gestionar docentes',
          detalle: 'Edita o elimina tu cuenta de docente',
          alPulsar: () => Navigator.pushNamed(context, '/docentes'),
        ),
        _Acceso(
          icono: Icons.library_add,
          titulo: 'Agregar libro',
          detalle: 'Sube un PDF o pega un texto largo',
          alPulsar: () => Navigator.pushNamed(context, '/libro/form'),
        ),
      ],
    );
  }
}

/// Acceso grande (objetivo táctil amplio) a una sección de la app.
class _Acceso extends StatelessWidget {
  const _Acceso({
    required this.icono,
    required this.titulo,
    required this.detalle,
    required this.alPulsar,
    this.colorIcono = ColoresBooki.primario,
  });

  final IconData icono;
  final String titulo;
  final String detalle;
  final VoidCallback alPulsar;
  final Color colorIcono;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: alPulsar,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(icono, size: 40, color: colorIcono),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titulo,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(detalle, style: const TextStyle(fontSize: 14)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
