import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flame/text.dart';
import 'package:flutter/material.dart';

/// Resultado de una partida 2D: con él la pantalla cobra la partida (HUE10).
class ResultadoJuego {
  final int puntos;
  final bool gano;
  final String mensaje;

  const ResultadoJuego({
    required this.puntos,
    required this.gano,
    required this.mensaje,
  });
}

/// Colores de los minijuegos (misma paleta que `ColoresBooki`).
abstract final class ColoresJuego {
  static const fondo = Color(0xFFF7F8FC);
  static const primario = Color(0xFF5B6CFF);
  static const exito = Color(0xFF2BB673);
  static const alerta = Color(0xFFFF6B6B);
  static const texto = Color(0xFF1F2430);
  static const textoSecundario = Color(0xFF5A6072);
  static const tarjeta = Color(0xFFFFFFFF);
  static const recompensa = Color(0xFFFFC93C);
}

TextPaint estiloTexto(
  double tamano, {
  Color color = ColoresJuego.texto,
  FontWeight peso = FontWeight.w700,
}) =>
    TextPaint(
      style: TextStyle(fontSize: tamano, color: color, fontWeight: peso),
    );

/// Base de los minijuegos de Booki.
///
/// Cada juego lleva sus puntos y su tiempo, y llama a [terminar] una sola
/// vez: ahí se pausa el motor y se avisa a la pantalla con [alTerminar],
/// que es quien cobra la partida. Salir antes de terminar no cobra nada.
abstract class JuegoBooki extends FlameGame {
  JuegoBooki({required this.alTerminar, Random? azar})
      : azar = azar ?? Random();

  final void Function(ResultadoJuego resultado) alTerminar;
  final Random azar;

  int puntos = 0;
  bool terminado = false;

  @override
  Color backgroundColor() => ColoresJuego.fondo;

  void terminar({required bool gano, required String mensaje}) {
    if (terminado) return;
    terminado = true;
    pauseEngine();
    alTerminar(ResultadoJuego(puntos: puntos, gano: gano, mensaje: mensaje));
  }
}

/// Capa invisible del tamaño del juego que recibe toques y arrastres en
/// cualquier punto de la pantalla y los pasa al juego.
class SuperficieTactil extends PositionComponent
    with TapCallbacks, DragCallbacks {
  SuperficieTactil({this.alTocar, this.alArrastrar}) : super(priority: -1);

  final void Function(Vector2 posicion)? alTocar;
  final void Function(Vector2 desplazamiento)? alArrastrar;

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    this.size = size.clone();
  }

  @override
  void onTapDown(TapDownEvent event) => alTocar?.call(event.localPosition);

  @override
  void onDragUpdate(DragUpdateEvent event) {
    super.onDragUpdate(event);
    alArrastrar?.call(event.localDelta);
  }
}

/// Barra superior del juego: puntos, vidas y tiempo.
class Marcador extends PositionComponent {
  Marcador() : super(priority: 10);

  final _izquierda = TextComponent(textRenderer: estiloTexto(18));
  final _derecha = TextComponent(
    textRenderer: estiloTexto(18),
    anchor: Anchor.topRight,
  );

  @override
  Future<void> onLoad() async {
    addAll([_izquierda, _derecha]);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _izquierda.position = Vector2(16, 12);
    _derecha.position = Vector2(size.x - 16, 12);
  }

  void mostrar({required int puntos, required double segundos, int? vidas}) {
    _izquierda.text = 'Puntos: $puntos';
    final reloj = '${segundos.ceil().clamp(0, 999)} s';
    _derecha.text = vidas == null ? reloj : 'Vidas: $vidas · $reloj';
  }
}
