import 'package:material_ui/material_ui.dart';

/// Placeholder settings screen. Real entries (sound, haptics, player
/// names, ...) get added as the games need them.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _sound = true;
  bool _haptics = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Sound'),
            value: _sound,
            onChanged: (v) => setState(() => _sound = v),
          ),
          SwitchListTile(
            title: const Text('Haptics'),
            value: _haptics,
            onChanged: (v) => setState(() => _haptics = v),
          ),
        ],
      ),
    );
  }
}
