import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'app/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await dotenv.load();
  } catch (_) {
    // Sin .env se usan los valores por defecto de Env (http://127.0.0.1:8000).
    dotenv.loadFromString(isOptional: true);
  }
  runApp(const BookiApp());
}
