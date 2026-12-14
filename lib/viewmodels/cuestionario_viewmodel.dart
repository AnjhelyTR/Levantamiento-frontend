import '../core/errors.dart';
import '../models/cuestionario.dart';
import '../services/cuestionario_service.dart';
import '../services/libro_service.dart';
import 'base_viewmodel.dart';

export 'base_viewmodel.dart' show UiState;

/// Cuestionario al terminar un libro (HUE06) y sus 5 copas la primera vez
/// que se completa (HUE08).
class CuestionarioViewModel extends BaseViewModel {
  final LibroService _libroService;
  final CuestionarioService _service;

  CuestionarioViewModel({
    LibroService? libroService,
    CuestionarioService? service,
  })  : _libroService = libroService ?? LibroService(),
        _service = service ?? CuestionarioService();

  Cuestionario? cuestionario;
  CuestionarioResultado? resultado;
  int indice = 0;
  bool enviando = false;

  /// id_pregunta → id_opcion elegida.
  final Map<int, int> respuestas = {};

  List<Pregunta> get preguntas => cuestionario?.preguntas ?? const [];

  Pregunta? get preguntaActual =>
      indice < preguntas.length ? preguntas[indice] : null;

  bool get esUltima => indice >= preguntas.length - 1;

  bool get todasRespondidas =>
      preguntas.isNotEmpty && respuestas.length == preguntas.length;

  String get textoProgreso => 'Pregunta ${indice + 1} de ${preguntas.length}';

  int? opcionElegida(Pregunta pregunta) => respuestas[pregunta.idPregunta];

  Future<void> cargar(int idLibro) async {
    resultado = null;
    respuestas.clear();
    indice = 0;
    await ejecutar(
      () async => cuestionario = await _libroService.cuestionario(idLibro),
      errorGenerico: 'No se pudo cargar el cuestionario',
    );
  }

  void elegir(Pregunta pregunta, Opcion opcion) {
    respuestas[pregunta.idPregunta] = opcion.idOpcion;
    notifyListeners();
  }

  void siguiente() {
    if (!esUltima) {
      indice++;
      notifyListeners();
    }
  }

  void anterior() {
    if (indice > 0) {
      indice--;
      notifyListeners();
    }
  }

  /// Envía las respuestas; el servidor cuenta los aciertos y da las copas.
  Future<bool> enviar() async {
    final actual = cuestionario;
    if (actual == null || enviando) return false;
    if (!todasRespondidas) {
      errorMessage = 'Responde todas las preguntas antes de terminar';
      notifyListeners();
      return false;
    }
    enviando = true;
    errorMessage = null;
    notifyListeners();
    try {
      resultado = await _service.responder(actual.idCuestionario, respuestas);
      return true;
    } on ApiException catch (e) {
      errorMessage = e.message;
    } catch (_) {
      errorMessage = 'No se pudo enviar el cuestionario';
    } finally {
      enviando = false;
      notifyListeners();
    }
    return false;
  }
}
