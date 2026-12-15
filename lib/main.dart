import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/main_menu_screen.dart';
import 'settings/settings_controller.dart';
import 'settings/settings_scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  final settings = SettingsController(prefs);
  await settings.load();

  runApp(MultiPlayerGamesApp(settings: settings));
}

class MultiPlayerGamesApp extends StatelessWidget {
  const MultiPlayerGamesApp({super.key, required this.settings});

  final SettingsController settings;

  @override
  Widget build(BuildContext context) {
    return SettingsScope(
      controller: settings,
      child: MaterialApp(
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
      ),
    );
  }
}
