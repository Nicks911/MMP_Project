import 'package:flutter/material.dart';

import 'app/kotaku_app.dart';
import 'config/env_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EnvConfig.load();
  runApp(const KotaKuApp());
}
