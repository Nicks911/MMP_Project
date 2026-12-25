import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../app/design_tokens.dart';
import '../config/env_config.dart';
import '../models/app_user.dart';
import '../models/city_report.dart';
import '../services/reverse_geocoding_service.dart';
import '../state/auth_store.dart';
import '../state/citizen_store.dart';
import '../widgets/edit_profile_dialog.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/kotaku_adaptive_scaffold.dart';
import '../widgets/kotaku_bottom_nav_bar.dart';
import '../widgets/offline_banner.dart';
import '../widgets/report_card.dart';
import '../widgets/report_card_skeleton.dart';
import '../widgets/report_status_style.dart';
import 'ai_assistant_page.dart';
import 'create_report_page.dart';
import 'my_reports_page.dart';
import 'notification_page.dart';
import 'report_detail_page.dart';
import 'settings_page.dart';

/// Main Citizen Shell containing the 5-tab navigation structure for Warga
/// matching `design.md` Section 4 & Section 6.2:
/// - Tab 1: Beranda (`/home`)
/// - Tab 2: Peta (`/map`)
/// - Tab 3: Lapor (`/report/new` - Center Action)
/// - Tab 4: Asisten (`/ai`)
/// - Tab 5: Profil (`/profile`)
class CitizenShell extends StatefulWidget {
  const CitizenShell({
    super.key,
    required this.store,
    required this.user,
    required this.onLogout,
    this.authStore,
    this.onRequestLogin,
    this.themeMode = ThemeMode.system,
    this.onThemeModeChanged,
  });

  final CitizenStore store;
  final AppUser user;
  final AuthStore? authStore;
  final VoidCallback onLogout;
  final VoidCallback? onRequestLogin;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode>? onThemeModeChanged;

  @override
  State<CitizenShell> createState() => _CitizenShellState();
}

class _CitizenShellState extends State<CitizenShell> {
  int _tab = 0;

  /// Tabs opened at least once. Heavy tabs (the map) are only built after the
  /// first visit so OSM tiles are not requested until needed.
  final Set<int> _visitedTabs = {0};

  bool get _isGuest => widget.user.isGuest;

  void _requestLogin() {
    Navigator.of(context).popUntil((route) => route.isFirst);
    widget.onRequestLogin?.call();
  }

