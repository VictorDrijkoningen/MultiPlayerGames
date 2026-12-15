import 'package:material_ui/material_ui.dart';

import 'screens/main_menu_screen.dart';

void main() {
  runApp(const MultiPlayerGamesApp());
}

class MultiPlayerGamesApp extends StatelessWidget {
  const MultiPlayerGamesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MultiPlayerGames',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1A7680),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const MainMenuScreen(),
    );
  }
}
