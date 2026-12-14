import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';

import 'juego_booki.dart';

/// Memoria: tarjetas boca abajo para emparejar cada palabra en MAYÚSCULAS
/// con la misma palabra en minúsculas. Se juega tocando las tarjetas.
///
/// 10 puntos por pareja y, al terminar a tiempo, 1 punto por cada segundo
/// que sobró. Termina al encontrar todas las parejas o a los 90 segundos.
class MemoriaGame extends JuegoBooki {
  MemoriaGame({required super.alTerminar, super.azar});

  static const banco = [
    'sol', 'mar', 'pez', 'oso', 'luz', 'pan', 'flor', 'gato', 'casa', 'libro',
  ];
  static const parejas = 6;
  static const duracion = 90.0;
  static const puntosPorPareja = 10;
  static const _columnas = 4;
  static const _segundosParaVoltear = 0.8;

  double tiempoRestante = duracion;
  int parejasEncontradas = 0;

  final List<_Tarjeta> _tarjetas = [];
  final List<_Tarjeta> _abiertas = [];
  double _esperaVoltear = 0;
  late final Marcador _marcador;

  @override
  Future<void> onLoad() async {
    _marcador = Marcador();
    add(_marcador);

    final palabras = (List<String>.from(banco)..shuffle(azar)).take(parejas);
    final cartas = <_Tarjeta>[
      for (final p in palabras) ...[
        _Tarjeta(clave: p, texto: p.toUpperCase(), alTocar: _tocar),
        _Tarjeta(clave: p, texto: p, alTocar: _tocar),
      ],
    ]..shuffle(azar);
    _tarjetas.addAll(cartas);
    addAll(cartas);
    _ubicar(size);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (isLoaded) _ubicar(size);
  }

  void _ubicar(Vector2 size) {
    final filas = (_tarjetas.length / _columnas).ceil();
    const margen = 12.0;
    const arriba = 56.0;
    final ancho = min(130.0, (size.x - margen * (_columnas + 1)) / _columnas);
    final alto = min(
      ancho * 1.25,
      (size.y - arriba - margen * (filas + 1)) / filas,
    );
    final totalAncho = ancho * _columnas + margen * (_columnas - 1);
    final inicioX = (size.x - totalAncho) / 2;
    for (var i = 0; i < _tarjetas.length; i++) {
      final fila = i ~/ _columnas;
      final columna = i % _columnas;
      _tarjetas[i]
        ..size = Vector2(ancho, max(40, alto))
        ..position = Vector2(
          inicioX + columna * (ancho + margen),
          arriba + margen + fila * (max(40, alto) + margen),
        );
    }
  }

  void _tocar(_Tarjeta tarjeta) {
    if (terminado || tarjeta.abierta || tarjeta.resuelta) return;
    if (_abiertas.length == 2) return; // esperando que se volteen
    tarjeta.abierta = true;
    _abiertas.add(tarjeta);
    if (_abiertas.length < 2) return;

    final [a, b] = _abiertas;
    if (a.clave == b.clave) {
      a.resuelta = b.resuelta = true;
      _abiertas.clear();
      parejasEncontradas++;
      puntos += puntosPorPareja;
      if (parejasEncontradas == parejas) {
        puntos += tiempoRestante.ceil();
        terminar(gano: true, mensaje: '¡Encontraste todas las parejas!');
      }
    } else {
      _esperaVoltear = _segundosParaVoltear;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (terminado) return;
    tiempoRestante -= dt;

    if (_abiertas.length == 2) {
      _esperaVoltear -= dt;
      if (_esperaVoltear <= 0) {
        for (final t in _abiertas) {
          t.abierta = false;
        }
        _abiertas.clear();
      }
    }

    _marcador.mostrar(puntos: puntos, segundos: tiempoRestante);
    if (tiempoRestante <= 0) {
      terminar(
        gano: parejasEncontradas > 0,
        mensaje: '¡Tiempo! Encontraste $parejasEncontradas de $parejas parejas',
      );
    }
  }
}

class _Tarjeta extends PositionComponent with TapCallbacks {
  _Tarjeta({required this.clave, required this.texto, required this.alTocar});

  final String clave;
  final String texto;
  final void Function(_Tarjeta) alTocar;

  bool abierta = false;
  bool resuelta = false;

  final _cara = TextComponent(anchor: Anchor.center);
  final _fondo = Paint();
  final _borde = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;

  @override
  Future<void> onLoad() async {
    _cara.text = texto;
    add(_cara);
  }

  @override
  void onTapDown(TapDownEvent event) => alTocar(this);

  static final _signo = estiloTexto(28, color: ColoresJuego.tarjeta);
  String _estiloAplicado = '';

  @override
  void update(double dt) {
    super.update(dt);
    // El estilo solo se recalcula si cambia el tamaño o se resolvió.
    final estilo = '${size.x.round()}-$resuelta';
    if (estilo != _estiloAplicado) {
      _estiloAplicado = estilo;
      _cara.textRenderer = estiloTexto(
        min(24, size.x / 4.5),
        color: resuelta ? ColoresJuego.exito : ColoresJuego.texto,
      );
    }
    _cara.position = size / 2;
    // Boca abajo no se ve la palabra.
    _cara.scale = (abierta || resuelta) ? Vector2.all(1) : Vector2.zero();
  }

  @override
  void render(Canvas canvas) {
    final visible = abierta || resuelta;
    _fondo.color = visible ? ColoresJuego.tarjeta : ColoresJuego.primario;
    _borde.color = resuelta ? ColoresJuego.exito : ColoresJuego.primario;
    final caja = RRect.fromRectAndRadius(size.toRect(), const Radius.circular(12));
    canvas.drawRRect(caja, _fondo);
    canvas.drawRRect(caja, _borde);
    if (!visible) _signo.render(canvas, '?', size / 2, anchor: Anchor.center);
  }
}
