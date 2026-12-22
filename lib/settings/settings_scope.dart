import 'package:material_ui/material_ui.dart';

import 'settings_controller.dart';

/// Exposes the [SettingsController] to the widget tree. Screens read it
/// with [SettingsScope.of] and rebuild automatically when settings change.
class SettingsScope extends InheritedNotifier<SettingsController> {
  const SettingsScope({
    super.key,
    required SettingsController controller,
    required super.child,
  }) : super(notifier: controller);

  static SettingsController of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<SettingsScope>();
    assert(scope != null, 'No SettingsScope found above this context.');
    return scope!.notifier!;
  }
}
