/// Tablas `juego` y `estudiante_juego` (HUE10/11).
class Juego {
  final int idJuego;
  final String nombre;
  final int costoCopas;
  final int vecesJugadas;
  final int copasGastadas;
  final String? fechaUltimaPartida;
  final bool puedeJugar;

  const Juego({
    required this.idJuego,
    required this.nombre,
    required this.costoCopas,
    this.vecesJugadas = 0,
    this.copasGastadas = 0,
    this.fechaUltimaPartida,
    this.puedeJugar = false,
  });

  factory Juego.fromJson(Map<String, dynamic> json) => Juego(
        idJuego: json['id_juego'] as int? ?? 0,
        nombre: json['nombre'] as String? ?? '',
        costoCopas: json['costo_copas'] as int? ?? 0,
        vecesJugadas: json['veces_jugadas'] as int? ?? 0,
        copasGastadas: json['copas_gastadas'] as int? ?? 0,
        fechaUltimaPartida: json['fecha_ultima_partida'] as String?,
        puedeJugar: json['puede_jugar'] as bool? ?? false,
      );
}

/// Resultado de cobrar una partida (HUE10).
class Partida {
  final int idJuego;
  final String nombre;
  final int costoPagado;
  final int copasRestantes;
  final int vecesJugadas;
  final int copasGastadas;

  const Partida({
    required this.idJuego,
    required this.nombre,
    required this.costoPagado,
    required this.copasRestantes,
    required this.vecesJugadas,
    required this.copasGastadas,
  });

  factory Partida.fromJson(Map<String, dynamic> json) => Partida(
        idJuego: json['id_juego'] as int? ?? 0,
        nombre: json['nombre'] as String? ?? '',
        costoPagado: json['costo_pagado'] as int? ?? 0,
        copasRestantes: json['copas_restantes'] as int? ?? 0,
        vecesJugadas: json['veces_jugadas'] as int? ?? 0,
        copasGastadas: json['copas_gastadas'] as int? ?? 0,
      );
}
