import 'package:flutter_application_01/core/errors.dart';
import 'package:flutter_application_01/models/estudiante_local.dart';
import 'package:flutter_application_01/services/estudiante_service.dart';
import 'package:flutter_application_01/services/estudiantes_locales_service.dart';
import 'package:flutter_application_01/services/sincronizador_estudiantes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _sinConexion = ApiException(0, 'Sin conexión con el servidor');

EstudianteLocal _est(String dni, {int docente = 1, int fila = 2, int grado = 3}) =>
    EstudianteLocal(
      idDocente: docente,
      dni: dni,
      nombres: 'Ana',
      apellidos: 'Perez',
      grado: grado,
      fila: fila,
    );

/// Servidor falso: por defecto acepta y crea todo lo que recibe.
class _RemotoFalso extends EstudianteService {
  final List<List<Map<String, dynamic>>> envios = [];
  final Map<String, String> rechazarPorDni = {};
  final Map<int, String> rechazarPorFila = {}; // respuesta sin dni
  final List<Object?> fallos = []; // un fallo por llamada, null = responde bien

  @override
  Future<ResultadoImportacion> importar(List<Map<String, dynamic>> filas) async {
    if (fallos.isNotEmpty) {
      final fallo = fallos.removeAt(0);
      if (fallo != null) throw fallo;
    }
    envios.add(filas);
    final rechazos = <RechazoSync>[];
    for (final f in filas) {
      final motivo = rechazarPorDni[f['dni']];
      if (motivo != null) {
        rechazos.add(RechazoSync(fila: f['fila'] as int, dni: f['dni'] as String, motivo: motivo));
      }
      final motivoFila = rechazarPorFila[f['fila']];
      if (motivoFila != null) {
        rechazos.add(RechazoSync(fila: f['fila'] as int, motivo: motivoFila));
      }
    }
    return ResultadoImportacion(creados: filas.length - rechazos.length, rechazados: rechazos);
  }
}

void main() {
  sqfliteFfiInit();

  late EstudiantesLocalesService local;
  late _RemotoFalso remoto;
  late SincronizadorEstudiantes sincronizador;

  setUp(() {
    local = EstudiantesLocalesService(fabrica: databaseFactoryFfi, ruta: inMemoryDatabasePath);
    remoto = _RemotoFalso();
    sincronizador = SincronizadorEstudiantes(remoto: remoto, local: local, tamanoLote: 2);
  });

  tearDown(() => local.cerrar());

  test('sin pendientes no llama al servidor', () async {
    final r = await sincronizador.sincronizar(1);
    expect(r.huboPendientes, isFalse);
    expect(remoto.envios, isEmpty);
  });

  test('con conexión envía los pendientes y los marca como sincronizados', () async {
    await local.guardarImportados([_est('11111111'), _est('22222222', fila: 3)]);

    final r = await sincronizador.sincronizar(1);

    expect(r.completo, isTrue);
    expect((r.pendientes, r.sincronizados, r.creados), (2, 2, 2));
    expect(r.rechazados, isEmpty);
    expect(await local.pendientes(1), isEmpty);
  });

  test('el cuerpo enviado trae dni, nombres, apellidos, grado numérico y fila', () async {
    await local.guardarImportados([_est('11111111', fila: 7, grado: 4)]);
    await sincronizador.sincronizar(1);

    expect(remoto.envios.single.single, {
      'dni': '11111111',
      'nombres': 'Ana',
      'apellidos': 'Perez',
      'grado': 4,
      'fila': 7,
    });
  });

  test('los rechazados no se marcan como sincronizados: quedan con su motivo', () async {
    await local.guardarImportados([_est('11111111'), _est('22222222', fila: 3)]);
    remoto.rechazarPorDni['22222222'] = 'El DNI ya pertenece a otro docente';

    final r = await sincronizador.sincronizar(1);

    expect(r.rechazados.single.dni, '22222222');
    expect(r.rechazados.single.motivo, 'El DNI ya pertenece a otro docente');
    expect(r.sincronizados, 1);

    final lista = await local.listar(1);
    final rechazado = lista.firstWhere((e) => e.dni == '22222222');
    expect(rechazado.rechazo, 'El DNI ya pertenece a otro docente');
    expect(rechazado.syncPendiente, isFalse);
    expect(lista.firstWhere((e) => e.dni == '11111111').rechazo, isNull);
    expect(await local.pendientes(1), isEmpty);
  });

  test('un rechazo sin DNI se asocia al estudiante por su fila', () async {
    await local.guardarImportados([_est('11111111', fila: 5)]);
    remoto.rechazarPorFila[5] = 'El grado 9 no existe';

    await sincronizador.sincronizar(1);

    expect((await local.listar(1)).single.rechazo, 'El grado 9 no existe');
  });

  test('sin conexión todo sigue pendiente y se avisa', () async {
    await local.guardarImportados([_est('11111111'), _est('22222222', fila: 3)]);
    remoto.fallos.add(_sinConexion);

    final r = await sincronizador.sincronizar(1);

    expect(r.sinConexion, isTrue);
    expect(r.completo, isFalse);
    expect(r.sincronizados, 0);
    expect(await local.contarPendientes(1), 2);
    expect((await local.listar(1)).every((e) => e.rechazo == null), isTrue);
  });

  test('al volver la conexión se reenvía lo pendiente', () async {
    await local.guardarImportados([_est('11111111')]);
    remoto.fallos.add(_sinConexion);
    await sincronizador.sincronizar(1);
    expect(await local.contarPendientes(1), 1);

    final r = await sincronizador.sincronizar(1);

    expect(r.completo, isTrue);
    expect(await local.contarPendientes(1), 0);
  });

  test('si la conexión se corta a mitad, lo ya confirmado se conserva y el resto queda pendiente', () async {
    await local.guardarImportados([
      _est('11111111', fila: 2),
      _est('22222222', fila: 3),
      _est('33333333', fila: 4),
    ]);
    remoto.fallos.addAll([null, _sinConexion]); // lote 1 (2 filas) bien, lote 2 sin red

    final r = await sincronizador.sincronizar(1);

    expect(r.sinConexion, isTrue);
    expect(r.sincronizados, 2);
    expect((await local.pendientes(1)).map((e) => e.dni), ['33333333']);
  });

  test('un error del servidor (sesión vencida) se informa y no pierde nada', () async {
    await local.guardarImportados([_est('11111111')]);
    remoto.fallos.add(const ApiException(401, 'Debes iniciar sesión'));

    final r = await sincronizador.sincronizar(1);

    expect(r.error, 'Debes iniciar sesión');
    expect(r.sinConexion, isFalse);
    expect(await local.contarPendientes(1), 1);
  });

  test('sincronizar dos veces no reenvía lo que ya se confirmó', () async {
    await local.guardarImportados([_est('11111111')]);
    await sincronizador.sincronizar(1);
    final segunda = await sincronizador.sincronizar(1);

    expect(segunda.huboPendientes, isFalse);
    expect(remoto.envios, hasLength(1));
  });

  test('envía por lotes del tamaño configurado', () async {
    await local.guardarImportados([for (var i = 0; i < 5; i++) _est('1111111$i', fila: i + 2)]);
    await sincronizador.sincronizar(1);
    expect(remoto.envios.map((l) => l.length), [2, 2, 1]);
  });

  test('solo envía los pendientes del docente indicado', () async {
    await local.guardarImportados([_est('11111111', docente: 1), _est('22222222', docente: 2)]);

    await sincronizador.sincronizar(1);

    expect(remoto.envios.single.single['dni'], '11111111');
    expect(await local.contarPendientes(2), 1);
  });
}
