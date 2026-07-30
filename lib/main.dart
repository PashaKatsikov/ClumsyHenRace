import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'coop/coop_runtime.dart';
import 'coop/trail_planner.dart';
import 'core/storage.dart';
import 'core/theme.dart';
import 'screens/loading_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // The splash may be shown in either orientation; the game locks to portrait
  // once the launch destination is known (see [LoadingScreen]).
  await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  await Storage.init();
  final runtime = await CoopRuntime.ignite();

  runApp(HenRaceApp(planner: runtime.planner));
}

class HenRaceApp extends StatelessWidget {
  const HenRaceApp({super.key, this.planner});

  final TrailPlanner? planner;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Clumsy Hen Race',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: LoadingScreen(planner: planner),
    );
  }
}
