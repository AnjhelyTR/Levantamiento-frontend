import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'juego_booki.dart';

/// Atrapa letras: caen letras y el estudiante mueve una canasta para atrapar,
/// en orden, las letras de la palabra que se muestra arriba.
///
/// Se mueve arrastrando en cualquier parte de la pantalla o con las flechas.
/// Una letra equivocada quita una vida. Termina a los 60 segundos o sin vidas.
class AtrapaLetrasGame extends JuegoBooki with KeyboardEvents {
  AtrapaLetrasGame({required super.alTerminar, super.azar});

  static const palabras = [
    'SOL', 'LUNA', 'LIBRO', 'GATO', 'CASA', 'FLOR', 'MESA', 'PATO',
    'NUBE', 'TREN', 'LEER', 'PERRO', 'ARBOL', 'CUENTO', 'ESCUELA',
  ];
  static const _abecedario = 'ABCDEFGHIJLMNOPRSTUVZ';
  static const duracion = 60.0;
  static const vidasIniciales = 3;
  static const puntosPorPalabra = 10;

  double tiempoRestante = duracion;
  int vidas = vidasIniciales;
  int palabrasFormadas = 0;
  String palabra = '';
  int siguiente = 0;

  double _proximaLetra = 0;
  double _direccionTeclado = 0;

  late final Marcador _marcador;
  late final TextComponent _objetivo;
  late final RectangleComponent _canasta;

  double get _velocidadCaida => 120 + (duracion - tiempoRestante) * 2.5;

  @override
  Future<void> onLoad() async {
    _marcador = Marcador();
    _objetivo = TextComponent(
      textRenderer: estiloTexto(28, color: ColoresJuego.primario),
      anchor: Anchor.topCenter,
      priority: 10,
    );
    _canasta = RectangleComponent(
      size: Vector2(110, 26),
      anchor: Anchor.center,
      paint: Paint()..color = ColoresJuego.primario,
    );
    addAll([
      SuperficieTactil(
        alArrastrar: (delta) => _moverCanasta(delta.x),
        alTocar: (punto) => _moverCanasta(punto.x - _canasta.x),
      ),
      _marcador,
      _objetivo,
      _canasta,
    ]);
    _nuevaPalabra();
    _ubicar(size);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (isLoaded) _ubicar(size);
  }

  void _ubicar(Vector2 size) {
    _objetivo.position = Vector2(size.x / 2, 44);
    _canasta.position = Vector2(
      _canasta.x == 0 ? size.x / 2 : _canasta.x.clamp(55, size.x - 55),
      size.y - 40,
    );
  }

  void _moverCanasta(double dx) {
    if (terminado) return;
    final mitad = _canasta.width / 2;
    _canasta.x = (_canasta.x + dx).clamp(mitad, max(mitad, size.x - mitad));
  }

  void _nuevaPalabra() {
    palabra = palabras[azar.nextInt(palabras.length)];
    siguiente = 0;
    _pintarObjetivo();
  }

  void _pintarObjetivo() {
    final letras = [
      for (var i = 0; i < palabra.length; i++) i < siguiente ? palabra[i] : '_',
    ];
    _objetivo.text = '${palabra.split('').join(' ')}\n${letras.join(' ')}';
  }

  void _soltarLetra() {
    // La mitad de las veces cae la letra que toca, para que siempre se pueda.
    final letra = azar.nextBool()
        ? palabra[siguiente]
        : _abecedario[azar.nextInt(_abecedario.length)];
    add(_LetraQueCae(
      letra: letra,
      position: Vector2(30 + azar.nextDouble() * max(1, size.x - 60), 110),
    ));
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (terminado) return;

    tiempoRestante -= dt;
    if (_direccionTeclado != 0) _moverCanasta(_direccionTeclado * 420 * dt);

    _proximaLetra -= dt;
    if (_proximaLetra <= 0) {
      _soltarLetra();
      _proximaLetra = max(0.45, 1.1 - (duracion - tiempoRestante) / 90);
    }

    final caja = _canasta.toRect();
    for (final letra in children.whereType<_LetraQueCae>().toList()) {
      letra.y += _velocidadCaida * dt;
      if (caja.overlaps(letra.toRect())) {
        letra.removeFromParent();
        _atrapar(letra.letra);
      } else if (letra.y > size.y + 30) {
        letra.removeFromParent();
      }
    }

    _marcador.mostrar(puntos: puntos, segundos: tiempoRestante, vidas: vidas);
    if (vidas <= 0) {
      terminar(
        gano: palabrasFormadas > 0,
        mensaje: 'Te quedaste sin vidas. Formaste $palabrasFormadas palabras',
      );
    } else if (tiempoRestante <= 0) {
      terminar(
        gano: palabrasFormadas > 0,
        mensaje: '¡Tiempo! Formaste $palabrasFormadas palabras',
      );
    }
  }

  void _atrapar(String letra) {
    if (letra == palabra[siguiente]) {
      siguiente++;
      puntos++;
      if (siguiente == palabra.length) {
        palabrasFormadas++;
        puntos += puntosPorPalabra;
        _nuevaPalabra();
      } else {
        _pintarObjetivo();
      }
    } else {
      vidas--;
    }
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    final izquierda = keysPressed.contains(LogicalKeyboardKey.arrowLeft);
    final derecha = keysPressed.contains(LogicalKeyboardKey.arrowRight);
    _direccionTeclado = (derecha ? 1 : 0) - (izquierda ? 1 : 0).toDouble();
    return izquierda || derecha ? KeyEventResult.handled : KeyEventResult.ignored;
  }
}

class _LetraQueCae extends CircleComponent {
  _LetraQueCae({required this.letra, required Vector2 position})
      : super(
          radius: 24,
          position: position,
          anchor: Anchor.center,
          paint: Paint()..color = ColoresJuego.tarjeta,
        );

  final String letra;

  @override
  Future<void> onLoad() async {
    add(CircleComponent(
      radius: 24,
      paint: Paint()
        ..color = ColoresJuego.primario
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    ));
    add(TextComponent(
      text: letra,
      textRenderer: estiloTexto(24),
      anchor: Anchor.center,
      position: Vector2.all(24),
    ));
  }
}
