import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app/kotaku_app.dart';
import 'config/env_config.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EnvConfig.load();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const KotaKuApp());
}
