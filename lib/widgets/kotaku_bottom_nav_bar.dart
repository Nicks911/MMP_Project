import 'package:flutter/material.dart';

import '../app/design_tokens.dart';

/// Navigation item data for [KotaKuBottomNavBar].
class KotaKuNavItem {
  const KotaKuNavItem({
    required this.icon,
    required this.label,
    this.selectedIcon,
    this.badgeCount = 0,
    this.key,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final int badgeCount;
  final Key? key;
}

/// Center elevated circular button configuration for [KotaKuBottomNavBar].
class KotaKuCenterAction {
  const KotaKuCenterAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.selectedIcon,
    this.selected = false,
    this.badgeCount = 0,
    this.key,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String tooltip;
  final VoidCallback onTap;
  final bool selected;
  final int badgeCount;
  final Key? key;
}

/// Bottom navigation bar matching the elevated center-circle style:
/// symmetric side tabs (`leftItems` and `rightItems`) with outline icons and
/// concise labels, plus a prominent protruding circular primary action button
/// in the center.
class KotaKuBottomNavBar extends StatelessWidget {
  const KotaKuBottomNavBar({
    super.key,
    required this.leftItems,
    required this.rightItems,
    required this.selectedSideIndex,
    required this.onSideSelected,
    required this.centerAction,
  });

  final List<KotaKuNavItem> leftItems;
  final List<KotaKuNavItem> rightItems;

  /// Index across `[...leftItems, ...rightItems]`, or `null` when the center
  /// action itself is the active tab.
  final int? selectedSideIndex;
  final ValueChanged<int> onSideSelected;
  final KotaKuCenterAction centerAction;

  static const double _barHeight = 68;
  static const double _buttonSize = 56;
  static const double _protrusion = 14;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return RepaintBoundary(
      child: SizedBox(
        height: _barHeight + _protrusion + bottomInset,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Positioned(
              top: _protrusion,
              left: 0,
              right: 0,
              bottom: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border(top: BorderSide(color: c.border, width: 1)),
                ),
                child: Padding(
                  padding: EdgeInsets.only(
                    left: 6,
                    right: 6,
                    bottom: bottomInset,
                  ),
                  child: SizedBox(
                    height: _barHeight,
                    child: Row(
                      children: [
                        for (var i = 0; i < leftItems.length; i++)
                          Expanded(
                            child: _SideNavButton(
                              item: leftItems[i],
                              selected: selectedSideIndex == i,
                              onTap: () => onSideSelected(i),
                            ),
                          ),
                        const SizedBox(width: _buttonSize + 18),
                        for (var i = 0; i < rightItems.length; i++)
                          Expanded(
                            child: _SideNavButton(
                              item: rightItems[i],
                              selected:
                                  selectedSideIndex == leftItems.length + i,
                              onTap: () => onSideSelected(leftItems.length + i),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              child: _CenterActionButton(action: centerAction),
            ),
          ],
        ),
      ),
    );
  }
}

class _SideNavButton extends StatelessWidget {
  const _SideNavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final KotaKuNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final color = selected ? c.primary : c.textMuted;

    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: InkWell(
        key: item.key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusButton),
        child: SizedBox(
          height: KotaKuBottomNavBar._barHeight,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    selected ? (item.selectedIcon ?? item.icon) : item.icon,
                    size: 24,
                    color: color,
                  ),
                  if (item.badgeCount > 0)
                    Positioned(
                      right: -10,
                      top: -5,
                      child: _NavCountBadge(count: item.badgeCount),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CenterActionButton extends StatelessWidget {
  const _CenterActionButton({required this.action});

  final KotaKuCenterAction action;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconData = action.selected
        ? (action.selectedIcon ?? action.icon)
        : action.icon;

    return Semantics(
      button: true,
      selected: action.selected,
      label: action.tooltip,
      child: Tooltip(
        message: action.tooltip,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: KotaKuBottomNavBar._buttonSize,
              height: KotaKuBottomNavBar._buttonSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.primary,
                border: action.selected
                    ? Border.all(color: c.surface, width: 2.5)
                    : null,
                boxShadow: [
                  BoxShadow(
                    color: c.primary.withValues(alpha: isDark ? 0.35 : 0.28),
                    blurRadius: 16,
                    spreadRadius: 1,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: action.key,
                  onTap: action.onTap,
                  child: Center(
                    child: Icon(iconData, size: 26, color: c.onPrimary),
                  ),
                ),
              ),
            ),
            if (action.badgeCount > 0)
              Positioned(
                right: -2,
                top: -2,
                child: _NavCountBadge(count: action.badgeCount),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavCountBadge extends StatelessWidget {
  const _NavCountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final label = count > 99 ? '99+' : '$count';
    return ExcludeSemantics(
      child: Container(
        constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(
          color: c.danger,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: c.surface, width: 1.5),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          textScaler: const TextScaler.linear(1.0),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            height: 1.1,
          ),
        ),
      ),
    );
  }
}
