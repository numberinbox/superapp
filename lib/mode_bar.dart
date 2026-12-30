import 'package:core/presentation/resources/numberinbox_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:numberinbox_calendar/numberinbox_calendar.dart';
import 'package:twake_chat/config/numberinbox_chat_brand.dart';

/// Switches between Mail, Chat and Calendar. Each destination owns its selection colour,
/// and the visible app supplies the background and brightness.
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
    (icon: Icons.calendar_today_outlined, label: 'Calendar'),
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
    final (accent, tint) = switch (index) {
      1 => NumberInboxChatBrand.selectedTab(theme.brightness),
      2 => NumberInboxCalendarBrand.selectedTab(theme.brightness),
      _ => (NumberInboxPalette.interactiveAccent, const Color(0xFFEDF9FB)),
    };
    final color = selected ? accent : theme.colorScheme.onSurfaceVariant;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 8),
          Flexible(
            // Smaller rather than cut off.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: (theme.textTheme.labelLarge ?? const TextStyle())
                    .copyWith(
                      color: color,
                      fontWeight: selected ? FontWeight.w700 : null,
                    ),
              ),
            ),
          ),
        ],
      ),
    );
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
        child: Center(
          child: selected
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    color: tint,
                    borderRadius: BorderRadius.circular(height / 2),
                  ),
                  child: content,
                )
              : content,
        ),
      ),
    );
  }
}
