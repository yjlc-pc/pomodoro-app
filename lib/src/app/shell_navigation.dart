import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// One shell destination, shared by the bottom bar, the navigation rail and the
/// wrist icon strip so the icon/label mapping has a single source of truth.
class ShellDestination {
  const ShellDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

List<ShellDestination> shellDestinations(AppLocalizations l10n) => [
  ShellDestination(
    icon: Icons.timer_outlined,
    selectedIcon: Icons.timer,
    label: l10n.navTimer,
  ),
  ShellDestination(
    icon: Icons.checklist_outlined,
    selectedIcon: Icons.checklist,
    label: l10n.navTodo,
  ),
  ShellDestination(
    icon: Icons.bar_chart_outlined,
    selectedIcon: Icons.bar_chart,
    label: l10n.navStats,
  ),
  ShellDestination(
    icon: Icons.history_outlined,
    selectedIcon: Icons.history,
    label: l10n.navHistory,
  ),
];

List<NavigationDestination> navigationDestinations(AppLocalizations l10n) => [
  for (final d in shellDestinations(l10n))
    NavigationDestination(
      icon: Icon(d.icon),
      selectedIcon: Icon(d.selectedIcon),
      label: d.label,
    ),
];

List<NavigationRailDestination> navigationRailDestinations(
  AppLocalizations l10n,
) => [
  for (final d in shellDestinations(l10n))
    NavigationRailDestination(
      icon: Icon(d.icon),
      selectedIcon: Icon(d.selectedIcon),
      label: Text(d.label),
    ),
];

/// Icon-only navigation rail for a watch face.
///
/// The bottom [NavigationBar] is 80dp tall, which is half of a 160dp screen, so
/// the destinations move to the left edge as a 36dp strip. Each destination is
/// an equal share of the full height (`Expanded`, not a fixed 40dp) so it can
/// never overflow a shorter face — the stock bottom bar is the single biggest
/// reason the app was unusable at this size.
class WristNav extends StatelessWidget {
  const WristNav({super.key, required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  /// 36dp leaves 124dp for the page on a 160dp face.
  static const double _width = 36;

  /// The selection pill: icon 20dp + 4dp breathing room on each side, inside
  /// the 36dp strip.
  static const double _pill = 28;

  @override
  Widget build(BuildContext context) {
    final items = shellDestinations(AppLocalizations.of(context));
    return SizedBox(
      width: _width,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: WristNavItem(
                icon: items[i].icon,
                selectedIcon: items[i].selectedIcon,
                label: items[i].label,
                selected: i == index,
                onTap: () => onSelect(i),
              ),
            ),
        ],
      ),
    );
  }
}

class WristNavItem extends StatelessWidget {
  const WristNavItem({
    super.key,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // No visible label: at 36dp wide a caption would either wrap or steal the
    // icon's height. The label survives as the tooltip and the a11y name.
    return Tooltip(
      message: label,
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9),
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: WristNav._pill,
              height: WristNav._pill,
              decoration: BoxDecoration(
                color: selected
                    ? scheme.secondaryContainer
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                selected ? selectedIcon : icon,
                size: 20,
                color: selected
                    ? scheme.onSecondaryContainer
                    : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
