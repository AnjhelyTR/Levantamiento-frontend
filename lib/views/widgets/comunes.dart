import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../viewmodels/saldo_viewmodel.dart';

/// Contador de copas para la AppBar de las pantallas del estudiante.
class ContadorCopas extends StatelessWidget {
  const ContadorCopas({super.key});

  @override
  Widget build(BuildContext context) {
    final copas = context.watch<SaldoViewModel>().copas;
    final texto = copas?.toString() ?? '–';
    return Semantics(
      label: copas == null ? 'Tus copas' : 'Tienes $copas copas',
      child: Padding(
        padding: const EdgeInsets.only(right: 16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.emoji_events, color: ColoresBooki.recompensa),
            const SizedBox(width: 4),
            ExcludeSemantics(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: Text(
                  texto,
                  key: ValueKey(texto),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Indicador de cupo tipo "7 de 10 libros descargados" con barra.
class IndicadorCupo extends StatelessWidget {
  const IndicadorCupo({
    super.key,
    required this.descargasActivas,
    required this.limiteDescargas,
  });

  final int descargasActivas;
  final int limiteDescargas;

  @override
  Widget build(BuildContext context) {
    final lleno = descargasActivas >= limiteDescargas;
    final color = lleno ? ColoresBooki.alerta : ColoresBooki.primario;
    final avance =
        limiteDescargas == 0 ? 0.0 : descargasActivas / limiteDescargas;
    return Semantics(
      label: '$descargasActivas de $limiteDescargas libros descargados',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(lleno ? Icons.error_outline : Icons.download_done,
                    size: 20, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '$descargasActivas de $limiteDescargas libros descargados',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: avance.clamp(0.0, 1.0),
                minHeight: 10,
                color: color,
                backgroundColor: color.withValues(alpha: 0.15),
              ),
            ),
            if (lleno)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Límite de $limiteDescargas libros. Quita uno para descargar otro',
                  style:
                      const TextStyle(fontSize: 14, color: ColoresBooki.texto),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Estado de carga: nunca una pantalla en blanco.
class EstadoCarga extends StatelessWidget {
  const EstadoCarga({super.key, this.texto = 'Cargando…'});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(texto, style: const TextStyle(fontSize: 16)),
        ],
      ),
    );
  }
}

/// Estado de error o vacío: ícono, mensaje y una salida.
class EstadoMensaje extends StatelessWidget {
  const EstadoMensaje({
    super.key,
    required this.icono,
    required this.mensaje,
    this.textoBoton,
    this.alPulsar,
  });

  /// Error con botón "Reintentar".
  const EstadoMensaje.error({
    super.key,
    required this.mensaje,
    required VoidCallback alReintentar,
  })  : icono = Icons.cloud_off,
        textoBoton = 'Reintentar',
        alPulsar = alReintentar;

  final IconData icono;
  final String mensaje;
  final String? textoBoton;
  final VoidCallback? alPulsar;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 64, color: ColoresBooki.textoSecundario),
            const SizedBox(height: 16),
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18),
            ),
            if (textoBoton != null && alPulsar != null) ...[
              const SizedBox(height: 20),
              SizedBox(
                width: 320,
                child: FilledButton(
                  onPressed: alPulsar,
                  child: Text(textoBoton!),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum TipoAviso { exito, error, info, copa }

/// Snackbar de 4 s con ícono (éxito, error, información o copas ganadas).
void mostrarAviso(
  BuildContext context,
  String mensaje, {
  TipoAviso tipo = TipoAviso.info,
}) {
  final (icono, color) = switch (tipo) {
    TipoAviso.exito => (Icons.check_circle, ColoresBooki.exito),
    TipoAviso.error => (Icons.error_outline, ColoresBooki.alerta),
    TipoAviso.copa => (Icons.emoji_events, ColoresBooki.recompensa),
    TipoAviso.info => (Icons.info_outline, Colors.white),
  };
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 4),
        content: Row(
          children: [
            Icon(icono, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Text(mensaje, style: const TextStyle(fontSize: 16)),
            ),
          ],
        ),
      ),
    );
}

/// Mensaje para un error de conexión, en lenguaje del estudiante.
String mensajeAmable(String? mensaje) {
  if (mensaje == null || mensaje.isEmpty) return 'Algo salió mal. Intenta otra vez';
  if (mensaje == 'Sin conexión con el servidor') {
    return 'Sin internet. Revisa tu conexión';
  }
  if (mensaje == 'Debes iniciar sesión') return 'Tu sesión terminó. Entra otra vez';
  return mensaje;
}
