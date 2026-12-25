import 'package:flutter/material.dart';

import '../app/design_tokens.dart';

/// Destination entry for [KotaKuAdaptiveScaffold]'s tablet/desktop sidebar.
class KotaKuSidebarDestination {
  const KotaKuSidebarDestination({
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

/// Optional primary CTA button displayed at the top of the sidebar in
/// [KotaKuAdaptiveScaffold] (for example "Buat Laporan" or "Masuk").
class KotaKuSidebarPrimaryAction {
  const KotaKuSidebarPrimaryAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.tooltip,
    this.badgeCount = 0,
    this.selected = false,
    this.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? tooltip;
  final int badgeCount;
  final bool selected;
  final Key? key;
}

/// Responsive application shell that switches between:
/// - `< 840 dp`: standard [Scaffold] with [mobileBottomNavBar]
/// - `840..1099 dp`: compact 84 dp navigation rail with tooltips
/// - `>= 1100 dp`: extended 244 dp civic sidebar with brand header & labels
///
/// Only one navigation surface (either mobile bottom bar OR sidebar) is mounted
/// at a time so destination [Key]s are never duplicated in the widget tree.
class KotaKuAdaptiveScaffold extends StatelessWidget {
  const KotaKuAdaptiveScaffold({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.body,
    required this.mobileBottomNavBar,
    this.appBar,
    this.sidebarBrandTitle = 'KotaKu Lapor',
    this.sidebarSubtitle,
    this.primaryAction,
    this.sidebarFooter,
  });

  final List<KotaKuSidebarDestination> destinations;
  final int? selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget body;
  final Widget mobileBottomNavBar;
  final PreferredSizeWidget? appBar;
  final String sidebarBrandTitle;
  final String? sidebarSubtitle;
  final KotaKuSidebarPrimaryAction? primaryAction;
  final Widget? sidebarFooter;

  static const double _railWidth = 84;
  static const double _extendedWidth = 244;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;

        if (maxWidth < KotaKuLayout.expandedMinWidth) {
          return Scaffold(
            appBar: appBar,
            body: body,
            bottomNavigationBar: mobileBottomNavBar,
          );
        }

        final isExtended = maxWidth >= KotaKuLayout.desktopSidebarMinWidth;
        final sidebarWidth = isExtended ? _extendedWidth : _railWidth;

        return Scaffold(
          backgroundColor: c.background,
          resizeToAvoidBottomInset: false,
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _AdaptiveSidebar(
                width: sidebarWidth,
                isExtended: isExtended,
                brandTitle: sidebarBrandTitle,
                subtitle: sidebarSubtitle,
                primaryAction: primaryAction,
                destinations: destinations,
                selectedIndex: selectedIndex,
                onDestinationSelected: onDestinationSelected,
                footer: sidebarFooter,
              ),
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeLeft: true,
                  child: Scaffold(
                    backgroundColor: c.background,
                    appBar: appBar,
                    body: body,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Centers [child] cleanly within [maxWidth] on large screens.
class KotaKuPageContainer extends StatelessWidget {
  const KotaKuPageContainer({
    super.key,
    required this.child,
    this.maxWidth = KotaKuLayout.contentMaxWidth,
    this.padding,
    this.alignment = Alignment.topCenter,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final content = padding != null
        ? Padding(padding: padding!, child: child)
        : child;
    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: content,
      ),
    );
  }
}

class _AdaptiveSidebar extends StatelessWidget {
  const _AdaptiveSidebar({
    required this.width,
    required this.isExtended,
    required this.brandTitle,
    required this.subtitle,
    required this.primaryAction,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.footer,
  });

  final double width;
  final bool isExtended;
  final String brandTitle;
  final String? subtitle;
  final KotaKuSidebarPrimaryAction? primaryAction;
  final List<KotaKuSidebarDestination> destinations;
  final int? selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);

    return Container(
      width: width,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(right: BorderSide(color: c.border, width: 1)),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: isExtended
              ? CrossAxisAlignment.stretch
              : CrossAxisAlignment.center,
          children: [
            _SidebarBrandHeader(
              isExtended: isExtended,
              title: brandTitle,
              subtitle: subtitle,
            ),
            if (primaryAction != null)
              _SidebarPrimaryActionButton(
                action: primaryAction!,
                isExtended: isExtended,
              ),
            Divider(height: 1, color: c.border),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: isExtended ? 12 : 10,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: isExtended
                      ? CrossAxisAlignment.stretch
                      : CrossAxisAlignment.center,
                  children: [
                    for (var i = 0; i < destinations.length; i++) ...[
                      if (i > 0) const SizedBox(height: 4),
                      _SidebarDestinationTile(
                        destination: destinations[i],
                        selected: selectedIndex == i,
                        isExtended: isExtended,
                        onTap: () => onDestinationSelected(i),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (footer != null) ...[
              Divider(height: 1, color: c.border),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isExtended ? 12 : 8,
                  vertical: 10,
                ),
                child: footer!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SidebarBrandHeader extends StatelessWidget {
  const _SidebarBrandHeader({
    required this.isExtended,
    required this.title,
    this.subtitle,
  });

  final bool isExtended;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final hasSubtitle = subtitle != null && subtitle!.trim().isNotEmpty;

    final badge = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: c.primarySoft,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusButton),
        border: Border.all(color: c.primary.withValues(alpha: 0.25), width: 1),
      ),
      child: Icon(Icons.location_city_rounded, size: 20, color: c.primary),
    );

    if (!isExtended) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
        child: Tooltip(
          message: hasSubtitle ? '$title · $subtitle' : title,
          child: badge,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Row(
        children: [
          badge,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    height: 1.2,
                  ),
                ),
                if (hasSubtitle) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      height: 1.25,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarPrimaryActionButton extends StatelessWidget {
  const _SidebarPrimaryActionButton({
    required this.action,
    required this.isExtended,
  });

  final KotaKuSidebarPrimaryAction action;
  final bool isExtended;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final tooltipMessage = action.tooltip ?? action.label;
    final bgColor = action.selected ? c.primaryHover : c.primary;

    if (!isExtended) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(0, 2, 0, 14),
        child: Semantics(
          button: true,
          selected: action.selected,
          label: tooltipMessage,
          child: Tooltip(
            message: tooltipMessage,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                SizedBox(
                  width: 48,
                  height: 48,
                  child: FilledButton(
                    key: action.key,
                    onPressed: action.onTap,
                    style: FilledButton.styleFrom(
                      backgroundColor: bgColor,
                      foregroundColor: c.onPrimary,
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(48, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          KotaKuLayout.radiusCard,
                        ),
                        side: action.selected
                            ? BorderSide(color: c.primarySoft, width: 2)
                            : BorderSide.none,
                      ),
                    ),
                    child: Icon(action.icon, size: 22),
                  ),
                ),
                if (action.badgeCount > 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: _SidebarCountBadge(count: action.badgeCount),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
      child: Tooltip(
        message: tooltipMessage,
        child: SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: action.key,
            onPressed: action.onTap,
            style: FilledButton.styleFrom(
              backgroundColor: bgColor,
              foregroundColor: c.onPrimary,
              minimumSize: const Size(0, KotaKuLayout.minTouchTarget),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(KotaKuLayout.radiusButton),
                side: action.selected
                    ? BorderSide(color: c.primarySoft, width: 2)
                    : BorderSide.none,
              ),
            ),
            icon: Icon(action.icon, size: 20),
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    action.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (action.badgeCount > 0) ...[
                  const SizedBox(width: 8),
                  _SidebarCountBadge(
                    count: action.badgeCount,
                    onDarkBackground: true,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarDestinationTile extends StatelessWidget {
  const _SidebarDestinationTile({
    required this.destination,
    required this.selected,
    required this.isExtended,
    required this.onTap,
  });

  final KotaKuSidebarDestination destination;
  final bool selected;
  final bool isExtended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final iconData = selected
        ? (destination.selectedIcon ?? destination.icon)
        : destination.icon;
    final iconColor = selected ? c.primary : c.textMuted;
    final textColor = selected ? c.primary : c.textSecondary;

    final tile = Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: Material(
        color: selected ? c.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusButton),
        child: InkWell(
          key: destination.key,
          onTap: onTap,
          borderRadius: BorderRadius.circular(KotaKuLayout.radiusButton),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: KotaKuLayout.minTouchTarget,
              minWidth: isExtended ? 0 : 56,
            ),
            child: isExtended
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Icon(iconData, size: 22, color: iconColor),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            destination.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: textColor,
                              fontSize: 14,
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              height: 1.25,
                            ),
                          ),
                        ),
                        if (destination.badgeCount > 0) ...[
                          const SizedBox(width: 8),
                          _SidebarCountBadge(count: destination.badgeCount),
                        ],
                      ],
                    ),
                  )
                : SizedBox(
                    width: 56,
                    height: KotaKuLayout.minTouchTarget,
                    child: Center(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Icon(iconData, size: 24, color: iconColor),
                          if (destination.badgeCount > 0)
                            Positioned(
                              right: -10,
                              top: -6,
                              child: _SidebarCountBadge(
                                count: destination.badgeCount,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );

    if (isExtended) return tile;

    return Tooltip(
      message: destination.label,
      child: tile,
    );
  }
}

class _SidebarCountBadge extends StatelessWidget {
  const _SidebarCountBadge({
    required this.count,
    this.onDarkBackground = false,
  });

  final int count;
  final bool onDarkBackground;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final label = count > 99 ? '99+' : '$count';

    return ExcludeSemantics(
      child: Container(
        constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
        decoration: BoxDecoration(
          color: onDarkBackground ? c.surface : c.primary,
          borderRadius: BorderRadius.circular(999),
          border: onDarkBackground
              ? null
              : Border.all(color: c.surface, width: 1.5),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          textScaler: const TextScaler.linear(1.0),
          style: TextStyle(
            color: onDarkBackground ? c.primary : c.onPrimary,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            height: 1.1,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
