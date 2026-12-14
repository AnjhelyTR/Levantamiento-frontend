import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:http/http.dart' as http;

import 'env.dart';
import 'errors.dart';

/// Archivo para enviar en un formulario multipart.
class ArchivoSubida {
  final String campo;
  final String nombre;
  final Uint8List bytes;

  const ArchivoSubida({
    required this.campo,
    required this.nombre,
    required this.bytes,
  });
}

class ApiClient {
  final http.Client _http;

  ApiClient({http.Client? httpClient}) : _http = httpClient ?? http.Client();

  /// Tiempo máximo para subir archivos grandes (PDF de hasta 25 MB).
  static const _tiempoSubida = Duration(minutes: 3);

  /// Se llama cuando el servidor responde 401 a una petición que llevaba
  /// token: la sesión ya no es válida y hay que volver a iniciar sesión. Un 401
  /// solo llega con conexión; sin red la sesión nunca se toca. La app lo asigna
  /// al arrancar.
  static void Function()? alSesionInvalida;

  /// Avisa de una sesión inválida (401 con token). El 401 de un login fallido
  /// no lleva token y no cuenta.
  static void _revisarSesion(http.Response respuesta, String? token) {
    if (respuesta.statusCode != 401) return;
    if (token != null && token.isNotEmpty) alSesionInvalida?.call();
  }

  Uri _uri(String path) => Uri.parse('${Env.apiBaseUrl}$path');

  Map<String, String> _headers({String? token, bool json = true}) => {
        if (json) 'Content-Type': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  Future<dynamic> get(String path, {String? token}) => _send(
        () => _http.get(_uri(path), headers: _headers(token: token)),
        token: token,
      );

  Future<dynamic> post(String path, {Object? body, String? token}) => _send(
        () => _http.post(
          _uri(path),
          headers: _headers(token: token),
          body: jsonEncode(body),
        ),
        token: token,
      );

  Future<dynamic> put(String path, {Object? body, String? token}) => _send(
        () => _http.put(
          _uri(path),
          headers: _headers(token: token),
          body: jsonEncode(body),
        ),
        token: token,
      );

  Future<dynamic> delete(String path, {String? token}) => _send(
        () => _http.delete(_uri(path), headers: _headers(token: token)),
        token: token,
      );

  /// POST multipart/form-data: campos de texto y, opcionalmente, un archivo.
  Future<dynamic> postMultipart(
    String path, {
    required Map<String, String> campos,
    ArchivoSubida? archivo,
    String? token,
  }) =>
      _send(
        () async {
          final pedido = http.MultipartRequest('POST', _uri(path))
            ..headers.addAll(_headers(token: token, json: false))
            ..fields.addAll(campos);
          if (archivo != null) {
            pedido.files.add(http.MultipartFile.fromBytes(
              archivo.campo,
              archivo.bytes,
              filename: archivo.nombre,
            ));
          }
          return http.Response.fromStream(await _http.send(pedido));
        },
        tiempo: _tiempoSubida,
        token: token,
      );

  /// GET de un archivo binario (por ejemplo un PDF) que queda solo en memoria.
  Future<Uint8List> getBytes(String path, {String? token}) async {
    final respuesta = await _pedir(
      () => _http.get(_uri(path), headers: _headers(token: token, json: false)),
      tiempo: _tiempoSubida,
    );
    if (respuesta.statusCode >= 200 && respuesta.statusCode < 300) {
      return respuesta.bodyBytes;
    }
    _revisarSesion(respuesta, token);
    throw _error(respuesta);
  }

  Future<http.Response> _pedir(
    Future<http.Response> Function() operacion, {
    Duration? tiempo,
  }) async {
    try {
      return await operacion()
          .timeout(tiempo ?? Duration(milliseconds: Env.apiTimeout));
    } on Exception catch (e) {
      debugPrint('[ApiClient] fallo de red hacia ${Env.apiBaseUrl}: $e');
      throw const ApiException(0, 'Sin conexión con el servidor');
    }
  }

  Future<dynamic> _send(
    Future<http.Response> Function() operacion, {
    Duration? tiempo,
    String? token,
  }) async {
    final respuesta = await _pedir(operacion, tiempo: tiempo);
    if (respuesta.statusCode >= 200 && respuesta.statusCode < 300) {
      if (respuesta.body.isEmpty) return null;
      return jsonDecode(respuesta.body);
    }
    _revisarSesion(respuesta, token);
    throw _error(respuesta);
  }

  ApiException _error(http.Response respuesta) {
    String mensaje = 'Error del servidor (${respuesta.statusCode})';
    try {
      final cuerpo = jsonDecode(respuesta.body);
      if (cuerpo is Map && cuerpo['detail'] is String) {
        mensaje = cuerpo['detail'] as String;
      }
    } on FormatException {
      // cuerpo no JSON: se mantiene el mensaje genérico
    }
    return ApiException(respuesta.statusCode, mensaje);
  }
}