  void _openCreateReport() {
    if (_isGuest) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Mode Tamu tidak dapat membuat laporan. Silakan masuk terlebih dahulu.',
          ),
          action: widget.onRequestLogin == null
              ? null
              : SnackBarAction(label: 'Masuk', onPressed: _requestLogin),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CreateReportPage(store: widget.store),
      ),
    );
  }

  void _openReport(CityReport report) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReportDetailPage(
          store: widget.store,
          reportId: report.id,
          currentUser: widget.user,
          onRequestLogin: widget.onRequestLogin == null ? null : _requestLogin,
        ),
      ),
    );
  }

  Future<void> _confirmClearChatHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus riwayat chat?'),
        content: const Text('Percakapan dengan Asisten Kota akan dibersihkan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      widget.store.clearChatHistory();
    }
  }

  void _openNotifications() {
    if (_isGuest) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationPage(
          store: widget.store,
          currentUser: widget.user,
          authStore: widget.authStore,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const titles = ['KotaKu Lapor', 'Peta Situasi', 'Asisten Kota', 'Profil'];
    final activeTab = _isGuest ? _tab.clamp(0, 1) : _tab;

    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final unreadCount = _isGuest
            ? 0
            : widget.store.unreadNotificationCountForRole(
                widget.user.role,
                userId: widget.user.id,
              );
        final isWideViewport =
            MediaQuery.sizeOf(context).width >= KotaKuLayout.expandedMinWidth;

        final destinations = _isGuest
            ? const [
                KotaKuSidebarDestination(
                  key: ValueKey('citizen-nav-home'),
                  icon: Icons.home_outlined,
                  selectedIcon: Icons.home_rounded,
                  label: 'Beranda',
                ),
                KotaKuSidebarDestination(
                  key: ValueKey('citizen-nav-map'),
                  icon: Icons.map_outlined,
                  selectedIcon: Icons.map_rounded,
                  label: 'Peta',
                ),
              ]
            : const [
                KotaKuSidebarDestination(
                  key: ValueKey('citizen-nav-home'),
                  icon: Icons.home_outlined,
                  selectedIcon: Icons.home_rounded,
                  label: 'Beranda',
                ),
                KotaKuSidebarDestination(
                  key: ValueKey('citizen-nav-map'),
                  icon: Icons.map_outlined,
                  selectedIcon: Icons.map_rounded,
                  label: 'Peta',
                ),
                KotaKuSidebarDestination(
                  key: ValueKey('citizen-nav-assistant'),
                  icon: Icons.smart_toy_outlined,
                  selectedIcon: Icons.smart_toy_rounded,
                  label: 'Asisten',
                ),
                KotaKuSidebarDestination(
                  key: ValueKey('citizen-nav-profile'),
                  icon: Icons.person_outline_rounded,
                  selectedIcon: Icons.person_rounded,
                  label: 'Profil',
                ),
              ];

        final primaryAction = _isGuest
            ? (widget.onRequestLogin == null
                  ? null
                  : KotaKuSidebarPrimaryAction(
                      key: const ValueKey('guest-sidebar-login-button'),
                      icon: Icons.login_rounded,
                      label: 'Masuk',
                      tooltip: 'Masuk ke akun KotaKu Lapor',
                      onTap: _requestLogin,
                    ))
            : KotaKuSidebarPrimaryAction(
                key: const ValueKey('create-report'),
                icon: Icons.campaign_outlined,
                label: 'Buat Laporan',
                tooltip: 'Buat Laporan',
                onTap: _openCreateReport,
              );

        return KotaKuAdaptiveScaffold(
          destinations: destinations,
          selectedIndex: activeTab,
          onDestinationSelected: (index) => setState(() {
            _tab = index;
            _visitedTabs.add(index);
          }),
          sidebarBrandTitle: 'KotaKu Lapor',
          sidebarSubtitle: _isGuest ? 'Mode Tamu' : 'Forum Warga',
          primaryAction: primaryAction,
          appBar: activeTab == 0
              ? null
              : AppBar(
                  titleSpacing: isWideViewport
                      ? 24
                      : KotaKuLayout.screenPaddingX,
                  title: Text(titles[activeTab]),
                  actions: [
                    if (!_isGuest &&
                        activeTab == 2 &&
                        widget.store.chatHistory.isNotEmpty)
                      IconButton(
                        tooltip: 'Hapus riwayat chat',
                        onPressed: _confirmClearChatHistory,
                        icon: const Icon(Icons.delete_sweep_outlined),
                      ),
                    if (_isGuest)
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: _GuestLoginPillButton(
                          buttonKey: const ValueKey('guest-map-login-button'),
                          onPressed: widget.onRequestLogin == null
                              ? null
                              : _requestLogin,
                        ),
                      )
                    else ...[
                      _NotificationBellButton(
                        unreadCount: unreadCount,
                        onPressed: _openNotifications,
                      ),
                      const SizedBox(width: 4),
                    ],
                  ],
                ),
          body: IndexedStack(
            index: activeTab,
            children: _isGuest
                ? [
                    _HomeTab(
                      store: widget.store,
                      user: widget.user,
                      unreadNotificationCount: 0,
                      onOpenNotifications: _openNotifications,
                      onOpenCreateReport: _openCreateReport,
                      onOpenReport: _openReport,
                      onRequestLogin: widget.onRequestLogin == null
                          ? null
                          : _requestLogin,
                    ),
                    _visitedTabs.contains(1)
                        ? _CitizenMapTab(
                            store: widget.store,
                            onReportTap: _openReport,
                          )
                        : const SizedBox.shrink(),
                  ]
                : [
                    _HomeTab(
                      store: widget.store,
                      user: widget.user,
                      unreadNotificationCount: unreadCount,
                      onOpenNotifications: _openNotifications,
                      onOpenCreateReport: _openCreateReport,
                      onOpenReport: _openReport,
                    ),
                    _visitedTabs.contains(1)
                        ? _CitizenMapTab(
                            store: widget.store,
                            onReportTap: _openReport,
                          )
                        : const SizedBox.shrink(),
                    AiAssistantPage(store: widget.store, showAppBar: false),
                    _ProfileTab(
                      user: widget.user,
                      store: widget.store,
                      authStore: widget.authStore,
                      themeMode: widget.themeMode,
                      onThemeModeChanged: widget.onThemeModeChanged,
                      onLogout: widget.onLogout,
                    ),
                  ],
          ),
          mobileBottomNavBar: _isGuest
              ? _GuestBottomNavBar(
                  selectedIndex: activeTab,
                  onSelected: (index) => setState(() {
                    _tab = index;
                    _visitedTabs.add(index);
                  }),
                )
              : KotaKuBottomNavBar(
                  leftItems: const [
                    KotaKuNavItem(
                      key: ValueKey('citizen-nav-home'),
                      icon: Icons.home_outlined,
                      selectedIcon: Icons.home_rounded,
                      label: 'Beranda',
                    ),
                    KotaKuNavItem(
                      key: ValueKey('citizen-nav-map'),
                      icon: Icons.map_outlined,
                      selectedIcon: Icons.map_rounded,
                      label: 'Peta',
                    ),
                  ],
                  rightItems: const [
                    KotaKuNavItem(
                      key: ValueKey('citizen-nav-assistant'),
                      icon: Icons.smart_toy_outlined,
                      selectedIcon: Icons.smart_toy_rounded,
                      label: 'Asisten',
                    ),
                    KotaKuNavItem(
                      key: ValueKey('citizen-nav-profile'),
                      icon: Icons.person_outline_rounded,
                      selectedIcon: Icons.person_rounded,
                      label: 'Profil',
                    ),
                  ],
                  selectedSideIndex: activeTab,
                  onSideSelected: (index) => setState(() {
                    _tab = index;
                    _visitedTabs.add(index);
                  }),
                  centerAction: KotaKuCenterAction(
                    key: const ValueKey('create-report'),
                    icon: Icons.campaign_outlined,
                    tooltip: 'Buat Laporan',
                    onTap: _openCreateReport,
                  ),
                ),
        );
      },
    );
  }
}

class _GuestLoginPillButton extends StatelessWidget {
  const _GuestLoginPillButton({
    required this.onPressed,
    this.buttonKey,
  });

  final VoidCallback? onPressed;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return FilledButton.icon(
      key: buttonKey,
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: c.primary,
        foregroundColor: c.onPrimary,
        minimumSize: const Size(0, 38),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        textStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      icon: const Icon(Icons.login_rounded, size: 16),
      label: const Text('Masuk'),
    );
  }
}

