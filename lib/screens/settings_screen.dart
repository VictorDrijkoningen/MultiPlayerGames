import 'package:material_ui/material_ui.dart';

import '../settings/settings_scope.dart';

/// Settings screen. Reads and writes through the [SettingsController];
/// every change is persisted immediately.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          children: [
            SwitchListTile(
              title: const Text('Sound'),
              value: settings.sound,
              onChanged: settings.setSound,
            ),
            SwitchListTile(
              title: const Text('Haptics'),
              value: settings.haptics,
              onChanged: settings.setHaptics,
            ),
          ],
        ),
      ),
    );
  }
}
