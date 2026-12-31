import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../consent_kit.dart';

/// A privacy-options control that only appears when UMP requires it.
///
/// GDPR / UMP rules: if privacy options are required, the entry point must be
/// visible and interactable. This widget hides itself otherwise.
///
/// Listens to [ConsentKit.listenable], so it appears after background
/// [ConsentKit.bootstrap] finishes. Works inside both a `material_ui`
/// `MaterialApp` and a legacy Flutter `MaterialApp`.
///
/// ```dart
/// AppBar(
///   actions: const [
///     PrivacyOptionsButton(),
///   ],
/// )
/// ```
class PrivacyOptionsButton extends StatelessWidget {
  /// Optional custom builder. Receives `onPressed` when the button should show.
  final Widget Function(BuildContext context, VoidCallback onPressed)? builder;

  /// Icon used by the default [IconButton].
  final IconData icon;

  /// Tooltip for the default [IconButton].
  final String tooltip;

  /// Called after the privacy form was shown and dismissed.
  final VoidCallback? onChanged;

  /// Creates a button that opens the UMP privacy options form.
  const PrivacyOptionsButton({
    super.key,
    this.builder,
    this.icon = Icons.privacy_tip_outlined,
    this.tooltip = 'Privacy options',
    this.onChanged,
  });

  Future<void> _show() async {
    if (await ConsentKit.showPrivacyOptions()) onChanged?.call();
  }

  void _onPressed() => unawaited(_show());

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ConsentKit.listenable,
      builder: (context, _) {
        if (!ConsentKit.privacyOptionsRequired) return const SizedBox.shrink();

        final custom = builder;
        if (custom != null) return custom(context, _onPressed);

        // Without a material_ui theme (a legacy MaterialApp), follow the
        // surrounding icon color so the button stays visible.
        final themed = context.findAncestorWidgetOfExactType<Theme>() != null;
        return IconButton(
          tooltip: tooltip,
          icon: Icon(icon),
          color: themed ? null : IconTheme.of(context).color,
          onPressed: _onPressed,
        );
      },
    );
  }
}
