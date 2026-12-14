import 'package:flutter/material.dart';

class IndicadorAvance extends StatelessWidget {
  final double porcentaje;
  final String detalle;
  const IndicadorAvance({
    super.key,
    required this.porcentaje,
    required this.detalle,
  });

  @override
  Widget build(BuildContext context) {
    final valor = porcentaje.clamp(0, 100).toDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Avance de lectura',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              '${valor.toStringAsFixed(1)} %',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        LinearProgressIndicator(
          value: valor / 100,
          minHeight: 10,
          borderRadius: BorderRadius.circular(8),
          semanticsLabel: 'Avance de lectura',
        semanticsValue: valor.toStringAsFixed(1),
        ),
        const SizedBox(height: 10),
        Text(detalle),
      ],
    );
  }
}

class EtiquetaNivel extends StatelessWidget {
  final String nivel;
  const EtiquetaNivel({super.key, required this.nivel});

  @override
  Widget build(BuildContext context) {
    final color = switch (nivel) {
      'alto' => Colors.green.shade800,
      'intermedio' => Colors.brown.shade700,
      _ => Colors.red.shade800,
    };
    return Chip(
      label: Text('Nivel $nivel'),
      labelStyle: TextStyle(color: color, fontWeight: FontWeight.w600),
      backgroundColor: color.withValues(alpha: .08),
    );
  }
}
