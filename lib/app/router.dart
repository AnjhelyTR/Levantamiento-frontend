import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/libro.dart';
import '../viewmodels/biblioteca_viewmodel.dart';
import '../viewmodels/cuestionario_viewmodel.dart';
import '../viewmodels/descargas_viewmodel.dart';
import '../viewmodels/docente_form_viewmodel.dart';
import '../viewmodels/docentes_viewmodel.dart';
import '../viewmodels/estudiante_form_viewmodel.dart';
import '../viewmodels/estudiantes_locales_viewmodel.dart';
import '../viewmodels/estudiantes_viewmodel.dart';
import '../viewmodels/importar_estudiantes_viewmodel.dart';
import '../viewmodels/juegos_viewmodel.dart';
import '../viewmodels/lector_viewmodel.dart';
import '../viewmodels/libro_form_viewmodel.dart';
import '../viewmodels/materiales_viewmodel.dart';
import '../viewmodels/progreso_viewmodel.dart';
import '../views/auth/login_screen.dart';
import '../views/auth/registro_docente_screen.dart';
import '../views/auth/registro_screen.dart';
import '../views/biblioteca/biblioteca_screen.dart';
import '../views/cuestionario/cuestionario_screen.dart';
import '../views/descargas/descargas_screen.dart';
import '../views/docentes/docente_form_screen.dart';
import '../views/docentes/docentes_list_screen.dart';
import '../views/estudiantes/estudiante_form_screen.dart';
import '../views/estudiantes/estudiantes_list_screen.dart';
import '../views/estudiantes/estudiantes_locales_screen.dart';
import '../views/estudiantes/importar_estudiantes_screen.dart';
import '../views/home/home_screen.dart';
import '../views/juegos/juegos_screen.dart';
import '../views/lector/lector_screen.dart';
import '../views/libros/libro_form_screen.dart';
import '../views/materiales/materiales_screen.dart';
import '../views/progreso/progreso_screen.dart';

/// Ruta con su propio ViewModel (uno por pantalla).
MaterialPageRoute<dynamic> _con<T extends ChangeNotifier>(
  T Function() crear,
  Widget pantalla, {
  RouteSettings? settings,
}) {
  return MaterialPageRoute(
    settings: settings,
    builder: (_) =>
        ChangeNotifierProvider<T>(create: (_) => crear(), child: pantalla),
  );
}

Route<dynamic>? generarRuta(RouteSettings settings) {
  final argumentos = settings.arguments;

  switch (settings.name) {
    case '/login':
      return MaterialPageRoute(builder: (_) => const LoginScreen());
    case '/registro':
      return MaterialPageRoute(builder: (_) => const RegistroScreen());
    case '/registro-docente':
      return MaterialPageRoute(builder: (_) => const RegistroDocenteScreen());
    case '/home':
      return MaterialPageRoute(builder: (_) => const HomeScreen());

    // ── Estudiante ───────────────────────────────────────────────────────
    case '/biblioteca':
      return _con(BibliotecaViewModel.new, const BibliotecaScreen());
    case '/descargas':
      return _con(DescargasViewModel.new, const DescargasScreen());
    case '/lector':
      if (argumentos is Libro) {
        return _con(LectorViewModel.new, LectorScreen(libro: argumentos));
      }
      return MaterialPageRoute(builder: (_) => const HomeScreen());
    case '/cuestionario':
      if (argumentos is int) {
        return _con(
          CuestionarioViewModel.new,
          CuestionarioScreen(idLibro: argumentos),
        );
      }
      return MaterialPageRoute(builder: (_) => const HomeScreen());
    case '/juegos':
      return _con(JuegosViewModel.new, const JuegosScreen());
    case '/progreso':
      return _con(ProgresoViewModel.new, const ProgresoScreen());

    // ── Docente ──────────────────────────────────────────────────────────
    case '/materiales':
      return _con(MaterialesViewModel.new, const MaterialesScreen());
    case '/estudiantes':
      return _con(EstudiantesViewModel.new, const EstudiantesListScreen());
    case '/libro/form':
      return _con(LibroFormViewModel.new, const LibroFormScreen());
    case '/estudiantes/form':
      return _con(
        EstudianteFormViewModel.new,
        const EstudianteFormScreen(),
        settings: settings,
      );
    case '/estudiantes/importar':
      return _con(
        ImportarEstudiantesViewModel.new,
        const ImportarEstudiantesScreen(),
      );
    case '/estudiantes/locales':
      return _con(
        EstudiantesLocalesViewModel.new,
        const EstudiantesLocalesScreen(),
      );
    case '/docentes':
      return _con(DocentesViewModel.new, const DocentesListScreen());
    case '/docentes/form':
      return _con(
        DocenteFormViewModel.new,
        const DocenteFormScreen(),
        settings: settings,
      );
    default:
      return MaterialPageRoute(builder: (_) => const LoginScreen());
  }
}
