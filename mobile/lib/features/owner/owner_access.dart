import 'package:flutter/material.dart';

/// Keep the current form mounted while Settings is visible.
class OwnerAccess extends InheritedWidget {
  const OwnerAccess({
    super.key,
    required super.child,
    required this.settings,
    required this.covered,
  });
  final VoidCallback settings;
  final bool covered;
  static OwnerAccess? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OwnerAccess>();
  @override
  bool updateShouldNotify(OwnerAccess oldWidget) =>
      covered != oldWidget.covered || settings != oldWidget.settings;
}

class OwnerSettingsButton extends StatelessWidget {
  const OwnerSettingsButton({super.key});
  @override
  Widget build(BuildContext context) {
    final access = OwnerAccess.of(context);
    if (access == null) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Settings',
      onPressed: access.settings,
      icon: const Icon(Icons.settings_outlined),
    );
  }
}
