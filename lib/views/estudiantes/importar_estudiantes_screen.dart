import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../viewmodels/importar_estudiantes_viewmodel.dart';
import '../../viewmodels/sincronizacion_viewmodel.dart';
import 'resultado_sincronizacion.dart';

/// Importar el Excel de estudiantes del docente (HUD03). Se lee y se guarda en
/// el celular sin internet; el envío al servidor (HUD04) es automático cuando
/// hay conexión.
class ImportarEstudiantesScreen extends StatelessWidget {
  const ImportarEstudiantesScreen({super.key});

  static const _maxErroresVisibles = 50;

  /// Guarda en el celular (sin internet) y, si parece haber red, envía ya;
  /// si no, el envío ocurre solo cuando vuelva la conexión.
  Future<void> _guardar(BuildContext context, ImportarEstudiantesViewModel vm) async {
    final sync = context.read<SincronizacionViewModel>();
    if (!await vm.guardar()) return;
    // En el navegador la lista ya se envió al servidor: no hay cola local.
    if (!vm.guardadoLocalDisponible) return;
    await sync.refrescarPendientes();
    if (!sync.sinConexion) await sync.sincronizar();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ImportarEstudiantesViewModel>();
    final sync = context.watch<SincronizacionViewModel>();
    final tema = Theme.of(context);
    final lectura = vm.lectura;

    return Scaffold(
      appBar: AppBar(title: const Text('Importar estudiantes')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Elige un Excel (.xlsx) con las columnas dni (o código), '
                      'nombres, apellidos y grado. El grado puede ser 3 o 3°.\n\n'
                      '${vm.guardadoLocalDisponible ? 'No necesitas internet: la lista se guarda en tu celular y se envía cuando haya conexión.' : 'En el navegador la lista se envía directo al servidor: necesitas internet.'}',
                    ),
                  ),
                ),
                if (!vm.guardadoLocalDisponible) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Card(
                      color: tema.colorScheme.secondaryContainer,
                      child: const Padding(
                        padding: EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Estás en el navegador: aquí no se guarda en el '
                                'equipo. Al guardar, la lista se envía directo al '
                                'servidor y necesitas internet.',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Elegir Excel'),
                  onPressed: (vm.leyendo || vm.guardando) ? null : vm.elegirArchivo,
                ),
                if (vm.leyendo)
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (vm.errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        vm.errorMessage!,
                        style: TextStyle(color: tema.colorScheme.error),
                      ),
                    ),
                  ),
                if (lectura != null) ...[
                  const SizedBox(height: 16),
                  Text(vm.nombreArchivo ?? '', style: tema.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    '${lectura.validas.length} filas válidas · '
                    '${lectura.errores.length} con error',
                    style: tema.textTheme.bodyLarge,
                  ),
                  if (lectura.sinFilas)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('El archivo no tiene filas de estudiantes'),
                    ),
                  if (lectura.errores.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    for (final e in lectura.errores.take(_maxErroresVisibles))
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'Fila ${e.fila}${e.dni == null ? '' : ' · DNI ${e.dni}'}: '
                          '${e.motivo}',
                          style: TextStyle(color: tema.colorScheme.error),
                        ),
                      ),
                    if (lectura.errores.length > _maxErroresVisibles)
                      Text('… y ${lectura.errores.length - _maxErroresVisibles} más'),
                    const SizedBox(height: 4),
                    const Text('Solo se guardan las filas válidas.'),
                  ],
                  const SizedBox(height: 16),
                  if (!vm.guardado)
                    FilledButton.icon(
                      icon: vm.guardando
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save),
                      label: Text(
                        '${vm.guardadoLocalDisponible ? 'Guardar' : 'Enviar'} '
                        '${lectura.validas.length} '
                        '${lectura.validas.length == 1 ? 'estudiante' : 'estudiantes'} '
                        '${vm.guardadoLocalDisponible ? 'en el celular' : 'al servidor'}',
                      ),
                      onPressed: vm.puedeGuardar ? () => _guardar(context, vm) : null,
                    ),
                ],
                if (vm.guardado) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.check_circle, color: Colors.green),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          vm.guardadoLocalDisponible
                              ? 'Se guardaron ${vm.guardados} '
                                  '${vm.guardados == 1 ? 'estudiante' : 'estudiantes'} '
                                  'en el celular.'
                              : 'Se enviaron ${vm.guardados} '
                                  '${vm.guardados == 1 ? 'estudiante' : 'estudiantes'} '
                                  'al servidor.',
                        ),
                      ),
                    ],
                  ),
                  for (final r in vm.rechazadosServidor)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        'Fila ${r.fila}${r.dni == null ? '' : ' · DNI ${r.dni}'}: '
                        '${r.motivo}',
                        style: TextStyle(color: tema.colorScheme.error),
                      ),
                    ),
                  const SizedBox(height: 8),
                  EstadoSincronizacion(sync: sync),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.people),
                    label: const Text('Ver mis estudiantes'),
                    onPressed: () => Navigator.pushReplacementNamed(
                      context,
                      '/estudiantes/locales',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
