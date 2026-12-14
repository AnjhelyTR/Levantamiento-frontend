import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart';

import '../models/estudiante_local.dart';

/// El archivo no es un Excel (.xlsx) legible o no tiene datos.
class ArchivoExcelInvalido implements Exception {
  final String mensaje;
  const ArchivoExcelInvalido(this.mensaje);

  @override
  String toString() => mensaje;
}

/// Faltan columnas obligatorias en la fila de encabezados (HUD03).
class ColumnasFaltantes implements Exception {
  final List<String> faltantes;
  const ColumnasFaltantes(this.faltantes);

  String get mensaje => faltantes.length == 1
      ? 'Falta la columna: ${faltantes.first}'
      : 'Faltan las columnas: ${faltantes.join(', ')}';

  @override
  String toString() => mensaje;
}

/// Lee y valida el Excel de estudiantes (HUD03). Es código puro: no usa red ni
/// disco, así que funciona sin conexión.
///
/// El Excel debe traer, en cualquier orden, las columnas **dni** (también se
/// acepta *código*), **nombres**, **apellidos** y **grado**. El código del
/// estudiante es el DNI.
class ParserEstudiantesExcel {
  static const columnaDni = 'dni';
  static const columnaNombres = 'nombres';
  static const columnaApellidos = 'apellidos';
  static const columnaGrado = 'grado';

  static const columnasObligatorias = [
    columnaDni,
    columnaNombres,
    columnaApellidos,
    columnaGrado,
  ];

  /// Nombres de encabezado aceptados (ya sin tildes ni mayúsculas).
  static const _alias = {
    columnaDni: ['dni', 'codigo'],
    columnaNombres: ['nombres', 'nombre'],
    columnaApellidos: ['apellidos', 'apellido'],
    columnaGrado: ['grado'],
  };

  static const largoDni = 8;
  static const largoMaxNombre = 100;

  /// Lee la primera hoja con datos. Lanza [ArchivoExcelInvalido] o
  /// [ColumnasFaltantes]; las filas malas no lanzan: salen en `errores`.
  static ResultadoLectura parsear(List<int> bytes) {
    final Excel libro;
    try {
      libro = Excel.decodeBytes(_normalizarRutas(bytes));
    } catch (_) {
      throw const ArchivoExcelInvalido(
        'No se pudo leer el archivo. Usa un Excel (.xlsx)',
      );
    }

    final hoja = libro.tables.values
        .where((h) => h.rows.any(_filaConDatos))
        .firstOrNull;
    if (hoja == null) {
      throw const ArchivoExcelInvalido('El Excel no tiene datos');
    }

    final filas = hoja.rows;
    final indiceEncabezado = filas.indexWhere(_filaConDatos);
    final columnas = _ubicarColumnas(filas[indiceEncabezado]);

    final faltantes =
        columnasObligatorias.where((c) => !columnas.containsKey(c)).toList();
    if (faltantes.isNotEmpty) throw ColumnasFaltantes(faltantes);

    final validas = <FilaValida>[];
    final errores = <FilaConError>[];
    final vistos = <String>{};

    for (var i = indiceEncabezado + 1; i < filas.length; i++) {
      final celdas = filas[i];
      if (!_filaConDatos(celdas)) continue; // fila en blanco

      final numeroFila = i + 1; // numeración de Excel (empieza en 1)
      final dni = _dniDeCelda(_celda(celdas, columnas[columnaDni]!));
      final nombres = _texto(_celda(celdas, columnas[columnaNombres]!));
      final apellidos = _texto(_celda(celdas, columnas[columnaApellidos]!));
      final grado = _texto(_celda(celdas, columnas[columnaGrado]!));

      final resultado = validarFila(
        fila: numeroFila,
        dni: dni,
        nombres: nombres,
        apellidos: apellidos,
        grado: grado,
      );
      final error = resultado.error;
      final valida = resultado.valida;
      if (error != null) {
        errores.add(error);
      } else if (!vistos.add(dni)) {
        errores.add(FilaConError(
          fila: numeroFila,
          dni: dni,
          motivo: 'El DNI está repetido en el archivo',
        ));
      } else if (valida != null) {
        validas.add(valida);
      }
    }
    return ResultadoLectura(validas: validas, errores: errores);
  }

