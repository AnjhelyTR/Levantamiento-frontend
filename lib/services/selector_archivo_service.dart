import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Archivo elegido por el usuario, ya leído en memoria.
class ArchivoElegido {
  final String nombre;
  final Uint8List bytes;

  const ArchivoElegido({required this.nombre, required this.bytes});
}

/// Abre el selector de archivos del celular para elegir un Excel (.xlsx).
/// Está separado para poder sustituirlo en las pruebas.
class SelectorArchivoService {
  /// `null` si el usuario cancela.
  Future<ArchivoElegido?> elegirExcel() async {
    final archivo = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['xlsx'],
    );
    if (archivo == null) return null;
    return ArchivoElegido(nombre: archivo.name, bytes: await archivo.readAsBytes());
  }
}
