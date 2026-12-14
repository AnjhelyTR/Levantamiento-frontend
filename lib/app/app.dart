import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../viewmodels/saldo_viewmodel.dart';
import '../viewmodels/sincronizacion_viewmodel.dart';
import 'router.dart';

/// Colores de la guía de UX (docs/specs/04-ux-ui/ux-ui-guidelines.md §2).
class ColoresBooki {
  static const primario = Color(0xFF5B6CFF);
  static const recompensa = Color(0xFFFFC93C); // solo copas y logros
  static const exito = Color(0xFF2BB673);
  static const alerta = Color(0xFFFF6B6B);
  static const fondo = Color(0xFFF7F8FC);
  static const texto = Color(0xFF1F2430);
  static const textoSecundario = Color(0xFF5A6072);
}

ThemeData temaBooki() {
  final esquema = ColorScheme.fromSeed(
    seedColor: ColoresBooki.primario,
    primary: ColoresBooki.primario,
    surface: Colors.white,
  );
  final forma = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  const textoBoton = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);

  return ThemeData(
    useMaterial3: true,
    colorScheme: esquema,
    scaffoldBackgroundColor: ColoresBooki.fondo,
    appBarTheme: const AppBarTheme(
      backgroundColor: ColoresBooki.primario,
      foregroundColor: Colors.white,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: forma,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: forma,
        textStyle: textoBoton,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: forma,
        textStyle: textoBoton,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

class BookiApp extends StatefulWidget {
  const BookiApp({super.key});

  @override
  State<BookiApp> createState() => _BookiAppState();
}

class _BookiAppState extends State<BookiApp> {
  final AuthViewModel _authViewModel = AuthViewModel();
  final SaldoViewModel _saldoViewModel = SaldoViewModel();
  final SincronizacionViewModel _sincronizacionViewModel = SincronizacionViewModel();
  final _navegador = GlobalKey<NavigatorState>();
  final _mensajes = GlobalKey<ScaffoldMessengerState>();
  bool _listo = false;

  @override
  void initState() {
    super.initState();
    ApiClient.alSesionInvalida = _alSesionInvalida;
    _iniciar();
  }

  /// El servidor respondió 401 estando en línea: la sesión ya no vale. Se pasa
  /// al inicio de sesión (sin red esto nunca ocurre).
  Future<void> _alSesionInvalida() async {
    if (!await _authViewModel.cerrarPorSesionInvalida()) return;
    _saldoViewModel.limpiar();
    await _sincronizacionViewModel.refrescarPendientes();
    _navegador.currentState?.pushNamedAndRemoveUntil('/login', (_) => false);
    _mensajes.currentState?.showSnackBar(
      const SnackBar(content: Text('Tu sesión terminó. Inicia sesión de nuevo')),
    );
  }

  Future<void> _iniciar() async {
    // Abre con la sesión guardada, sin llamar al servidor ni exigir internet.
    await _authViewModel.restoreSession();
    if (mounted) setState(() => _listo = true);
    // Vigila la conexión durante toda la app: al volver la red envía los
    // estudiantes importados que sigan pendientes (HUD04).
    await _sincronizacionViewModel.iniciar();
  }

  @override
  void dispose() {
    ApiClient.alSesionInvalida = null;
    _authViewModel.dispose();
    _saldoViewModel.dispose();
    _sincronizacionViewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_listo) {
      return MaterialApp(
        theme: temaBooki(),
        home: const Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthViewModel>.value(value: _authViewModel),
        ChangeNotifierProvider<SaldoViewModel>.value(value: _saldoViewModel),
        ChangeNotifierProvider<SincronizacionViewModel>.value(
          value: _sincronizacionViewModel,
        ),
      ],
      child: MaterialApp(
        title: 'Booki',
        debugShowCheckedModeBanner: false,
        theme: temaBooki(),
        navigatorKey: _navegador,
        scaffoldMessengerKey: _mensajes,
        builder: (context, child) => _ConAvisoSinConexion(child: child!),
        onGenerateRoute: generarRuta,
        initialRoute: _authViewModel.isAuthenticated ? '/home' : '/login',
      ),
    );
  }
}

/// Franja "Sin conexión" arriba de cualquier pantalla. Solo avisa: no bloquea
/// ni reemplaza la pantalla.
class _ConAvisoSinConexion extends StatelessWidget {
  const _ConAvisoSinConexion({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sinConexion =
        context.select<SincronizacionViewModel, bool>((s) => s.sinConexion);
    return Column(
      children: [
        if (sinConexion)
          Semantics(
            liveRegion: true,
            child: Material(
              color: ColoresBooki.textoSecundario,
              child: SafeArea(
                bottom: false,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Row(
                    children: [
                      Icon(Icons.wifi_off, size: 16, color: Colors.white),
                      SizedBox(width: 8),
                      Text(
                        'Sin conexión',
                        style: TextStyle(color: Colors.white, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        Expanded(
          key: const ValueKey('contenido'),
          child: MediaQuery.removePadding(
            context: context,
            removeTop: sinConexion, // la franja ya cubre la barra de estado
            child: child,
          ),
        ),
      ],
    );
  }
}
