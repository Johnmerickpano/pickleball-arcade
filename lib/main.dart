import 'package:flame/flame.dart';
import 'package:flutter/material.dart';

import 'ui/arcade_theme.dart';
import 'ui/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Flame.device.fullScreen();
  await Flame.device.setLandscape();
  // Settings, Firebase and audio load behind the animated splash screen.
  runApp(const PickleballApp());
}

class PickleballApp extends StatelessWidget {
  const PickleballApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pickleball Arcade',
      debugShowCheckedModeBanner: false,
      theme: Arcade.theme(),
      home: const SplashScreen(),
    );
  }
}
