import 'package:flutter/material.dart';

import '../../services/sincronizador_estudiantes.dart';
import '../../viewmodels/sincronizacion_viewmodel.dart';

/// Estado de la sincronización (HUD04): si hay internet, cuántos estudiantes
/// esperan, si se está enviando y el resultado del último intento. Se
/// actualiza solo: el envío ocurre en cuanto vuelve la conexión.
class EstadoSincronizacion extends StatelessWidget {
  const EstadoSincronizacion({super.key, required this.sync});

  final SincronizacionViewModel sync;

  @override
  Widget build(BuildContext context) {
    final hijos = <Widget>[];

    if (sync.sincronizando) {
      hijos.add(const _Linea(
        icono: Icons.sync,
        texto: 'Sincronizando con el servidor…',
      ));
    } else if (sync.pendientes > 0) {
      final texto = '${sync.pendientes} '
          '${sync.pendientes == 1 ? 'estudiante pendiente' : 'estudiantes pendientes'} '
          'de sincronizar';
      hijos.add(Row(
        children: [
          Expanded(
            child: _Linea(
              icono: sync.sinConexion ? Icons.wifi_off : Icons.cloud_upload_outlined,
              texto: sync.sinConexion
                  ? '$texto. Sin internet: se enviarán solos cuando te conectes.'
                  : texto,
            ),
          ),
          if (!sync.sinConexion)
            TextButton(onPressed: sync.sincronizar, child: const Text('Sincronizar')),
        ],
      ));
    }

    final resultado = sync.resultado;
    if (resultado != null && !sync.sincronizando) {
      hijos.add(ResultadoSincronizacion(resultado: resultado));
    }

    if (hijos.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: hijos);
  }
}

/// Resumen de un intento de sincronización (HUD04): cuántos se guardaron en
/// el servidor, si falta conexión y las filas que el servidor rechazó.
class ResultadoSincronizacion extends StatelessWidget {
  const ResultadoSincronizacion({super.key, required this.resultado});

  final ResultadoSync resultado;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final lineas = <Widget>[];

    if (resultado.sinConexion) {
      lineas.add(_Linea(
        icono: Icons.cloud_off,
        color: tema.colorScheme.error,
        texto: 'No se pudo conectar con el servidor. Tus estudiantes siguen '
            'guardados en el celular; revisa tu conexión o inténtalo más tarde.',
      ));
    } else if (resultado.error != null) {
      lineas.add(_Linea(
        icono: Icons.error_outline,
        color: tema.colorScheme.error,
        texto: 'No se pudo sincronizar: ${resultado.error}',
      ));
    } else if (resultado.huboPendientes) {
      lineas.add(_Linea(
        icono: Icons.cloud_done,
        color: Colors.green.shade700,
        texto: 'Sincronizado: ${resultado.creados} nuevos y '
            '${resultado.actualizados} actualizados.',
      ));
    }

    if (resultado.rechazados.isNotEmpty) {
      lineas.add(_Linea(
        icono: Icons.block,
        color: tema.colorScheme.error,
        texto: '${resultado.rechazados.length} '
            '${resultado.rechazados.length == 1 ? 'fila rechazada' : 'filas rechazadas'} '
            'por el servidor:',
      ));
      for (final r in resultado.rechazados) {
        lineas.add(Padding(
          padding: const EdgeInsets.only(left: 32, top: 2),
          child: Text(
            'Fila ${r.fila}${r.dni == null ? '' : ' · DNI ${r.dni}'}: ${r.motivo}',
          ),
        ));
      }
    }

    if (lineas.isEmpty) return const SizedBox.shrink();
    return Semantics(
      liveRegion: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: lineas),
    );
  }
}

class _Linea extends StatelessWidget {
  const _Linea({required this.icono, required this.texto, this.color});

  final IconData icono;
  final String texto;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 20, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(texto)),
        ],
      ),
    );
  }
}
