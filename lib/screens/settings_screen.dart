import 'package:material_ui/material_ui.dart';

import '../settings/settings_controller.dart';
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
            const _SectionHeader('Player colors'),
            for (var p = 1; p <= SettingsController.playerCount; p++)
              ListTile(
                leading: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: settings.playerColor(p),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.4),
                      width: 2,
                    ),
                  ),
                ),
                title: Text('Player $p'),
                onTap: () => _pickColor(context, settings, p),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickColor(
    BuildContext context,
    SettingsController settings,
    int player,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) =>
          _ColorSheet(settings: settings, player: player),
    );
  }
}

/// Bottom sheet for picking a player's colour: the flat preset palette,
/// plus a rainbow tile that opens a custom colour picker.
class _ColorSheet extends StatefulWidget {
  const _ColorSheet({required this.settings, required this.player});

  final SettingsController settings;
  final int player;

  @override
  State<_ColorSheet> createState() => _ColorSheetState();
}

class _ColorSheetState extends State<_ColorSheet> {
  late HSVColor _hsv = HSVColor.fromColor(
    widget.settings.playerColor(widget.player),
  );
  bool _picking = false;

  Color get _color => _hsv.toColor();

  void _choosePreset(Color color) {
    widget.settings.setPlayerColor(widget.player, color);
    Navigator.of(context).pop();
  }

  void _applyCustom() {
    widget.settings.setPlayerColor(widget.player, _color);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Player ${widget.player}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            if (!_picking)
              Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  for (final color in _presetColors)
                    InkWell(
                      onTap: () => _choosePreset(color),
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color:
                                color == widget.settings.playerColor(widget.player)
                                    ? Colors.white
                                    : Colors.white24,
                            width: 3,
                          ),
                        ),
                        child: color ==
                                widget.settings.playerColor(widget.player)
                            ? const Icon(Icons.check, color: Colors.white)
                            : null,
                      ),
                    ),
                  // Rainbow tile: opens the custom colour picker.
                  InkWell(
                    onTap: () => setState(() => _picking = true),
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: SweepGradient(
                          colors: [
                            Color(0xFFD93A3A),
                            Color(0xFFF2C94C),
                            Color(0xFF27AE60),
                            Color(0xFF2BC0B4),
                            Color(0xFF3A6FD8),
                            Color(0xFF9B59D0),
                            Color(0xFFE56AA2),
                            Color(0xFFD93A3A),
                          ],
                        ),
                      ),
                      child: const Icon(Icons.colorize, color: Colors.white),
                    ),
                  ),
                ],
              )
            else ...[
              _SaturationValueBox(
                hsv: _hsv,
                onChanged: (hsv) => setState(() => _hsv = hsv),
              ),
              const SizedBox(height: 16),
              _HueBar(
                hsv: _hsv,
                onChanged: (hsv) => setState(() => _hsv = hsv),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: _color,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white24, width: 2),
                    ),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: _applyCustom,
                    child: const Text('Use this colour'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Square saturation/value palette for the currently selected hue. Tap or
/// drag inside to pick; left is desaturated, bottom is dark.
class _SaturationValueBox extends StatelessWidget {
  const _SaturationValueBox({required this.hsv, required this.onChanged});

  final HSVColor hsv;
  final ValueChanged<HSVColor> onChanged;

  @override
  Widget build(BuildContext context) {
    final hueColor = hsv.withSaturation(1).withValue(1).toColor();
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 180,
        width: double.infinity,
        child: LayoutBuilder(
          builder: (context, constraints) {
            void handle(Offset local) {
              final s =
                  (local.dx / constraints.maxWidth).clamp(0.0, 1.0).toDouble();
              final v = 1 -
                  (local.dy / constraints.maxHeight).clamp(0.0, 1.0);
              onChanged(hsv.withSaturation(s).withValue(v));
            }

            return GestureDetector(
              key: const Key('saturation_value_box'),
              onTapDown: (d) => handle(d.localPosition),
              onPanStart: (d) => handle(d.localPosition),
              onPanUpdate: (d) => handle(d.localPosition),
              child: Stack(
                children: [
                  Positioned.fill(child: ColoredBox(color: hueColor)),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Colors.white,
                            Colors.white.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Colors.black],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: hsv.saturation * constraints.maxWidth - 12,
                    top: (1 - hsv.value) * constraints.maxHeight - 12,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Horizontal rainbow bar for picking the hue.
class _HueBar extends StatelessWidget {
  const _HueBar({required this.hsv, required this.onChanged});

  final HSVColor hsv;
  final ValueChanged<HSVColor> onChanged;

  static const _hueColors = [
    Colors.red,
    Colors.yellow,
    Colors.green,
    Colors.cyan,
    Colors.blue,
    Colors.purple,
    Colors.red,
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: LayoutBuilder(
          builder: (context, constraints) {
            void handle(Offset local) {
              final hue = (local.dx / constraints.maxWidth)
                      .clamp(0.0, 1.0) *
                  360;
              onChanged(hsv.withHue(hue));
            }

            return GestureDetector(
              onTapDown: (d) => handle(d.localPosition),
              onPanStart: (d) => handle(d.localPosition),
              onPanUpdate: (d) => handle(d.localPosition),
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: _hueColors),
                      ),
                    ),
                  ),
                  Positioned(
                    left: (hsv.hue / 360) * constraints.maxWidth - 10,
                    top: 0,
                    child: Container(
                      width: 20,
                      height: 36,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.white, width: 3),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Header row for a settings section.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
      ),
    );
  }
}

/// Flat preset palette a player can pick from.
const List<Color> _presetColors = [
  Color(0xFFD93A3A), // red
  Color(0xFFF2994A), // orange
  Color(0xFFF2C94C), // yellow
  Color(0xFF27AE60), // green
  Color(0xFF2BC0B4), // teal
  Color(0xFF3A6FD8), // blue
  Color(0xFF9B59D0), // purple
  Color(0xFFE56AA2), // pink
];
