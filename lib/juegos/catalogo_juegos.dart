import 'package:flutter/material.dart';

import 'adivina_palabra_game.dart';
import 'atrapa_letras_game.dart';
import 'juego_booki.dart';
import 'memoria_game.dart';

/// Minijuego 2D jugable asociado a un registro de la tabla `juego`.
class MinijuegoInfo {
  final String descripcion;
  final IconData icono;
  final JuegoBooki Function(void Function(ResultadoJuego) alTerminar) crear;

  const MinijuegoInfo({
    required this.descripcion,
    required this.icono,
    required this.crear,
  });
}

/// Minijuegos por `juego.id_juego` (los 3 registros sembrados en
/// `backend/repositories/semillas.py`: 1 Rompecabezas, 2 Memoria,
/// 3 Adivina la palabra). Un id sin minijuego no se puede jugar ni cobrar.
final Map<int, MinijuegoInfo> catalogoMinijuegos = {
  1: MinijuegoInfo(
    descripcion: 'Mueve la canasta y atrapa las letras para armar la palabra',
    icono: Icons.abc,
    crear: (alTerminar) => AtrapaLetrasGame(alTerminar: alTerminar),
  ),
  2: MinijuegoInfo(
    descripcion: 'Encuentra las parejas: MAYÚSCULAS con minúsculas',
    icono: Icons.style,
    crear: (alTerminar) => MemoriaGame(alTerminar: alTerminar),
  ),
  3: MinijuegoInfo(
    descripcion: 'Lee la pista y choca con la palabra correcta',
    icono: Icons.directions_run,
    crear: (alTerminar) => AdivinaPalabraGame(alTerminar: alTerminar),
  ),
};

MinijuegoInfo? minijuegoDe(int idJuego) => catalogoMinijuegos[idJuego];
