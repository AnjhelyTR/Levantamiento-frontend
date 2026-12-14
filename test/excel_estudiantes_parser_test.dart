import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart';
import 'package:flutter_application_01/services/excel_estudiantes_parser.dart';
import 'package:flutter_test/flutter_test.dart';

/// Arma un .xlsx real. `filas[i]` va en la fila i+1 de Excel; una fila vacía
/// (`[]`) deja esa fila en blanco.
List<int> _xlsx(List<List<CellValue?>> filas) {
  final libro = Excel.createExcel();
  final hoja = libro[libro.getDefaultSheet()!];
  for (var r = 0; r < filas.length; r++) {
    for (var c = 0; c < filas[r].length; c++) {
      final valor = filas[r][c];
      if (valor == null) continue;
      hoja.updateCell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r), valor);
    }
  }
  return libro.encode()!;
}

CellValue _t(String texto) => TextCellValue(texto);

final _encabezado = [_t('dni'), _t('nombres'), _t('apellidos'), _t('grado')];

List<CellValue?> _estudiante(
  String dni, {
  String nombres = 'Ana',
  String apellidos = 'Perez',
  CellValue? grado,
}) =>
    [_t(dni), _t(nombres), _t(apellidos), grado ?? _t('3')];

void main() {
  group('lectura del Excel (HUD03)', () {
    test('lee dni, nombres, apellidos y grado de un .xlsx', () {
      final r = ParserEstudiantesExcel.parsear(_xlsx([
        _encabezado,
        _estudiante('11111111', nombres: ' Ana  ', apellidos: 'Perez'),
        _estudiante('22222222', nombres: 'Luis', apellidos: 'Gomez', grado: _t('5')),
      ]));

      expect(r.errores, isEmpty);
      expect(r.validas, hasLength(2));
      final primera = r.validas.first;
      expect(
        (primera.fila, primera.dni, primera.nombres, primera.apellidos, primera.grado),
        (2, '11111111', 'Ana', 'Perez', 3), // la fila es la de Excel (1 = encabezado)
      );
      expect(r.validas.last.grado, 5);
    });

    test('el grado acepta "3°", "3º", 3 y 3.0', () {
      final r = ParserEstudiantesExcel.parsear(_xlsx([
        _encabezado,
        _estudiante('11111111', grado: _t('3°')),
        _estudiante('22222222', grado: _t('4º')),
        _estudiante('33333333', grado: const IntCellValue(5)),
        _estudiante('44444444', grado: const DoubleCellValue(6.0)),
      ]));

      expect(r.errores, isEmpty);
      expect(r.validas.map((f) => f.grado), [3, 4, 5, 6]);
    });

    test('las columnas pueden venir en otro orden, con tildes, mayúsculas o "código"', () {
      final r = ParserEstudiantesExcel.parsear(_xlsx([
        [_t('Grado'), _t('APELLIDOS'), _t('Código'), _t('Nombres')],
        [_t('2°'), _t('Perez'), _t('11111111'), _t('Ana')],
      ]));

      expect(r.errores, isEmpty);
      final f = r.validas.single;
      expect((f.dni, f.nombres, f.apellidos, f.grado), ('11111111', 'Ana', 'Perez', 2));
    });

    test('el encabezado no tiene que estar en la primera fila', () {
      final r = ParserEstudiantesExcel.parsear(_xlsx([
        [],
        _encabezado,
        _estudiante('11111111'),
      ]));
      expect(r.validas.single.fila, 3);
    });

    test('las filas en blanco se saltan y los números de fila siguen siendo los de Excel', () {
      final r = ParserEstudiantesExcel.parsear(_xlsx([
        _encabezado,
        _estudiante('11111111'),
        [],
        [],
        _estudiante('22222222'),
      ]));
      expect(r.validas.map((f) => f.fila), [2, 5]);
      expect(r.errores, isEmpty);
    });

    test('un DNI numérico sin el cero inicial se completa a 8 dígitos', () {
      final r = ParserEstudiantesExcel.parsear(_xlsx([
        _encabezado,
        [const IntCellValue(1234567), _t('Ana'), _t('Perez'), _t('3')],
        [const DoubleCellValue(12345678.0), _t('Luis'), _t('Gomez'), _t('3')],
      ]));
      expect(r.errores, isEmpty);
      expect(r.validas.map((f) => f.dni), ['01234567', '12345678']);
    });
  });

  group('archivos de otros programas (openpyxl, Google Sheets…)', () {
    /// Reescribe las rutas de `workbook.xml.rels` como absolutas
    /// (`/xl/worksheets/sheet1.xml`), igual que openpyxl: antes eso hacía fallar
    /// la lectura con "No se pudo leer el archivo".
    List<int> conRutasAbsolutas(List<int> xlsx) {
      final zip = ZipDecoder().decodeBytes(xlsx);
      final nuevo = Archive();
      for (final f in zip.files) {
        if (f.name == 'xl/_rels/workbook.xml.rels') {
          final texto = utf8.decode(f.content as List<int>).replaceAll(
                'Target="worksheets/',
                'Target="/xl/worksheets/',
              );
          expect(texto, contains('Target="/xl/worksheets/'));
          final bytes = utf8.encode(texto);
          nuevo.addFile(ArchiveFile(f.name, bytes.length, bytes));
        } else {
          nuevo.addFile(f);
        }
      }
      return ZipEncoder().encode(nuevo)!;
    }

    test('lee un .xlsx cuyas rutas internas son absolutas y no pierde filas', () {
      final r = ParserEstudiantesExcel.parsear(conRutasAbsolutas(_xlsx([
        _encabezado,
        _estudiante('11111111'),
        _estudiante('22222222', nombres: 'Luis', apellidos: 'Gomez', grado: _t('4°')),
        _estudiante('33333333', nombres: 'Eva', apellidos: 'Arce', grado: _t('5')),
      ])));

      expect(r.errores, isEmpty);
      expect(r.validas.map((f) => f.dni), ['11111111', '22222222', '33333333']);
      expect(r.validas.map((f) => f.grado), [3, 4, 5]);
    });

    test('un archivo que no es un .xlsx sigue dando el mensaje claro', () {
      expect(
        () => ParserEstudiantesExcel.parsear(utf8.encode('esto no es un excel')),
        throwsA(isA<ArchivoExcelInvalido>().having(
          (e) => e.mensaje,
          'mensaje',
          'No se pudo leer el archivo. Usa un Excel (.xlsx)',
        )),
      );
    });

    test('los encabezados toleran mayúsculas, espacios sobrantes y espacios duros', () {
      final r = ParserEstudiantesExcel.parsear(_xlsx([
        [_t('  CÓDIGO  '), _t('Nombres '), _t(' apellidos '), _t(' GRADO')],
        [_t('11111111'), _t('Ana'), _t('Perez'), _t('3°')],
      ]));

      expect(r.errores, isEmpty);
      expect(r.validas.single.dni, '11111111');
    });
  });

  group('columnas', () {
    test('si falta una columna se dice cuál y no se lee nada', () {
      expect(
        () => ParserEstudiantesExcel.parsear(_xlsx([
          [_t('dni'), _t('nombres')],
          [_t('11111111'), _t('Ana')],
        ])),
        throwsA(
          isA<ColumnasFaltantes>()
              .having((e) => e.faltantes, 'faltantes', ['apellidos', 'grado'])
              .having((e) => e.mensaje, 'mensaje', contains('apellidos, grado')),
        ),
      );
    });

    test('con una sola columna faltante el mensaje va en singular', () {
      expect(
        () => ParserEstudiantesExcel.parsear(_xlsx([
          [_t('dni'), _t('nombres'), _t('apellidos')],
          [_t('11111111'), _t('Ana'), _t('Perez')],
        ])),
        throwsA(
          isA<ColumnasFaltantes>().having((e) => e.mensaje, 'mensaje', 'Falta la columna: grado'),
        ),
      );
    });

    test('un archivo que no es Excel se rechaza con un mensaje claro', () {
      expect(
        () => ParserEstudiantesExcel.parsear(Uint8List.fromList([1, 2, 3, 4])),
        throwsA(isA<ArchivoExcelInvalido>()),
      );
    });

    test('un Excel vacío se rechaza', () {
      expect(
        () => ParserEstudiantesExcel.parsear(_xlsx([])),
        throwsA(isA<ArchivoExcelInvalido>()),
      );
    });

    test('solo el encabezado: no hay filas pero tampoco error', () {
      final r = ParserEstudiantesExcel.parsear(_xlsx([_encabezado]));
      expect(r.sinFilas, isTrue);
    });
  });

  group('validación por fila', () {
    test('cada fila mala sale con su número y motivo; las buenas se conservan', () {
      final r = ParserEstudiantesExcel.parsear(_xlsx([
        _encabezado,
        _estudiante('11111111'), // 2: bien
        _estudiante('1234'), // 3: DNI corto
        _estudiante('55555555', nombres: ''), // 4: sin nombres
        _estudiante('66666666', apellidos: '  '), // 5: sin apellidos
        _estudiante('77777777', grado: _t('tercero')), // 6: grado no numérico
        _estudiante('88888888', grado: _t('0')), // 7: grado 0
        _estudiante('99999999'), // 8: bien
      ]));

      expect(r.validas.map((f) => f.fila), [2, 8]);
      expect(r.errores.map((e) => e.fila), [3, 4, 5, 6, 7]);
      expect(r.errores[0].motivo, 'El DNI debe tener 8 dígitos');
      expect(r.errores[1].motivo, 'Los nombres son obligatorios');
      expect(r.errores[2].motivo, 'Los apellidos son obligatorios');
      expect(r.errores[3].motivo, contains('El grado debe ser un número'));
      expect(r.errores[4].motivo, contains('El grado debe ser un número'));
      expect(r.errores[0].dni, '1234');
    });

    test('un DNI con letras o con más de 8 dígitos es inválido', () {
      final r = ParserEstudiantesExcel.parsear(_xlsx([
        _encabezado,
        _estudiante('1234567a'),
        _estudiante('123456789'),
      ]));
      expect(r.validas, isEmpty);
      expect(r.errores, hasLength(2));
    });

    test('un DNI repetido en el archivo solo se toma la primera vez', () {
      final r = ParserEstudiantesExcel.parsear(_xlsx([
        _encabezado,
        _estudiante('11111111', nombres: 'Primera'),
        _estudiante('11111111', nombres: 'Segunda'),
      ]));
      expect(r.validas.single.nombres, 'Primera');
      expect(r.errores.single.fila, 3);
      expect(r.errores.single.motivo, contains('repetido'));
    });

    test('una fila sin DNI da error sin dni asociado', () {
      final r = ParserEstudiantesExcel.parsear(_xlsx([
        _encabezado,
        [null, _t('Ana'), _t('Perez'), _t('3')],
      ]));
      expect(r.errores.single.dni, isNull);
    });
  });

  group('numeroDeGrado', () {
    const casos = {
      '3': 3,
      '3°': 3,
      '3º': 3,
      ' 3 ° ': 3,
      '06': 6,
      '12': 12,
    };
    casos.forEach((texto, esperado) {
      test('"$texto" → $esperado', () {
        expect(ParserEstudiantesExcel.numeroDeGrado(texto), esperado);
      });
    });

    for (final texto in ['', 'tercero', '3.5', '°3', '3°A', '0', '123', '-1']) {
      test('"$texto" no es un grado', () {
        expect(ParserEstudiantesExcel.numeroDeGrado(texto), isNull);
      });
    }
  });
}
