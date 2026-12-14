
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'juego_booki.dart';

class PistaPalabra {
  final String pista;
  final String respuesta;
  final List<String> distractores;

  const PistaPalabra(this.pista, this.respuesta, this.distractores);
}

/// Adivina la palabra: arriba aparece una pista y bajan tres palabras, una
/// por carril. El personaje se cambia de carril para chocar con la palabra
/// correcta y esquivar las otras dos.
///
/// Se mueve tocando la mitad izquierda o derecha de la pantalla, deslizando
/// o con las flechas. Una palabra equivocada quita una vida. Termina al
/// responder todas las pistas o al quedarse sin vidas.
class AdivinaPalabraGame extends JuegoBooki with KeyboardEvents {
  AdivinaPalabraGame({required super.alTerminar, super.azar});

  static const pistas = [
    PistaPalabra('Animal que dice "miau"', 'GATO', ['PERRO', 'VACA']),
    PistaPalabra('Lo usamos para leer cuentos', 'LIBRO', ['PELOTA', 'CAMA']),
    PistaPalabra('Brilla en el cielo de día', 'SOL', ['LUNA', 'NUBE']),
    PistaPalabra('Fruta amarilla y alargada', 'PLATANO', ['FRESA', 'UVA']),
    PistaPalabra('Vive en el agua y tiene aletas', 'PEZ', ['LORO', 'OSO']),
    PistaPalabra('Lo contrario de frío', 'CALOR', ['HIELO', 'NIEVE']),
    PistaPalabra('Sirve para escribir en el cuaderno', 'LAPIZ', ['PLATO', 'SILLA']),
    PistaPalabra('Ave que repite lo que oye', 'LORO', ['GALLO', 'PATO']),
    PistaPalabra('Cae de las nubes cuando llueve', 'AGUA', ['ARENA', 'PIEDRA']),
    PistaPalabra('Lugar donde aprendemos', 'ESCUELA', ['PLAYA', 'TIENDA']),
    PistaPalabra('Tiene raíces, tronco y hojas', 'ARBOL', ['ROCA', 'RIO']),
    PistaPalabra('Número que va después del dos', 'TRES', ['CINCO', 'UNO']),
  ];
  static const rondas = 8;
  static const vidasIniciales = 3;
  static const puntosPorAcierto = 10;
  static const _carriles = 3;

  int vidas = vidasIniciales;
  int ronda = 0;
  int aciertos = 0;
  int carril = 1;
  double segundosJugados = 0;

  late final List<PistaPalabra> _orden;
  late final Marcador _marcador;
  late final TextComponent _pista;
  late final CircleComponent _personaje;
  final List<_BloquePalabra> _fila = [];
  double _filaY = 0;
  double _arrastre = 0;

  double get _anchoCarril => size.x / _carriles;
  double get _velocidad => 90 + ronda * 14.0;
  double get _personajeY => size.y - 60;

  double _centroCarril(int c) => _anchoCarril * c + _anchoCarril / 2;

  @override
  Future<void> onLoad() async {
    _orden = (List<PistaPalabra>.from(pistas)..shuffle(azar))
        .take(rondas)
        .toList();
    _marcador = Marcador();
    _pista = TextComponent(
      textRenderer: estiloTexto(20, color: ColoresJuego.primario),
      anchor: Anchor.topCenter,
      priority: 10,
    );
    _personaje = CircleComponent(
      radius: 26,
      anchor: Anchor.center,
      paint: Paint()..color = ColoresJuego.recompensa,
      priority: 5,
      children: [_Cara()],
    );
    addAll([
      SuperficieTactil(alTocar: _tocar, alArrastrar: _deslizar),
      _marcador,
      _pista,
      _personaje,
    ]);
    _ubicar(size);
    _nuevaRonda();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (isLoaded) _ubicar(size);
  }