class _GuestBottomNavBar extends StatelessWidget {
  const _GuestBottomNavBar({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const double _barHeight = 68;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    const items = <(Key, IconData, IconData, String)>[
      (
        ValueKey('citizen-nav-home'),
        Icons.home_outlined,
        Icons.home_rounded,
        'Beranda',
      ),
      (
        ValueKey('citizen-nav-map'),
        Icons.map_outlined,
        Icons.map_rounded,
        'Peta',
      ),
    ];

    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.border, width: 1)),
        ),
        child: Padding(
          padding: EdgeInsets.only(left: 16, right: 16, bottom: bottomInset),
          child: SizedBox(
            height: _barHeight,
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: selectedIndex == i,
                      label: items[i].$4,
                      child: InkWell(
                        key: items[i].$1,
                        onTap: () => onSelected(i),
                        borderRadius: BorderRadius.circular(
                          KotaKuLayout.radiusButton,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              selectedIndex == i ? items[i].$3 : items[i].$2,
                              size: 24,
                              color: selectedIndex == i
                                  ? c.primary
                                  : c.textMuted,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              items[i].$4,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: selectedIndex == i
                                    ? c.primary
                                    : c.textMuted,
                                fontSize: 12,
                                fontWeight: selectedIndex == i
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationBellButton extends StatelessWidget {
  const _NotificationBellButton({
    required this.unreadCount,
    required this.onPressed,
  });

  final int unreadCount;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Stack(
      alignment: Alignment.center,
      children: [
        IconButton(
          tooltip: 'Notifikasi',
          onPressed: onPressed,
          icon: const Icon(Icons.notifications_none_rounded),
        ),
        if (unreadCount > 0)
          Positioned(
            top: 9,
            right: 9,
            child: IgnorePointer(
              child: Container(
                constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: c.primary,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: c.surface, width: 1.5),
                ),
                alignment: Alignment.center,
                child: Text(
                  unreadCount > 99 ? '99+' : '$unreadCount',
                  style: TextStyle(
                    color: c.onPrimary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _HomeTab extends StatefulWidget {
  const _HomeTab({
    required this.store,
    required this.user,
    required this.unreadNotificationCount,
    required this.onOpenNotifications,
    required this.onOpenCreateReport,
    required this.onOpenReport,
    this.onRequestLogin,
  });

  final CitizenStore store;
  final AppUser user;
  final int unreadNotificationCount;
  final VoidCallback onOpenNotifications;
  final VoidCallback onOpenCreateReport;
  final ValueChanged<CityReport> onOpenReport;
  final VoidCallback? onRequestLogin;

  bool get isGuest => user.isGuest;

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  final _searchController = TextEditingController();
  String _category = 'Semua';
  String _sort = 'Terbaru';
  String _status = 'Semua status';
  Position? _userPosition;
  bool _isRefreshing = false;

  static const _categories = [
    'Semua',
    'Jalan',
    'Sampah',
    'Banjir & Drainase',
    'Lampu Jalan',
    'Fasilitas Umum',
    'Pohon Tumbang',
  ];

  static const _statusOptions = <(String, IconData)>[
    ('Semua status', Icons.layers_outlined),
    ('Dilaporkan', Icons.campaign_rounded),
    ('Diproses', Icons.engineering_rounded),
    ('Selesai', Icons.check_circle_rounded),
    ('Tidak Dapat Diselesaikan', Icons.block_rounded),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasActiveStatusFilter => _status != 'Semua status';

  bool get _hasAnyFilter =>
      _category != 'Semua' ||
      _status != 'Semua status' ||
      _searchController.text.trim().isNotEmpty;

  Widget _centered({
    required double maxWidth,
    required Widget child,
    EdgeInsetsGeometry? padding,
  }) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: padding != null ? Padding(padding: padding, child: child) : child,
      ),
    );
  }

  Widget _buildReportCard(CityReport report) {
    final distanceMeters = _userPosition == null
        ? null
        : const Distance().as(
            LengthUnit.Meter,
            LatLng(_userPosition!.latitude, _userPosition!.longitude),
            LatLng(report.latitude, report.longitude),
          );
    return ReportCard(
      report: report,
      distanceMeters: distanceMeters,
      onTap: () => widget.onOpenReport(report),
      onVote: widget.isGuest || report.isMine
          ? null
          : () => widget.store.toggleUpvote(report.id),
      onShare: () => _shareReport(report),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final store = widget.store;

    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final allCount = store.reports.length;
        final reports = _filteredReports();

        return LayoutBuilder(
          builder: (context, constraints) {
            final availableWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : MediaQuery.sizeOf(context).width;
            final viewportWidth = MediaQuery.sizeOf(context).width;
            final isWide = availableWidth >= KotaKuLayout.expandedMinWidth;
            final isTwoColumn = availableWidth >= 960;
            final hasExtendedSidebar =
                viewportWidth >= KotaKuLayout.desktopSidebarMinWidth;
            final scaledBody = MediaQuery.textScalerOf(context).scale(14);
            final largeText = scaledBody >= 20;
            final contentMaxWidth = isTwoColumn
                ? KotaKuLayout.wideMaxWidth
                : KotaKuLayout.forumMaxWidth;
            final horizontalPadding = isWide ? 24.0 : 16.0;

            final headerTitle = hasExtendedSidebar
                ? (widget.isGuest ? 'Jelajah Laporan' : 'Forum Warga')
                : 'KotaKu Lapor';
            final headerSubtitle = hasExtendedSidebar
                ? (store.isLoadingReports && allCount == 0
                      ? (widget.isGuest
                            ? 'Mode Tamu · Memuat laporan...'
                            : 'Memuat laporan...')
                      : (widget.isGuest
                            ? 'Mode Tamu · $allCount laporan aktif'
                            : '$allCount laporan aktif'))
                : (store.isLoadingReports && allCount == 0
                      ? (widget.isGuest
                            ? 'Mode Tamu · Memuat laporan...'
                            : 'Forum Warga · Memuat laporan...')
                      : (widget.isGuest
                            ? 'Mode Tamu · $allCount laporan aktif'
                            : 'Forum Warga · $allCount laporan aktif'));

            return RefreshIndicator(
              color: c.primary,
              onRefresh: _handleRefresh,
              child: CustomScrollView(
                key: const PageStorageKey('report-feed'),
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverAppBar(
                    floating: true,
                    snap: true,
                    pinned: false,
                    elevation: 0,
                    scrolledUnderElevation: 0,
                    backgroundColor: c.surface,
                    surfaceTintColor: Colors.transparent,
                    titleSpacing: isWide ? 24 : KotaKuLayout.screenPaddingX,
                    toolbarHeight: largeText ? 76 : 60,
                    title: Row(
                      children: [
                        if (!hasExtendedSidebar) ...[
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: c.primarySoft,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: c.primary.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Icon(
                              Icons.location_city_rounded,
                              size: 19,
                              color: c.primary,
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                headerTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: c.textPrimary,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.25,
                                  height: 1.2,
                                ),
                              ),
                              Text(
                                headerSubtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: c.textMuted,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  height: 1.2,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      if (widget.isGuest)
                        Padding(
                          padding: EdgeInsets.only(right: isWide ? 20 : 12),
                          child: _GuestLoginPillButton(
                            buttonKey: const ValueKey('guest-login-button'),
                            onPressed: widget.onRequestLogin,
                          ),
                        )
                      else ...[
                        _NotificationBellButton(
                          unreadCount: widget.unreadNotificationCount,
                          onPressed: widget.onOpenNotifications,
                        ),
                        SizedBox(width: isWide ? 12 : 4),
                      ],
                    ],
                    bottom: PreferredSize(
                      preferredSize: const Size.fromHeight(1),
                      child: Divider(height: 1, color: c.border),
                    ),
                  ),
                  if (store.isOffline || store.pendingSyncCount > 0)
                    SliverToBoxAdapter(
                      child: OfflineBanner(
                        pendingSyncCount: store.pendingSyncCount,
                        onSync: store.syncOfflineReports,
                      ),
                    ),
                  SliverToBoxAdapter(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: c.surface,
                        border: Border(
                          bottom: BorderSide(color: c.border, width: 1),
                        ),
                      ),
                      child: _centered(
                        maxWidth: contentMaxWidth,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: EdgeInsets.fromLTRB(
                                horizontalPadding,
                                12,
                                horizontalPadding,
                                10,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      key: const ValueKey('forum-search-input'),
                                      controller: _searchController,
                                      onChanged: (_) => setState(() {}),
                                      textInputAction: TextInputAction.search,
                                      decoration: InputDecoration(
                                        hintText:
                                            'Cari laporan, jalan, atau pelapor...',
                                        prefixIcon: const Icon(
                                          Icons.search_rounded,
                                        ),
                                        isDense: true,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 12,
                                        ),
                                        suffixIcon:
                                            _searchController.text.isEmpty
                                            ? null
                                            : IconButton(
                                                tooltip: 'Hapus pencarian',
                                                onPressed: () {
                                                  _searchController.clear();
                                                  setState(() {});
                                                },
                                                icon: const Icon(
                                                  Icons.close_rounded,
                                                ),
                                              ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Tooltip(
                                    message: 'Filter status laporan',
                                    child: Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        Material(
                                          color: _hasActiveStatusFilter
                                              ? c.primarySoft
                                              : c.surface,
                                          borderRadius: BorderRadius.circular(
                                            KotaKuLayout.radiusButton,
                                          ),
                                          child: InkWell(
                                            key: const ValueKey(
                                              'forum-status-filter-button',
                                            ),
                                            onTap: _openStatusFilterSheet,
                                            borderRadius: BorderRadius.circular(
                                              KotaKuLayout.radiusButton,
                                            ),
                                            child: Container(
                                              height: 48,
                                              width: 48,
                                              decoration: BoxDecoration(
                                                border: Border.all(
                                                  color: _hasActiveStatusFilter
                                                      ? c.primary
                                                      : c.border,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      KotaKuLayout.radiusButton,
                                                    ),
                                              ),
                                              child: Icon(
                                                Icons.tune_rounded,
                                                color: _hasActiveStatusFilter
                                                    ? c.primary
                                                    : c.textPrimary,
                                              ),
                                            ),
                                          ),
                                        ),
                                        if (_hasActiveStatusFilter)
                                          Positioned(
                                            top: -3,
                                            right: -3,
                                            child: Container(
                                              width: 11,
                                              height: 11,
                                              decoration: BoxDecoration(
                                                color: c.primary,
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: c.surface,
                                                  width: 1.5,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              height: largeText ? 54 : 44,
                              child: ListView.separated(
                                padding: EdgeInsets.fromLTRB(
                                  horizontalPadding,
                                  0,
                                  horizontalPadding,
                                  10,
                                ),
                                scrollDirection: Axis.horizontal,
                                itemCount: _categories.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (context, index) {
                                  final item = _categories[index];
                                  final selected = _category == item;
                                  return ChoiceChip(
                                    avatar: item == 'Semua'
                                        ? null
                                        : Icon(
                                            reportCategoryIcon(item),
                                            size: 15,
                                            color: selected
                                                ? c.primary
                                                : c.textSecondary,
                                          ),
                                    label: Text(item),
                                    selected: selected,
                                    onSelected: (_) =>
                                        setState(() => _category = item),
                                    showCheckmark: false,
                                    selectedColor: c.primarySoft,
                                    backgroundColor: c.surfaceSubtle,
                                    side: BorderSide(
                                      color: selected
                                          ? c.primary
                                          : Colors.transparent,
                                    ),
                                    labelStyle: TextStyle(
                                      color: selected
                                          ? c.primary
                                          : c.textSecondary,
                                      fontWeight: selected
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      fontSize: 12,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: _centered(
                      maxWidth: contentMaxWidth,
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding,
                        12,
                        horizontalPadding,
                        4,
                      ),
                      child: widget.isGuest
                          ? _GuestModeBannerCard(
                              onLoginTap: widget.onRequestLogin,
                            )
                          : _ForumComposerCard(
                              user: widget.user,
                              onTap: widget.onOpenCreateReport,
                            ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: _centered(
                      maxWidth: contentMaxWidth,
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding,
                        8,
                        horizontalPadding,
                        6,
                      ),
                      child: _ForumSortBar(
                        selectedSort: _sort,
                        resultCount: reports.length,
                        onSelectSort: _selectSort,
                      ),
                    ),
                  ),
                  if (_hasActiveStatusFilter)
                    SliverToBoxAdapter(
                      child: _centered(
                        maxWidth: contentMaxWidth,
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          2,
                          horizontalPadding,
                          6,
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              InputChip(
                                avatar: Icon(
                                  Icons.filter_alt_outlined,
                                  size: 15,
                                  color: c.primary,
                                ),
                                label: Text('Status: $_status'),
                                onDeleted: () =>
                                    setState(() => _status = 'Semua status'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (_isRefreshing ||
                      (store.isLoadingReports && reports.isEmpty))
                    if (isTwoColumn)
                      SliverList.builder(
                        itemCount: 2,
                        itemBuilder: (context, rowIndex) {
                          final firstIndex = rowIndex * 2;
                          return _centered(
                            maxWidth: contentMaxWidth,
                            padding: EdgeInsets.symmetric(
                              horizontal: horizontalPadding,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: ReportCardSkeleton(
                                    showMedia: firstIndex == 0,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                const Expanded(
                                  child: ReportCardSkeleton(showMedia: false),
                                ),
                              ],
                            ),
                          );
                        },
                      )
                    else
                      SliverList.builder(
                        itemCount: 3,
                        itemBuilder: (context, index) => _centered(
                          maxWidth: contentMaxWidth,
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPadding,
                          ),
                          child: ReportCardSkeleton(showMedia: index == 0),
                        ),
                      )
                  else if (store.reportsSyncError != null && reports.isEmpty)
                    SliverToBoxAdapter(
                      child: _centered(
                        maxWidth: contentMaxWidth,
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          16,
                          horizontalPadding,
                          32,
                        ),
                        child: EmptyStateView(
                          key: const ValueKey('reports-sync-error-view'),
                          icon: Icons.cloud_off_rounded,
                          title: 'Laporan belum dapat dimuat',
                          message: store.reportsSyncError!,
                          actionLabel: 'Coba Lagi',
                          onAction: () => _handleRefresh(),
                        ),
                      ),
                    )
                  else if (reports.isEmpty)
                    SliverToBoxAdapter(
                      child: _centered(
                        maxWidth: contentMaxWidth,
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          24,
                          horizontalPadding,
                          36,
                        ),
                        child: EmptyStateView(
                          icon: Icons.search_off_rounded,
                          title: 'Tidak ada laporan ditemukan',
                          message: _hasAnyFilter
                              ? 'Ubah kata kunci, kategori, atau filter status.'
                              : widget.isGuest
                              ? 'Masuk untuk mulai melaporkan kondisi sekitar.'
                              : 'Jadilah warga pertama yang melaporkan kondisi sekitar.',
                          actionLabel: _hasAnyFilter
                              ? 'Reset Filter'
                              : widget.isGuest
                              ? 'Masuk'
                              : 'Buat Laporan',
                          onAction: _hasAnyFilter
                              ? () => setState(() {
                                  _searchController.clear();
                                  _category = 'Semua';
                                  _status = 'Semua status';
                                  _sort = 'Terbaru';
                                })
                              : widget.isGuest
                              ? widget.onRequestLogin
                              : widget.onOpenCreateReport,
                        ),
                      ),
                    )
                  else if (isTwoColumn)
                    SliverPadding(
                      padding: const EdgeInsets.only(top: 4, bottom: 32),
                      sliver: SliverList.builder(
                        itemCount: (reports.length + 1) ~/ 2,
                        itemBuilder: (context, rowIndex) {
                          final leftIndex = rowIndex * 2;
                          final rightIndex = leftIndex + 1;
                          return _centered(
                            maxWidth: contentMaxWidth,
                            padding: EdgeInsets.symmetric(
                              horizontal: horizontalPadding,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _buildReportCard(reports[leftIndex]),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: rightIndex < reports.length
                                      ? _buildReportCard(reports[rightIndex])
                                      : const SizedBox.shrink(),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.only(top: 4, bottom: 32),
                      sliver: SliverList.builder(
                        itemCount: reports.length,
                        itemBuilder: (context, index) => _centered(
                          maxWidth: contentMaxWidth,
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPadding,
                          ),
                          child: _buildReportCard(reports[index]),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _handleRefresh() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    try {
      await widget.store.refreshReports();
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  Future<void> _shareReport(CityReport report) async {
    final summary =
        '[KotaKu Lapor ${report.shortCode}] ${report.title}\n'
        'Status: ${report.status.label} · Kategori: ${report.category}\n'
        'Lokasi: ${report.address}';
    await Clipboard.setData(ClipboardData(text: summary));
    if (!mounted) return;
    _showMessage('Ringkasan laporan "${report.title}" disalin.');
  }

  Future<void> _openStatusFilterSheet() async {
    final c = KotaKuColors.of(context);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Filter Status Laporan',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (_hasActiveStatusFilter)
                      TextButton(
                        onPressed: () {
                          setState(() => _status = 'Semua status');
                          Navigator.pop(sheetContext);
                        },
                        child: const Text('Reset'),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _statusOptions.map((option) {
                    final (label, icon) = option;
                    final selected = _status == label;
                    return ChoiceChip(
                      key: ValueKey('status-sheet-option-$label'),
                      avatar: Icon(
                        icon,
                        size: 16,
                        color: selected ? c.primary : c.textSecondary,
                      ),
                      label: Text(label),
                      selected: selected,
                      showCheckmark: false,
                      selectedColor: c.primarySoft,
                      backgroundColor: c.surfaceSubtle,
                      side: BorderSide(
                        color: selected ? c.primary : c.border,
                      ),
                      labelStyle: TextStyle(
                        color: selected ? c.primary : c.textPrimary,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        fontSize: 13,
                      ),
                      onSelected: (_) {
                        setState(() => _status = label);
                        Navigator.pop(sheetContext);
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<CityReport> _filteredReports() {
    final query = _searchController.text.trim().toLowerCase();
    final reports = widget.store.reports.where((report) {
      final matchesCategory =
          _category == 'Semua' || report.category == _category;
      final matchesStatus =
          _status == 'Semua status' || report.status.label == _status;
      final matchesQuery =
          query.isEmpty ||
          report.title.toLowerCase().contains(query) ||
          report.description.toLowerCase().contains(query) ||
          report.address.toLowerCase().contains(query) ||
          report.displayAuthorName.toLowerCase().contains(query) ||
          report.authorHandle.toLowerCase().contains(query);
      return matchesCategory && matchesStatus && matchesQuery;
    }).toList();

    final origin = _userPosition == null
        ? null
        : LatLng(_userPosition!.latitude, _userPosition!.longitude);
    const distance = Distance();
    reports.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return switch (_sort) {
        'Populer' => b.votes.compareTo(a.votes),
        'Terdekat' when origin != null =>
          distance
              .as(LengthUnit.Meter, origin, LatLng(a.latitude, a.longitude))
              .compareTo(
                distance.as(
                  LengthUnit.Meter,
                  origin,
                  LatLng(b.latitude, b.longitude),
                ),
              ),
        _ => b.createdAt.compareTo(a.createdAt),
      };
    });
    return reports;
  }

  Future<void> _selectSort(String sort) async {
    if (sort == _sort) return;
    if (sort == 'Terdekat') {
      try {
        if (!await Geolocator.isLocationServiceEnabled()) {
          _showMessage('Aktifkan lokasi untuk mengurutkan laporan terdekat.');
          return;
        }

        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          _showMessage('Izin lokasi ditolak. Urutan laporan tidak diubah.');
          return;
        }

        _userPosition = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 15),
          ),
        );
      } catch (error) {
        debugPrint('CitizenShell location error: $error');
        _showMessage(
          'Lokasi tidak dapat diambil saat ini. Pastikan GPS aktif dan coba lagi.',
        );
        return;
      }
    }
    if (!mounted) return;
    setState(() => _sort = sort);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

class _GuestModeBannerCard extends StatelessWidget {
  const _GuestModeBannerCard({required this.onLoginTap});

  final VoidCallback? onLoginTap;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Card(
      key: const ValueKey('guest-mode-banner'),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
        side: BorderSide(color: c.primary.withValues(alpha: 0.35), width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: c.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.visibility_outlined,
                size: 19,
                color: c.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mode Tamu (Hanya Lihat)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Masuk untuk membuat laporan, mendukung, dan berkomentar.',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.textSecondary,
                      fontSize: 12,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            if (onLoginTap != null) ...[
              const SizedBox(width: 8),
              OutlinedButton(
                key: const ValueKey('guest-banner-login-button'),
                onPressed: onLoginTap,
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.primary,
                  side: BorderSide(color: c.primary),
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                child: const Text('Masuk'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ForumComposerCard extends StatelessWidget {
  const _ForumComposerCard({required this.user, required this.onTap});

  final AppUser user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Card(
      key: const ValueKey('forum-quick-composer'),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
        side: BorderSide(color: c.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              AuthorAvatar(
                name: user.name,
                initials: user.initials,
                photoUrl: user.photoUrl,
                size: 36,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: c.surfaceSubtle,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Laporkan kondisi jalan, sampah, atau fasilitas...',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.textMuted,
                      fontSize: 13,
                      height: 1.25,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: 'Buat laporan dengan foto',
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: c.primarySoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.add_a_photo_outlined,
                    size: 19,
                    color: c.primary,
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

class _ForumSortBar extends StatelessWidget {
  const _ForumSortBar({
    required this.selectedSort,
    required this.resultCount,
    required this.onSelectSort,
  });

  final String selectedSort;
  final int resultCount;
  final ValueChanged<String> onSelectSort;

  static const _options = <(String, String, IconData)>[
    ('Terbaru', 'forum-sort-terbaru', Icons.schedule_rounded),
    ('Populer', 'forum-sort-populer', Icons.trending_up_rounded),
    ('Terdekat', 'forum-sort-terdekat', Icons.near_me_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final compact = MediaQuery.textScalerOf(context).scale(14) >= 20;

    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _options.map((item) {
                final (label, keyName, icon) = item;
                final selected = selectedSort == label;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Semantics(
                    button: true,
                    selected: selected,
                    label: 'Urutkan $label',
                    child: InkWell(
                      key: ValueKey(keyName),
                      onTap: () => onSelectSort(label),
                      borderRadius: BorderRadius.circular(999),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? c.primary : c.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: selected ? c.primary : c.border,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              icon,
                              size: 14,
                              color: selected ? c.onPrimary : c.textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              label,
                              style: TextStyle(
                                color: selected ? c.onPrimary : c.textSecondary,
                                fontSize: 12,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        if (!compact) ...[
          const SizedBox(width: 8),
          Text(
            '$resultCount laporan',
            style: TextStyle(
              color: c.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }
}

class _CitizenMapTab extends StatefulWidget {
  const _CitizenMapTab({required this.store, required this.onReportTap});

  final CitizenStore store;
  final ValueChanged<CityReport> onReportTap;

  @override
  State<_CitizenMapTab> createState() => _CitizenMapTabState();
}

class _CitizenMapTabState extends State<_CitizenMapTab> {
  final _mapController = MapController();
  final _searchController = TextEditingController();
  final _geocodingService = ReverseGeocodingService();
  bool _showSearchInArea = false;
  bool _isSearchingAddress = false;

  @override
  void dispose() {
    _geocodingService.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _searchAddress(String rawQuery) async {
    final query = rawQuery.trim();
    if (query.isEmpty || _isSearchingAddress) return;
    FocusScope.of(context).unfocus();

    final lower = query.toLowerCase();
    for (final report in widget.store.reports) {
      if (report.isDeleted) continue;
      if (report.address.toLowerCase().contains(lower) ||
          report.title.toLowerCase().contains(lower)) {
        _mapController.move(LatLng(report.latitude, report.longitude), 16);
        return;
      }
    }

    setState(() => _isSearchingAddress = true);
    try {
      final results = await _geocodingService.searchAddress(query, limit: 1);
      if (!mounted) return;
      if (results.isNotEmpty) {
        final place = results.first;
        _mapController.move(LatLng(place.latitude, place.longitude), 16);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lokasi "$query" tidak ditemukan.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSearchingAddress = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);

    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final reports = widget.store.reports;

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide =
                constraints.maxWidth >= KotaKuLayout.expandedMinWidth;
            final margin = isWide ? 24.0 : 16.0;

            return Stack(
              children: [
                RepaintBoundary(
                  child: FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: const LatLng(-6.9147, 107.6098),
                      initialZoom: 14,
                      onPositionChanged: (position, hasGesture) {
                        if (hasGesture && !_showSearchInArea) {
                          setState(() => _showSearchInArea = true);
                        }
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: EnvConfig.osmTileUrl,
                        userAgentPackageName: 'com.example.mmp_project',
                        panBuffer: 0,
                        keepBuffer: 2,
                        maxNativeZoom: 19,
                      ),
                      MarkerLayer(
                        markers: reports
                            .map(
                              (report) => Marker(
                                key: ValueKey('citizen-map-marker-${report.id}'),
                                point: LatLng(report.latitude, report.longitude),
                                width: 48,
                                height: 48,
                                alignment: Alignment.topCenter,
                                child: Semantics(
                                  button: true,
                                  label:
                                      'Laporan ${report.title}, status ${report.status.label}',
                                  child: GestureDetector(
                                    onTap: () =>
                                        _showReportBottomSheet(context, report),
                                    child: Stack(
                                      alignment: Alignment.topCenter,
                                      children: [
                                        Icon(
                                          Icons.location_on_rounded,
                                          color: report.status.color,
                                          size: 42,
                                        ),
                                        Positioned(
                                          top: 7,
                                          child: Container(
                                            width: 18,
                                            height: 18,
                                            decoration: const BoxDecoration(
                                              color: Colors.white,
                                              shape: BoxShape.circle,
                                            ),
                                            child: Icon(
                                              reportCategoryIcon(
                                                report.category,
                                              ),
                                              size: 12,
                                              color: report.status.color,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                      RichAttributionWidget(
                        attributions: [
                          TextSourceAttribution(
                            '© OpenStreetMap contributors',
                            onTap: () {},
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Floating Nominatim search bar overlay at top
                Positioned(
                  top: 12,
                  left: margin,
                  right: margin,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Card(
                        elevation: 2,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            children: [
                              const Icon(Icons.search_rounded),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _searchController,
                                  textInputAction: TextInputAction.search,
                                  decoration: InputDecoration(
                                    hintText: 'Cari alamat atau lokasi...',
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    suffixIcon: _isSearchingAddress
                                        ? const Padding(
                                            padding: EdgeInsets.all(12),
                                            child: SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            ),
                                          )
                                        : null,
                                  ),
                                  onSubmitted: _searchAddress,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Top center floating "Cari di area ini" pill button
                if (_showSearchInArea)
                  Positioned(
                    top: 72,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: c.surface,
                          foregroundColor: c.primary,
                          side: BorderSide(color: c.border, width: 1),
                          elevation: 2,
                        ),
                        onPressed: () {
                          setState(() => _showSearchInArea = false);
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Cari di area ini'),
                      ),
                    ),
                  ),

                // Bottom right compass & location action buttons
                Positioned(
                  right: margin,
                  bottom: margin,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FloatingActionButton.small(
                        heroTag: 'map-compass',
                        backgroundColor: c.surface,
                        foregroundColor: c.textPrimary,
                        onPressed: () {
                          _mapController.rotate(0);
                        },
                        child: const Icon(Icons.explore_outlined),
                      ),
                      const SizedBox(height: 8),
                      FloatingActionButton(
                        heroTag: 'map-my-location',
                        backgroundColor: c.primary,
                        foregroundColor: c.onPrimary,
                        onPressed: () async {
                          try {
                            final pos = await Geolocator.getCurrentPosition();
                            _mapController.move(
                              LatLng(pos.latitude, pos.longitude),
                              16,
                            );
                          } catch (_) {
                            _mapController.move(
                              const LatLng(-6.9147, 107.6098),
                              15,
                            );
                          }
                        },
                        child: const Icon(Icons.my_location_rounded),
                      ),
                    ],
                  ),
                ),

                if (reports.isEmpty)
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Text(
                            widget.store.isLoadingReports
                                ? 'Memuat laporan di peta...'
                                : 'Belum ada laporan di peta.',
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  void _showReportBottomSheet(BuildContext context, CityReport report) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (context) {
        final c = KotaKuColors.of(context);
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.35,
          minChildSize: 0.25,
          maxChildSize: 0.6,
          builder: (context, scrollController) {
            return Container(
              padding: const EdgeInsets.all(16),
              child: ListView(
                controller: scrollController,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: c.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      CategoryBadge(category: report.category),
                      const SizedBox(width: 6),
                      StatusBadge(status: report.status),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    report.title,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    report.address,
                    style: TextStyle(color: c.textMuted, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onReportTap(report);
                    },
                    child: const Text('Lihat Detail Laporan'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _ProfileTab extends StatefulWidget {
  const _ProfileTab({
    required this.user,
    required this.store,
    this.authStore,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.onLogout,
  });

  final AppUser user;
  final CitizenStore store;
  final AuthStore? authStore;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode>? onThemeModeChanged;
  final VoidCallback onLogout;

  @override
  State<_ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<_ProfileTab> {
  Future<void> _confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text(
          'Anda akan kembali ke halaman masuk KotaKu Lapor.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (shouldLogout == true) {
      widget.onLogout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final user = widget.user;

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final isWide = availableWidth >= 720;
        final scaledText = MediaQuery.textScalerOf(context).scale(14);
        final isTwoColumn = availableWidth >= 760 && scaledText < 24;
        final horizontalPadding = isWide ? 24.0 : 16.0;

        final headerCard = Card(
          child: Padding(
            padding: EdgeInsets.all(isWide ? 18 : 14),
            child: Row(
              children: [
                AuthorAvatar(
                  name: user.name,
                  initials: user.initials,
                  photoUrl: user.photoUrl,
                  size: 56,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: c.primarySoft,
                          borderRadius: BorderRadius.circular(
                            KotaKuLayout.radiusChip,
                          ),
                        ),
                        child: Text(
                          user.role.label,
                          style: TextStyle(
                            color: c.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit profil',
                  onPressed: () {
                    if (widget.authStore != null) {
                      EditProfileDialog.show(
                        context,
                        user: user,
                        authStore: widget.authStore!,
                      );
                    }
                  },
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
          ),
        );

        final logoutSection = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _SectionTitle('Akun'),
            Card(
              child: Column(
                children: [
                  ListTile(
                    key: const ValueKey('citizen-logout-button'),
                    leading: Icon(Icons.logout_rounded, color: c.danger),
                    title: Text(
                      'Keluar',
                      style: TextStyle(
                        color: c.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      color: c.danger,
                    ),
                    onTap: _confirmLogout,
                  ),
                ],
              ),
            ),
          ],
        );

        return ListView(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            isWide ? 20 : 14,
            horizontalPadding,
            30,
          ),
          children: [
            KotaKuPageContainer(
              maxWidth: 780,
              child: ListenableBuilder(
                listenable: widget.store,
                builder: (context, _) {
                  final myReports = widget.store.myReports;
                  final totalVotes = myReports.fold(
                    0,
                    (sum, r) => sum + r.votes,
                  );
                  final earnedBadges = <(IconData, String)>[
                    if (myReports.isNotEmpty)
                      (Icons.workspace_premium_rounded, 'Pelapor Aktif'),
                    if (myReports.any((r) => r.category == 'Jalan'))
                      (Icons.shield_moon_outlined, 'Penjaga Jalan'),
                    if (user.points >= 50 || totalVotes >= 10)
                      (Icons.favorite_outline_rounded, 'Warga Peduli'),
                  ];

                  final statsCard = Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 8,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _ProfileStat(
                              label: 'Laporan',
                              value: '${myReports.length}',
                            ),
                          ),
                          Container(width: 1, height: 36, color: c.border),
                          Expanded(
                            child: _ProfileStat(
                              label: 'Dukungan',
                              value: '$totalVotes',
                            ),
                          ),
                          Container(width: 1, height: 36, color: c.border),
                          Expanded(
                            child: _ProfileStat(
                              label: 'Poin',
                              value: '${user.points}',
                            ),
                          ),
                        ],
                      ),
                    ),
                  );

                  final badgesCard = Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Lencana Kontributor',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (earnedBadges.isEmpty)
                            Text(
                              'Kirim laporan pertama Anda untuk mendapatkan lencana kontributor.',
                              style: TextStyle(
                                color: c.textMuted,
                                fontSize: 13,
                              ),
                            )
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                for (final (icon, label) in earnedBadges)
                                  _BadgeChip(icon: icon, label: label),
                              ],
                            ),
                        ],
                      ),
                    ),
                  );

                  final menuCard = Card(
                    child: Column(
                      children: [
                        ListTile(
                          key: const ValueKey('citizen-my-reports-button'),
                          leading: Icon(
                            Icons.assignment_outlined,
                            color: c.primary,
                          ),
                          title: const Text('Laporanku'),
                          subtitle: Text(
                            '${myReports.length} laporan yang Anda kirim',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => MyReportsPage(
                                store: widget.store,
                                currentUser: user,
                                authStore: widget.authStore,
                              ),
                            ),
                          ),
                        ),
                        const Divider(height: 1, indent: 56),
                        ListTile(
                          leading: Icon(
                            Icons.notifications_none_rounded,
                            color: c.primary,
                          ),
                          title: const Text('Notifikasi'),
                          subtitle: Text(
                            '${widget.store.unreadNotificationCountForRole(user.role, userId: user.id)} belum dibaca',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => NotificationPage(
                                store: widget.store,
                                currentUser: user,
                                authStore: widget.authStore,
                              ),
                            ),
                          ),
                        ),
                        const Divider(height: 1, indent: 56),
                        ListTile(
                          leading: Icon(
                            Icons.settings_outlined,
                            color: c.primary,
                          ),
                          title: const Text('Pengaturan'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => SettingsPage(
                                store: widget.store,
                                themeMode: widget.themeMode,
                                onThemeModeChanged: widget.onThemeModeChanged,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      headerCard,
                      SizedBox(height: isTwoColumn ? 14 : 10),
                      if (isTwoColumn)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 5,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  statsCard,
                                  const SizedBox(height: 12),
                                  badgesCard,
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              flex: 6,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  menuCard,
                                  const SizedBox(height: 16),
                                  logoutSection,
                                ],
                              ),
                            ),
                          ],
                        )
                      else ...[
                        statsCard,
                        const SizedBox(height: 10),
                        badgesCard,
                        const SizedBox(height: 12),
                        menuCard,
                        const SizedBox(height: KotaKuLayout.sectionGap),
                        logoutSection,
                      ],
                      const SizedBox(height: 18),
                      Center(
                        child: Text(
                          'KotaKu Lapor · Data Peta © OpenStreetMap',
                          style: TextStyle(color: c.textMuted, fontSize: 12),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Column(
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: c.textMuted),
        ),
      ],
    );
  }
}

class _BadgeChip extends StatelessWidget {
  const _BadgeChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.primarySoft,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: c.primary),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: c.primary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 2),
      child: Text(
        title,
        style: TextStyle(
          color: c.textSecondary,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
