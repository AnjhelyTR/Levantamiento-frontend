// Genera el Excel de ejemplo para la prueba manual de HUD03–HUD05.
//
//   cd frontend
//   dart run tool/generar_excel_ejemplo.dart ../docs/specs/05-testing/ejemplos/estudiantes_ejemplo.xlsx
//
// Ver docs/specs/05-testing/checklist-manual-docente-android.md.
import 'dart:io';

import 'package:excel/excel.dart';

void main(List<String> args) {
  final destino = args.isEmpty ? 'estudiantes_ejemplo.xlsx' : args.first;

  // [dni, nombres, apellidos, grado]; fila de Excel = posición + 1.
  final filas = <List<CellValue?>>[
    [_t('dni'), _t('nombres'), _t('apellidos'), _t('grado')], //            1: encabezado
    [_t('70000001'), _t('Ana'), _t('Quispe'), _t('3°')], //                 2: válida (grado con °)
    [_t('70000002'), _t('Luis'), _t('Mamani'), _t('3')], //                 3: válida (grado sin °)
    [_t('70000003'), _t('Rosa'), _t('Huaman'), _t('4°')], //                4: válida
    [_t('70000004'), _t('Pedro'), _t('Flores'), const IntCellValue(5)], //  5: válida (grado numérico)
    [_t('70000005'), _t('Carla'), _t('Rojas'), _t('6°')], //                6: válida
    [_t('7000006'), _t('Mario'), _t('Perez'), _t('3')], //                  7: ERROR local: DNI de 7 dígitos
    [_t('70000007'), _t('Sofia'), _t(''), _t('3')], //                      8: ERROR local: sin apellidos
    [_t('70000008'), _t('Diego'), _t('Cruz'), _t('tercero')], //            9: ERROR local: grado no numérico
    [_t('70000001'), _t('Ana'), _t('Quispe'), _t('3')], //                 10: ERROR local: DNI repetido
    [_t('70000009'), _t('Juan'), _t('Vera'), _t('9°')], //                 11: válida local, la rechaza el servidor (grado 9)
    [const IntCellValue(1234567), _t('Lucia'), _t('Diaz'), _t('4')], //    12: válida: DNI numérico → 01234567
  ];

  final libro = Excel.createExcel();
  final hoja = libro[libro.getDefaultSheet()!];
  for (var r = 0; r < filas.length; r++) {
    for (var c = 0; c < filas[r].length; c++) {
      final valor = filas[r][c];
      if (valor == null) continue;
      hoja.updateCell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r), valor);
    }
  }

  final archivo = File(destino)..createSync(recursive: true);
  archivo.writeAsBytesSync(libro.encode()!);
  stdout.writeln('Excel de ejemplo creado en ${archivo.absolute.path}');
}

CellValue _t(String texto) => TextCellValue(texto);
