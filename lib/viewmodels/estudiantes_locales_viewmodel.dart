import '../core/errors.dart';
import '../models/estudiante.dart';
import '../models/estudiante_local.dart';
import '../services/estudiante_service.dart';
import '../services/estudiantes_locales_service.dart';
import '../services/session_service.dart';
import 'base_viewmodel.dart';

export 'base_viewmodel.dart' show UiState;

/// Mis estudiantes por grado (HUD05).
///
/// - **Celular:** se lee de la tabla local (SQLite) y funciona **sin internet**.
///   El envío al servidor (HUD04) lo hace `SincronizacionViewModel`; esta lista
///   solo se vuelve a leer cuando ese envío termina.
/// - **Navegador (Chrome):** no hay SQLite, así que se muestran los datos **del
///   servidor** (los estudiantes del docente), filtrados por grado. Ahí la lista
///   necesita internet.
class EstudiantesLocalesViewModel extends BaseViewModel {
  final EstudiantesLocalesService _local;
  final SessionService _sesion;
  final EstudianteService _remoto;

  EstudiantesLocalesViewModel({
    EstudiantesLocalesService? local,
    SessionService? sesion,
    EstudianteService? remoto,
  })  : _local = local ?? EstudiantesLocalesService(),
        _sesion = sesion ?? SessionService(),
        _remoto = remoto ?? EstudianteService();

  /// Estudiantes del grado elegido (o todos), sin aplicar la búsqueda por DNI.
  List<EstudianteLocal> _delGrado = [];
  List<int> grados = [];

  /// Texto de la búsqueda por DNI (solo dígitos). Vacío = sin búsqueda.
  String busquedaDni = '';

  bool get hayBusqueda => busquedaDni.isNotEmpty;

  /// Lista que se muestra: el filtro por grado y la búsqueda por DNI se aplican
  /// sobre la lista local, sin usar la red.
  List<EstudianteLocal> get items => hayBusqueda
      ? _delGrado.where((e) => e.dni.contains(busquedaDni)).toList()
      : _delGrado;

  set items(List<EstudianteLocal> valor) => _delGrado = valor;

  /// Busca por DNI (coincidencia parcial) dentro de la lista local.
  void buscarPorDni(String texto) {
    final limpio = texto.replaceAll(RegExp(r'\D'), '');
    if (limpio == busquedaDni) return;
    busquedaDni = limpio;
    notifyListeners();
  }

  /// Agregar, editar y eliminar se hacen en el servidor: solo con internet.
  /// Devuelve el estudiante del servidor con ese DNI, o `null` si todavía no
  /// está allí (p. ej. sigue pendiente de sincronizar).
  Future<Estudiante?> buscarEnServidor(String dni) async {
    final lista = await _remoto.fetchAll(estado: 'AC');
    for (final e in lista) {
      if (e.dni == dni) return e;
    }
    return null;
  }

  /// Elimina (lógico) en el servidor y, solo si eso salió bien, quita la fila
  /// local. Si el servidor falla lanza la excepción y la lista no cambia.
  Future<void> eliminarEnServidor(Estudiante estudiante) async {
    await _remoto.delete(estudiante.idEstudiante);
    await _espejoLocal(() async {
      final id = await _idDocente();
      if (id != null) await _local.quitar(id, estudiante.dni);
    });
    await cargar();
  }

  /// Refleja en la lista local un estudiante que el servidor ya guardó
  /// (nuevo, editado o vinculado). Un estudiante inactivo sale de la lista.
  /// Solo se llama tras un éxito del servidor.
  Future<void> reflejarGuardado(Estudiante e) async {
    await _espejoLocal(() async {
      final id = await _idDocente();
      if (id == null) return;
      if (e.activo) {
        await _local.reflejarDelServidor(EstudianteLocal(
          idDocente: id,
          dni: e.dni,
          nombres: e.nombres,
          apellidos: e.apellidos,
          grado: e.idGrado,
          syncPendiente: false,
        ));
      } else {
        await _local.quitar(id, e.dni);
      }
    });
    await cargar();
  }

  /// null si el DNI es válido (exactamente 8 dígitos); si no, el mensaje.
  static String? validarDni(String? valor) {
    final dni = (valor ?? '').trim();
    if (dni.length != 8 || int.tryParse(dni) == null) {
      return 'El DNI debe tener 8 dígitos';
    }
    return null;
  }

