import 'package:flutter_dotenv/flutter_dotenv.dart';

class Env {
  static String get apiBaseUrl =>
      (dotenv.maybeGet('API_BASE_URL') ?? 'http://127.0.0.1:8000')
          .replaceAll(RegExp(r'/+$'), '');

  static int get apiTimeout =>
      int.tryParse(dotenv.maybeGet('API_TIMEOUT') ?? '') ?? 30000;
}