  /// Algunos programas (openpyxl, Google Sheets, otros generadores) escriben en
  /// `xl/_rels/workbook.xml.rels` las rutas absolutas, p. ej.
  /// `Target="/xl/worksheets/sheet1.xml"`. El paquete `excel` las antepone con
  /// `xl/`, no encuentra la hoja y falla con un error de valor nulo, aunque el
  /// archivo sea un .xlsx válido. Se reescriben como relativas (`worksheets/
  /// sheet1.xml`), que es como las escribe Excel. Si el archivo no es un zip o
  /// no hay nada que corregir, se devuelve igual para que `decodeBytes` decida.
  static List<int> _normalizarRutas(List<int> bytes) {
    final Archive zip;
    try {
      zip = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      return bytes;
    }
    const ruta = 'xl/_rels/workbook.xml.rels';
    final rels = zip.findFile(ruta);
    if (rels == null) return bytes;

    final original = utf8.decode(rels.content as List<int>, allowMalformed: true);
    final corregido = original.replaceAllMapped(
      RegExp(r'Target="/(?:xl/)?([^"]*)"'),
      (m) => 'Target="${m[1]}"',
    );
    if (corregido == original) return bytes;

    final contenido = utf8.encode(corregido);
    final nuevo = Archive();
    for (final archivo in zip.files) {
      nuevo.addFile(
        archivo.name == ruta
            ? ArchiveFile(ruta, contenido.length, contenido)
            : archivo,
      );
    }
    return ZipEncoder().encode(nuevo) ?? bytes;
  }

  /// Valida una fila: devuelve la fila válida o el error con su motivo (uno
  /// de los dos). El grado se acepta como `3`, `3°` o `3º`; si ese grado
  /// existe en la base lo decide el servidor al sincronizar.
  static ({FilaValida? valida, FilaConError? error}) validarFila({
    required int fila,
    required String dni,
    required String nombres,
    required String apellidos,
    required String grado,
  }) {
    String? motivo;
    final numeroGrado = numeroDeGrado(grado);
    if (!RegExp(r'^\d{8}$').hasMatch(dni)) {
      motivo = 'El DNI debe tener $largoDni dígitos';
    } else if (nombres.trim().isEmpty) {
      motivo = 'Los nombres son obligatorios';
    } else if (apellidos.trim().isEmpty) {
      motivo = 'Los apellidos son obligatorios';
    } else if (nombres.trim().length > largoMaxNombre ||
        apellidos.trim().length > largoMaxNombre) {
      motivo = 'Nombres y apellidos admiten hasta $largoMaxNombre caracteres';
    } else if (numeroGrado == null) {
      motivo = 'El grado debe ser un número, con o sin °';
    }

    if (motivo != null) {
      return (
        valida: null,
        error: FilaConError(
          fila: fila,
          dni: dni.isEmpty ? null : dni,
          motivo: motivo,
        ),
      );
    }
    return (
      valida: FilaValida(
        fila: fila,
        dni: dni,
        nombres: nombres.trim(),
        apellidos: apellidos.trim(),
        grado: numeroGrado!,
      ),
      error: null,
    );
  }

  /// `"3"`, `"3°"`, `"3º"` o `" 3 ° "` → 3. `null` si no es un número de grado.
  static int? numeroDeGrado(String texto) {
    final coincidencia = RegExp(r'^(\d{1,2})\s*[°º]?$').firstMatch(texto.trim());
    if (coincidencia == null) return null;
    final numero = int.parse(coincidencia.group(1)!);
    return numero > 0 ? numero : null;
  }

  // ── Lectura de celdas ──────────────────────────────────────────────────

  static Map<String, int> _ubicarColumnas(List<Data?> encabezado) {
    final columnas = <String, int>{};
    for (var i = 0; i < encabezado.length; i++) {
      final nombre = _normalizar(_texto(encabezado[i]?.value));
      if (nombre.isEmpty) continue;
      for (final entrada in _alias.entries) {
        if (entrada.value.contains(nombre)) {
          columnas.putIfAbsent(entrada.key, () => i);
        }
      }
    }
    return columnas;
  }

  static bool _filaConDatos(List<Data?> fila) =>
      fila.any((c) => _texto(c?.value).isNotEmpty);

  static CellValue? _celda(List<Data?> fila, int columna) =>
      columna < fila.length ? fila[columna]?.value : null;

  /// Texto de una celda; un número entero llega como "3", no como "3.0".
  static String _texto(CellValue? valor) {
    switch (valor) {
      case null:
        return '';
      case DoubleCellValue():
        final v = valor.value;
        return v == v.truncateToDouble() ? v.toInt().toString() : v.toString();
      default:
        return valor.toString().trim();
    }
  }

  /// El DNI numérico pierde los ceros a la izquierda en Excel (01234567 →
  /// 1234567): si la celda es un número, se completa a 8 dígitos.
  static String _dniDeCelda(CellValue? valor) {
    final texto = _texto(valor);
    final esNumero = valor is IntCellValue || valor is DoubleCellValue;
    if (esNumero && texto.length < largoDni && RegExp(r'^\d+$').hasMatch(texto)) {
      return texto.padLeft(largoDni, '0');
    }
    return texto;
  }

  static String _normalizar(String texto) {
    const tildes = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u'};
    // Espacios sobrantes, tabulaciones y espacios duros (NBSP) cuentan como uno.
    final minuscula =
        texto.replaceAll(RegExp(r'[\s ]+'), ' ').trim().toLowerCase();
    return minuscula.split('').map((c) => tildes[c] ?? c).join();
  }
}