  /// Vincula al docente un estudiante ya registrado y sin docente. El servidor
  /// aplica la regla (solo `id_docente` nulo) de forma atómica. Lanza
  /// [ApiException] con el mensaje que ve el docente; si falla no cambia nada.
  Future<Estudiante> vincularPorDni(String dni) async {
    final texto = dni.trim();
    final invalido = validarDni(texto);
    if (invalido != null) throw ApiException(400, invalido);
    final Estudiante estudiante;
    try {
      estudiante = await _remoto.vincular(texto);
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        throw const ApiException(404, 'No existe un estudiante con ese DNI');
      }
      if (e.statusCode == 409 && e.message.contains('otro docente')) {
        throw const ApiException(
          409,
          'Este estudiante ya está asignado a otro docente',
        );
      }
      rethrow;
    }
    await reflejarGuardado(estudiante);
    return estudiante;
  }

  /// El espejo local es secundario: si falla (el servidor ya guardó), la
  /// acción no se da por fallida.
  Future<void> _espejoLocal(Future<void> Function() accion) async {
    if (!_local.disponible) return;
    try {
      await accion();
    } catch (_) {}
  }

  /// `null` = todos los grados.
  int? gradoSeleccionado;
  int pendientes = 0;

  /// Lista completa traída del servidor (solo en el navegador); el filtro por
  /// grado se aplica sobre ella sin volver a pedirla.
  List<EstudianteLocal>? _delServidor;

  /// `true` cuando los datos vienen del servidor y no del celular.
  bool get desdeServidor => !_local.disponible;

  /// La importación desde Excel solo se puede guardar donde hay SQLite.
  bool get puedeImportar => _local.disponible;

  /// No hay ningún estudiante en el grado elegido (sin contar la búsqueda).
  bool get sinEstudiantes => uiState == UiState.success && _delGrado.isEmpty;

  /// Hay estudiantes, pero ninguno coincide con el DNI buscado.
  bool get sinResultadosBusqueda =>
      uiState == UiState.success && _delGrado.isNotEmpty && items.isEmpty;

  int get rechazados => items.where((e) => e.fueRechazado).length;

  Future<int?> _idDocente() async {
    final id = (await _sesion.readSession())?.idUsuario;
    return (id == null || id == 0) ? null : id;
  }

  /// Celular: lee la lista local (sin red). Navegador: pide la lista al servidor.
  Future<void> cargar() async {
    uiState = UiState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      if (desdeServidor) {
        await _cargarDelServidor();
      } else {
        await _cargarLocal();
      }
      uiState = UiState.success;
    } on ApiException catch (e) {
      errorMessage = e.statusCode == 0
          ? 'Sin conexión con el servidor. En el navegador esta lista necesita internet'
          : e.message;
      uiState = UiState.error;
    } on GuardadoLocalNoDisponible {
      errorMessage = 'Esta lista solo funciona en el celular';
      uiState = UiState.error;
    } catch (_) {
      errorMessage = desdeServidor
          ? 'No se pudo cargar la lista de estudiantes'
          : 'No se pudo leer la lista del celular';
      uiState = UiState.error;
    }
    notifyListeners();
  }

  Future<void> _cargarLocal() async {
    final idDocente = await _idDocente();
    if (idDocente == null) {
      items = [];
      grados = [];
      pendientes = 0;
      return;
    }
    grados = await _local.grados(idDocente);
    // Si el grado filtrado ya no existe (p. ej. tras reimportar), vuelve a "Todos".
    if (gradoSeleccionado != null && !grados.contains(gradoSeleccionado)) {
      gradoSeleccionado = null;
    }
    items = await _local.listar(idDocente, grado: gradoSeleccionado);
    pendientes = await _local.contarPendientes(idDocente);
  }

  /// El servidor ya devuelve solo los estudiantes del docente (token) y
  /// ordenados por apellidos y nombres; el grado es `id_grado`, igual que en la
  /// importación.
  Future<void> _cargarDelServidor() async {
    final lista = await _remoto.fetchAll(estado: 'AC');
    _delServidor = [
      for (final e in lista)
        EstudianteLocal(
          idDocente: e.idDocente ?? 0,
          dni: e.dni,
          nombres: e.nombres,
          apellidos: e.apellidos,
          grado: e.idGrado,
          syncPendiente: false, // ya están en el servidor
        ),
    ];
    pendientes = 0;
    _aplicarFiltroDelServidor();
  }

  void _aplicarFiltroDelServidor() {
    final todos = _delServidor ?? const <EstudianteLocal>[];
    grados = ({for (final e in todos) e.grado}.toList()..sort());
    if (gradoSeleccionado != null && !grados.contains(gradoSeleccionado)) {
      gradoSeleccionado = null;
    }
    items = gradoSeleccionado == null
        ? List.of(todos)
        : todos.where((e) => e.grado == gradoSeleccionado).toList();
  }

  /// Filtra por grado (`null` = todos). En el navegador reutiliza la lista ya
  /// descargada en vez de volver a pedirla al servidor.
  Future<void> filtrarPorGrado(int? grado) {
    gradoSeleccionado = grado;
    if (desdeServidor && _delServidor != null) {
      _aplicarFiltroDelServidor();
      notifyListeners();
      return Future.value();
    }
    return cargar();
  }
}
