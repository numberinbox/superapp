import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Switches between Mail and Chat. It takes the visible app's page colour and
/// has no line or shadow, so it reads as part of that app.
class ModeBar extends StatelessWidget {
  const ModeBar({
    super.key,
    required this.theme,
    required this.selectedIndex,
    required this.onSelected,
  });

  static const height = 48.0;

  static const _destinations = [
    (icon: Icons.mail_outline, label: 'Mail'),
    (icon: Icons.chat_bubble_outline, label: 'Chat'),
  ];

  /// The visible app's theme.
  final ThemeData theme;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final background = theme.scaffoldBackgroundColor;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        systemNavigationBarColor: background,
        systemNavigationBarIconBrightness: theme.brightness == Brightness.light
            ? Brightness.dark
            : Brightness.light,
      ),
      child: Material(
        color: background,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: height,
            // The bar stays this high, so large text grows only so far.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < _destinations.length; i++)
                    Expanded(child: _destination(context, i)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _destination(BuildContext context, int index) {
    final (:icon, :label) = _destinations[index];
    final selected = index == selectedIndex;
    final color = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    final position = MaterialLocalizations.of(context)
        .tabLabel(tabIndex: index + 1, tabCount: _destinations.length);
    void select() => onSelected(index);
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: '$label\n$position',
      onTap: select,
      excludeSemantics: true,
      child: InkWell(
        onTap: select,
        splashColor: color.withValues(alpha: 0.08),
        highlightColor: color.withValues(alpha: 0.04),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (theme.textTheme.labelLarge ?? const TextStyle())
                    .copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