  void _ubicar(Vector2 size) {
    _pista.position = Vector2(size.x / 2, 44);
    _personaje.position = Vector2(_centroCarril(carril), _personajeY);
    for (final bloque in _fila) {
      bloque
        ..size = Vector2(_anchoCarril - 16, 48)
        ..x = _centroCarril(bloque.carril);
    }
  }

  void _moverA(int nuevo) {
    if (terminado) return;
    carril = nuevo.clamp(0, _carriles - 1);
    _personaje.x = _centroCarril(carril);
  }

  void _tocar(Vector2 punto) =>
      _moverA(carril + (punto.x < _personaje.x ? -1 : 1));

  void _deslizar(Vector2 delta) {
    _arrastre += delta.x;
    if (_arrastre.abs() >= _anchoCarril / 2) {
      _moverA(carril + _arrastre.sign.toInt());
      _arrastre = 0;
    }
  }

  void _nuevaRonda() {
    for (final bloque in _fila) {
      bloque.removeFromParent();
    }
    _fila.clear();
    final actual = _orden[ronda];
    _pista.text = 'Pista ${ronda + 1} de $rondas:\n${actual.pista}';
    final palabras = [actual.respuesta, ...actual.distractores]..shuffle(azar);
    _filaY = 110;
    for (var c = 0; c < _carriles; c++) {
      final bloque = _BloquePalabra(
        palabra: palabras[c],
        correcta: palabras[c] == actual.respuesta,
        carril: c,
      )
        ..size = Vector2(_anchoCarril - 16, 48)
        ..position = Vector2(_centroCarril(c), _filaY);
      _fila.add(bloque);
      add(bloque);
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (terminado) return;
    segundosJugados += dt;

    _filaY += _velocidad * dt;
    for (final bloque in _fila) {
      bloque.y = _filaY;
    }

    if (_filaY >= _personajeY - 30) {
      final elegida = _fila.firstWhere((b) => b.carril == carril);
      if (elegida.correcta) {
        aciertos++;
        puntos += puntosPorAcierto;
      } else {
        vidas--;
      }
      ronda++;
      if (vidas <= 0) {
        terminar(
          gano: aciertos > 0,
          mensaje: 'Te quedaste sin vidas. Adivinaste $aciertos palabras',
        );
      } else if (ronda >= rondas) {
        terminar(
          gano: true,
          mensaje: '¡Bien! Adivinaste $aciertos de $rondas palabras',
        );
      } else {
        _nuevaRonda();
      }
    }
    _marcador.mostrar(puntos: puntos, segundos: segundosJugados, vidas: vidas);
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _moverA(carril - 1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      _moverA(carril + 1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }
}

/// Cara del personaje dibujada con figuras (un emoji no se ve igual en
/// todas las plataformas web).
class _Cara extends PositionComponent {
  _Cara() : super(size: Vector2.all(52));

  final _tinta = Paint()..color = ColoresJuego.texto;
  final _sonrisa = Paint()
    ..color = ColoresJuego.texto
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;

  @override
  void render(Canvas canvas) {
    canvas.drawCircle(const Offset(18, 21), 3.5, _tinta);
    canvas.drawCircle(const Offset(34, 21), 3.5, _tinta);
    canvas.drawArc(
      const Rect.fromLTWH(15, 22, 22, 16),
      0.3,
      2.5,
      false,
      _sonrisa,
    );
  }
}

class _BloquePalabra extends PositionComponent {
  _BloquePalabra({
    required this.palabra,
    required this.correcta,
    required this.carril,
  }) : super(anchor: Anchor.center);

  final String palabra;
  final bool correcta;
  final int carril;

  static final _texto = estiloTexto(20);
  final _fondo = Paint()..color = ColoresJuego.tarjeta;
  final _borde = Paint()
    ..color = ColoresJuego.primario
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;

  @override
  void render(Canvas canvas) {
    final caja = RRect.fromRectAndRadius(size.toRect(), const Radius.circular(12));
    canvas.drawRRect(caja, _fondo);
    canvas.drawRRect(caja, _borde);
    _texto.render(canvas, palabra, size / 2, anchor: Anchor.center);
  }
}
