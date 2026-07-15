import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/storage.dart';
import 'core/theme.dart';
import 'screens/loading_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // The loading screen may be shown in either orientation; gameplay locks to
  // portrait afterwards (handled in [LoadingScreen] once assets are ready).
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  await Storage.init();

  runApp(const ClumsyHenRaceApp());
}

class ClumsyHenRaceApp extends StatelessWidget {
  const ClumsyHenRaceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Clumsy Hen Race',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const LoadingScreen(),
    );
  }
}
