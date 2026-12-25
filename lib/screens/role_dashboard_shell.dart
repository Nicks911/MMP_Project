import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../app/design_tokens.dart';
import '../models/app_user.dart';
import '../models/city_report.dart';
import '../state/auth_store.dart';
import '../state/citizen_store.dart';
import '../widgets/edit_profile_dialog.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/kotaku_adaptive_scaffold.dart';
import '../widgets/kotaku_bottom_nav_bar.dart';
import '../widgets/operational_report_card.dart';
import '../widgets/report_status_style.dart';
import 'notification_page.dart';
import 'officer_tasks_tab.dart';
import 'operator_assignment_page.dart';
import 'operator_map_tab.dart';
import 'operator_moderation_page.dart';
import 'operator_verification_page.dart';
import 'report_detail_page.dart';
import 'settings_page.dart';

class RoleDashboardShell extends StatefulWidget {
  const RoleDashboardShell({
    super.key,
    required this.user,
    required this.authStore,
    required this.reportStore,
    required this.onLogout,
    this.themeMode = ThemeMode.system,
    this.onThemeModeChanged,
  });

  final AppUser user;
  final AuthStore authStore;
  final CitizenStore reportStore;
  final VoidCallback onLogout;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode>? onThemeModeChanged;

  @override
  State<RoleDashboardShell> createState() => _RoleDashboardShellState();
}

class _RoleDashboardShellState extends State<RoleDashboardShell> {
  late int _tab;

  /// Tabs opened at least once. Heavy tabs (the map) are only built after the
  /// first visit so OSM tiles are not requested until the user needs them.
  late final Set<int> _visitedTabs;

  /// Shared status filter controller so Admin Statistik can drill directly
  /// into the filtered Laporan monitor tab.
  final ValueNotifier<ReportStatus?> _monitorStatusFilter =
      ValueNotifier<ReportStatus?>(null);

  @override
  void initState() {
    super.initState();
    // Petugas lands directly on their primary "Tugas" tab (center button).
    _tab = widget.user.role == UserRole.petugas ? 1 : 0;
    _visitedTabs = {_tab};
  }

  @override
  void dispose() {
    _monitorStatusFilter.dispose();
    super.dispose();
  }

  void _selectTab(int pageIndex) {
    setState(() {
      _tab = pageIndex;
      _visitedTabs.add(pageIndex);
    });
  }

  void _openAdminReportsWithStatus(ReportStatus? status) {
    _monitorStatusFilter.value = status;
    _selectTab(1);
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final pages = _pagesForRole(widget.user.role);
    final safeIndex = _tab.clamp(0, pages.length - 1);
    final body = IndexedStack(index: safeIndex, children: pages);

    final appBar = AppBar(
      titleSpacing: KotaKuLayout.screenPaddingX,
      title: ListenableBuilder(
        listenable: Listenable.merge([widget.reportStore, widget.authStore]),
        builder: (context, _) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _titleForRoleTab(widget.user.role, safeIndex),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 18,
                  height: 1.2,
                ),
              ),
              Text(
                _dynamicSubtitleForRole(widget.user.role),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: c.textMuted, fontSize: 12),
              ),
            ],
          );
        },
      ),
      actions: [
        ListenableBuilder(
          listenable: widget.reportStore,
          builder: (context, _) {
            final unreadCount = widget.reportStore
                .unreadNotificationCountForRole(
                  widget.user.role,
                  userId: widget.user.id,
                );
            final pendingFlags = widget.reportStore.pendingFlagsCount;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.user.role == UserRole.operator)
                  _AppBarBadgedIconButton(
                    buttonKey: const ValueKey(
                      'operator-open-moderation-button',
                    ),
                    tooltip: 'Antrean Moderasi',
                    icon: Icons.shield_outlined,
                    badgeCount: pendingFlags,
                    badgeColor: c.danger,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => OperatorModerationPage(
                          store: widget.reportStore,
                          currentUser: widget.user,
                          authStore: widget.authStore,
                        ),
                      ),
                    ),
                  ),
                _AppBarBadgedIconButton(
                  buttonKey: const ValueKey('role-notifications-button'),
                  tooltip: 'Notifikasi',
                  icon: Icons.notifications_none_rounded,
                  badgeCount: unreadCount,
                  badgeColor: c.primary,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => NotificationPage(
                        store: widget.reportStore,
                        currentUser: widget.user,
                        authStore: widget.authStore,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(width: 4),
      ],
    );

    return ListenableBuilder(
      listenable: widget.reportStore,
      child: body,
      builder: (context, cachedBody) {
        final navSpec = _navSpecForRole(widget.user.role);
        final centerTabIndex = navSpec.leftItems.length;
        final int? selectedSideIndex = safeIndex == centerTabIndex
            ? null
            : (safeIndex < centerTabIndex ? safeIndex : safeIndex - 1);
        final sidebarSpec = _sidebarSpecForRole(widget.user.role, safeIndex);

        return KotaKuAdaptiveScaffold(
          appBar: appBar,
          sidebarBrandTitle: 'KotaKu Lapor',
          sidebarSubtitle: widget.user.role.label,
          destinations: sidebarSpec.destinations,
          selectedIndex: sidebarSpec.selectedIndex,
          onDestinationSelected: (sidebarIndex) =>
              _selectTab(sidebarSpec.pageIndices[sidebarIndex]),
          body: cachedBody!,
          mobileBottomNavBar: KotaKuBottomNavBar(
            leftItems: navSpec.leftItems,
            rightItems: navSpec.rightItems,
            selectedSideIndex: selectedSideIndex,
            onSideSelected: (sideIndex) {
              final targetPage = sideIndex < centerTabIndex
                  ? sideIndex
                  : sideIndex + 1;
              _selectTab(targetPage);
            },
            centerAction: KotaKuCenterAction(
              key: const ValueKey('role-center-action'),
              icon: navSpec.centerIcon,
              selectedIcon: navSpec.centerSelectedIcon,
              tooltip: navSpec.centerTooltip,
              selected: safeIndex == centerTabIndex,
              badgeCount: navSpec.centerBadgeCount,
              onTap: () => _selectTab(centerTabIndex),
            ),
          ),
        );
      },
    );
  }

  _RoleSidebarSpec _sidebarSpecForRole(UserRole role, int safePageIndex) {
    return switch (role) {
      UserRole.operator => _RoleSidebarSpec(
        destinations: [
          const KotaKuSidebarDestination(
            icon: Icons.dashboard_outlined,
            selectedIcon: Icons.dashboard_rounded,
            label: 'Pantau',
          ),
          const KotaKuSidebarDestination(
            icon: Icons.map_outlined,
            selectedIcon: Icons.map_rounded,
            label: 'Peta',
          ),
          KotaKuSidebarDestination(
            key: const ValueKey('role-center-action'),
            icon: Icons.assignment_ind_outlined,
            selectedIcon: Icons.assignment_ind_rounded,
            label: 'Penugasan',
            badgeCount: widget.reportStore.pendingAssignmentCount,
          ),
          KotaKuSidebarDestination(
            icon: Icons.fact_check_outlined,
            selectedIcon: Icons.fact_check_rounded,
            label: 'Verifikasi',
            badgeCount: widget.reportStore.awaitingVerificationCount,
          ),
          const KotaKuSidebarDestination(
            icon: Icons.person_outline_rounded,
            selectedIcon: Icons.person_rounded,
            label: 'Profil',
          ),
        ],
        pageIndices: const [0, 1, 2, 3, 4],
        selectedIndex: safePageIndex,
      ),
      UserRole.petugas => _RoleSidebarSpec(
        destinations: [
          KotaKuSidebarDestination(
            key: const ValueKey('role-center-action'),
            icon: Icons.engineering_outlined,
            selectedIcon: Icons.engineering_rounded,
            label: 'Tugas',
            badgeCount: widget.reportStore.activeTaskCountForOfficer(
              widget.user.id,
            ),
          ),
          const KotaKuSidebarDestination(
            icon: Icons.history_rounded,
            selectedIcon: Icons.history_rounded,
            label: 'Riwayat',
          ),
          const KotaKuSidebarDestination(
            icon: Icons.person_outline_rounded,
            selectedIcon: Icons.person_rounded,
            label: 'Profil',
          ),
        ],
        pageIndices: const [1, 0, 2],
        selectedIndex: switch (safePageIndex) {
          1 => 0,
          0 => 1,
          _ => 2,
        },
      ),
      UserRole.admin => _RoleSidebarSpec(
        destinations: [
          const KotaKuSidebarDestination(
            icon: Icons.bar_chart_outlined,
            selectedIcon: Icons.bar_chart_rounded,
            label: 'Statistik',
          ),
          const KotaKuSidebarDestination(
            icon: Icons.home_outlined,
            selectedIcon: Icons.home_rounded,
            label: 'Laporan',
          ),
          KotaKuSidebarDestination(
            key: const ValueKey('role-center-action'),
            icon: Icons.gavel_outlined,
            selectedIcon: Icons.gavel_rounded,
            label: 'Moderasi',
            badgeCount: widget.reportStore.escalatedFlagsCount,
          ),
          const KotaKuSidebarDestination(
            icon: Icons.manage_accounts_outlined,
            selectedIcon: Icons.manage_accounts_rounded,
            label: 'Akun',
          ),
          const KotaKuSidebarDestination(
            icon: Icons.person_outline_rounded,
            selectedIcon: Icons.person_rounded,
            label: 'Profil',
          ),
        ],
        pageIndices: const [0, 1, 2, 3, 4],
        selectedIndex: safePageIndex,
      ),
      UserRole.warga => const _RoleSidebarSpec(
        destinations: [
          KotaKuSidebarDestination(
            key: ValueKey('role-center-action'),
            icon: Icons.person_outline_rounded,
            selectedIcon: Icons.person_rounded,
            label: 'Profil',
          ),
        ],
        pageIndices: [0],
        selectedIndex: 0,
      ),
    };
  }

  String _dynamicSubtitleForRole(UserRole role) {
    return switch (role) {
      UserRole.petugas => () {
        final active = widget.reportStore.activeTaskCountForOfficer(
          widget.user.id,
        );
        final rev = widget.reportStore.needsRevisionCountForOfficer(
          widget.user.id,
        );
        if (rev > 0) {
          return '$active tugas aktif · $rev perlu revisi';
        }
        return active > 0
            ? '$active tugas lapangan aktif'
            : 'Siap menerima penugasan baru';
      }(),
      UserRole.operator =>
        '${widget.reportStore.pendingAssignmentCount} perlu ditugaskan · '
            '${widget.reportStore.awaitingVerificationCount} tunggu verifikasi',
      UserRole.admin => () {
        final escalated = widget.reportStore.escalatedFlagsCount;
        final usersCount = widget.authStore.allUsers.length;
        if (escalated > 0) {
          return '$escalated eskalasi moderasi · $usersCount akun';
        }
        return 'Pengawasan aktif · $usersCount akun terdaftar';
      }(),
      UserRole.warga => 'KotaKu Lapor',
    };
  }

  String _titleForRoleTab(UserRole role, int index) {
    final titles = switch (role) {
      UserRole.operator => const [
        'Pantauan Laporan',
        'Peta Situasi',
        'Antrean Penugasan',
        'Antrean Verifikasi',
        'Profil',
      ],
      UserRole.petugas => const ['Riwayat Tugas', 'Tugas Saya', 'Profil'],
      UserRole.admin => const [
        'Statistik Kota',
        'Pantauan Laporan',
        'Moderasi Konten',
        'Kelola Akun',
        'Profil',
      ],
      UserRole.warga => const ['Profil'],
    };
    return titles[index.clamp(0, titles.length - 1)];
  }

  _RoleNavSpec _navSpecForRole(UserRole role) {
    return switch (role) {
      UserRole.operator => _RoleNavSpec(
        leftItems: const [
          KotaKuNavItem(icon: Icons.dashboard_outlined, label: 'Pantau'),
          KotaKuNavItem(icon: Icons.map_outlined, label: 'Peta'),
        ],
        centerIcon: Icons.assignment_ind_outlined,
        centerSelectedIcon: Icons.assignment_ind_rounded,
        centerTooltip: 'Antrean Penugasan',
        centerBadgeCount: widget.reportStore.pendingAssignmentCount,
        rightItems: [
          KotaKuNavItem(
            icon: Icons.fact_check_outlined,
            label: 'Verifikasi',
            badgeCount: widget.reportStore.awaitingVerificationCount,
          ),
          const KotaKuNavItem(
            icon: Icons.person_outline_rounded,
            label: 'Profil',
          ),
        ],
      ),
      UserRole.petugas => _RoleNavSpec(
        leftItems: const [
          KotaKuNavItem(icon: Icons.history_rounded, label: 'Riwayat'),
        ],
        centerIcon: Icons.engineering_outlined,
        centerSelectedIcon: Icons.engineering_rounded,
        centerTooltip: 'Tugas Lapangan',
        centerBadgeCount: widget.reportStore.activeTaskCountForOfficer(
          widget.user.id,
        ),
        rightItems: const [
          KotaKuNavItem(icon: Icons.person_outline_rounded, label: 'Profil'),
        ],
      ),
      UserRole.admin => _RoleNavSpec(
        leftItems: const [
          KotaKuNavItem(icon: Icons.bar_chart_outlined, label: 'Statistik'),
          KotaKuNavItem(icon: Icons.home_outlined, label: 'Laporan'),
        ],
        centerIcon: Icons.gavel_outlined,
        centerSelectedIcon: Icons.gavel_rounded,
        centerTooltip: 'Moderasi Konten',
        centerBadgeCount: widget.reportStore.escalatedFlagsCount,
        rightItems: const [
          KotaKuNavItem(
            icon: Icons.manage_accounts_outlined,
            label: 'Akun',
          ),
          KotaKuNavItem(icon: Icons.person_outline_rounded, label: 'Profil'),
        ],
      ),
      UserRole.warga => const _RoleNavSpec(
        leftItems: [],
        centerIcon: Icons.person_outline_rounded,
        centerSelectedIcon: Icons.person_rounded,
        centerTooltip: 'Profil',
        rightItems: [],
      ),
    };
  }

  List<Widget> _pagesForRole(UserRole role) {
    return switch (role) {
      UserRole.operator => [
        _ReportsMonitorTab(
          title: 'Pantauan Laporan Masuk',
          subtitle:
              'Tinjau laporan warga, tugaskan Petugas aktif, dan verifikasi '
              'hasil penanganan lapangan.',
          store: widget.reportStore,
          accentColor: role.color,
          currentUser: widget.user,
          authStore: widget.authStore,
          showOperatorKpiStrip: true,
          onOpenAssignQueue: () => _selectTab(2),
          onOpenVerifyQueue: () => _selectTab(3),
        ),
        _visitedTabs.contains(1)
            ? OperatorMapTab(
                store: widget.reportStore,
                currentUser: widget.user,
                authStore: widget.authStore,
              )
            : const SizedBox.shrink(),
        _OperatorAssignmentQueueTab(
          store: widget.reportStore,
          operatorUser: widget.user,
          authStore: widget.authStore,
        ),
        _OperatorVerificationQueueTab(
          store: widget.reportStore,
          operatorUser: widget.user,
          authStore: widget.authStore,
        ),
        _RoleProfileTab(
          user: widget.user,
          authStore: widget.authStore,
          reportStore: widget.reportStore,
          scopeItems: const [
            'Memantau feed forum dan peta situasi',
            'Meninjau antrean moderasi untuk klasifikasi & eskalasi',
            'Menugaskan laporan aktif ke Petugas lapangan',
            'Memverifikasi foto bukti & menetapkan status akhir publik',
          ],
          themeMode: widget.themeMode,
          onThemeModeChanged: widget.onThemeModeChanged,
          onLogout: widget.onLogout,
        ),
      ],
      UserRole.petugas => [
        OfficerTaskHistoryTab(
          store: widget.reportStore,
          officer: widget.user,
        ),
        OfficerTaskListTab(
          store: widget.reportStore,
          officer: widget.user,
        ),
        _RoleProfileTab(
          user: widget.user,
          authStore: widget.authStore,
          reportStore: widget.reportStore,
          scopeItems: const [
            'Menerima penugasan khusus dari Operator',
            'Menangani masalah di titik lokasi laporan',
            'Mengunggah foto bukti dan catatan penanganan lapangan',
            'Mengirim laporan hasil pekerjaan ke Operator',
          ],
          themeMode: widget.themeMode,
          onThemeModeChanged: widget.onThemeModeChanged,
          onLogout: widget.onLogout,
        ),
      ],
      UserRole.admin => [
        _AdminStatsTab(
          store: widget.reportStore,
          authStore: widget.authStore,
          adminUser: widget.user,
          onOpenReportsWithStatus: _openAdminReportsWithStatus,
          onOpenModeration: () => _selectTab(2),
          onOpenAccounts: () => _selectTab(3),
        ),
        _ReportsMonitorTab(
          title: 'Pantauan Laporan Publik',
          subtitle:
              'Pengawasan lintas laporan warga dan hasil verifikasi lapangan '
              'secara keseluruhan.',
          store: widget.reportStore,
          accentColor: role.color,
          currentUser: widget.user,
          authStore: widget.authStore,
          externalStatusFilter: _monitorStatusFilter,
        ),
        ModerationQueueView(
          store: widget.reportStore,
          currentUser: widget.user,
          authStore: widget.authStore,
        ),
        _AdminAccountsTab(
          authStore: widget.authStore,
          currentUser: widget.user,
        ),
        _RoleProfileTab(
          user: widget.user,
          authStore: widget.authStore,
          reportStore: widget.reportStore,
          scopeItems: const [
            'Mengelola akun & mengubah peran (Warga, Operator, Petugas)',
            'Menonaktifkan atau mengaktifkan kembali akun',
            'Menghapus laporan/komentar pelanggar & menyematkan laporan darurat',
            'Memantau statistik kota dan pengawasan hasil verifikasi',
          ],
          themeMode: widget.themeMode,
          onThemeModeChanged: widget.onThemeModeChanged,
          onLogout: widget.onLogout,
        ),
      ],
      UserRole.warga => [
        _RoleProfileTab(
          user: widget.user,
          authStore: widget.authStore,
          reportStore: widget.reportStore,
          scopeItems: const ['Akses standar Warga'],
          themeMode: widget.themeMode,
          onThemeModeChanged: widget.onThemeModeChanged,
          onLogout: widget.onLogout,
        ),
      ],
    };
  }
}

class _RoleNavSpec {
  const _RoleNavSpec({
    required this.leftItems,
    required this.rightItems,
    required this.centerIcon,
    required this.centerSelectedIcon,
    required this.centerTooltip,
    this.centerBadgeCount = 0,
  });

  final List<KotaKuNavItem> leftItems;
  final List<KotaKuNavItem> rightItems;
  final IconData centerIcon;
  final IconData centerSelectedIcon;
  final String centerTooltip;
  final int centerBadgeCount;
}

class _RoleSidebarSpec {
  const _RoleSidebarSpec({
    required this.destinations,
    required this.pageIndices,
    required this.selectedIndex,
  });

  final List<KotaKuSidebarDestination> destinations;
  final List<int> pageIndices;
  final int selectedIndex;
}

class _PairedRow extends StatelessWidget {
  const _PairedRow({
    required this.left,
    this.right,
    this.bottomSpacing = 0,
  });

  final Widget left;
  final Widget? right;
  final double bottomSpacing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: bottomSpacing),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: left),
          const SizedBox(width: KotaKuLayout.cardGap),
          Expanded(child: right ?? const SizedBox.shrink()),
        ],
      ),
    );
  }
}

class _ReportsMonitorTab extends StatefulWidget {
  const _ReportsMonitorTab({
    required this.title,
    required this.subtitle,
    required this.store,
    required this.accentColor,
    this.currentUser,
    this.authStore,
    this.showOperatorKpiStrip = false,
    this.onOpenAssignQueue,
    this.onOpenVerifyQueue,
    this.externalStatusFilter,
  });

  final String title;
  final String subtitle;
  final CitizenStore store;
  final Color accentColor;
  final AppUser? currentUser;
  final AuthStore? authStore;
  final bool showOperatorKpiStrip;
  final VoidCallback? onOpenAssignQueue;
  final VoidCallback? onOpenVerifyQueue;
  final ValueNotifier<ReportStatus?>? externalStatusFilter;

  @override
  State<_ReportsMonitorTab> createState() => _ReportsMonitorTabState();
}

class _ReportsMonitorTabState extends State<_ReportsMonitorTab> {
  static const _distance = Distance();
  static const _center = LatLng(
    CitizenStore.defaultCenterLatitude,
    CitizenStore.defaultCenterLongitude,
  );
  static const _pageSize = 6;
  static const _categories = <String>[
    'Semua',
    'Jalan',
    'Sampah',
    'Banjir & Drainase',
    'Lampu Jalan',
    'Fasilitas Umum',
    'Pohon Tumbang',
  ];

  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  String _category = 'Semua';
  ReportStatus? _statusFilter;
  double? _maxDistanceMeters;
  String _sortBy = 'Terbaru';
  int _visibleCount = _pageSize;

  @override
  void initState() {
    super.initState();
    _statusFilter = widget.externalStatusFilter?.value;
    widget.externalStatusFilter?.addListener(_onExternalStatusChanged);
  }

  @override
  void didUpdateWidget(covariant _ReportsMonitorTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.externalStatusFilter != widget.externalStatusFilter) {
      oldWidget.externalStatusFilter?.removeListener(_onExternalStatusChanged);
      widget.externalStatusFilter?.addListener(_onExternalStatusChanged);
      _statusFilter = widget.externalStatusFilter?.value;
    }
  }

  @override
  void dispose() {
    widget.externalStatusFilter?.removeListener(_onExternalStatusChanged);
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onExternalStatusChanged() {
    if (!mounted) return;
    setState(() {
      _statusFilter = widget.externalStatusFilter?.value;
      _visibleCount = _pageSize;
    });
    _resetScrollToTop();
  }

  void _resetScrollToTop() {
    if (_scrollController.hasClients && _scrollController.offset > 0) {
      _scrollController.jumpTo(0);
    }
  }

  bool get _hasActiveFilters =>
      _statusFilter != null ||
      _maxDistanceMeters != null ||
      _sortBy != 'Terbaru';

  double _distanceToReport(CityReport report) => _distance.as(
    LengthUnit.Meter,
    _center,
    LatLng(report.latitude, report.longitude),
  );

  List<CityReport> _filteredReports() {
    final query = _searchController.text.trim().toLowerCase();
    final filtered = widget.store.reports.where((report) {
      if (report.isDeleted) return false;
      if (_category != 'Semua' && report.category != _category) return false;
      if (_statusFilter != null && report.status != _statusFilter) return false;
      if (_maxDistanceMeters != null &&
          _distanceToReport(report) > _maxDistanceMeters!) {
        return false;
      }
      if (query.isNotEmpty) {
        final hay =
            '${report.title} ${report.description} ${report.address} '
                    '${report.category} ${report.shortCode} '
                    '${report.assignment?.officerName ?? ''}'
                .toLowerCase();
        if (!hay.contains(query)) return false;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return switch (_sortBy) {
        'Terdekat' => _distanceToReport(a).compareTo(_distanceToReport(b)),
        'Dukungan terbanyak' => b.votes.compareTo(a.votes),
        'Keparahan tertinggi' => b.severity.compareTo(a.severity),
        _ => b.createdAt.compareTo(a.createdAt),
      };
    });
    return filtered;
  }

  void _selectMenuOption(String value) {
    setState(() {
      _visibleCount = _pageSize;
      if (value == 'status:all') {
        _statusFilter = null;
      } else if (value.startsWith('status:')) {
        final name = value.substring('status:'.length);
        _statusFilter = ReportStatus.fromName(name);
      } else if (value == 'dist:all') {
        _maxDistanceMeters = null;
      } else if (value.startsWith('dist:')) {
        _maxDistanceMeters = double.tryParse(value.substring('dist:'.length));
      } else if (value.startsWith('sort:')) {
        _sortBy = value.substring('sort:'.length);
      }
    });
    _resetScrollToTop();
  }

  String _distanceLabel(double meters) => meters < 1000
      ? '≤ ${meters.round()} m'
      : '≤ ${(meters / 1000).toStringAsFixed(0)} km';

  Future<void> _onRefresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (mounted) {
      setState(() => _visibleCount = _pageSize);
    }
  }

  Widget _buildOperationalCard(BuildContext context, CityReport report) {
    final actor = widget.currentUser;
    final isOperator =
        actor?.role == UserRole.operator && !(actor?.isSuspended ?? true);
    final isAdmin =
        actor?.role == UserRole.admin && !(actor?.isSuspended ?? true);
    final assignment = report.assignment;
    final canAssign =
        isOperator &&
        (report.status == ReportStatus.reported ||
            (report.status == ReportStatus.inProgress &&
                (assignment == null ||
                    assignment.status == AssignmentStatus.pendingAcceptance)));
    final footerActions = <Widget>[
      if (isOperator &&
          assignment?.status == AssignmentStatus.awaitingVerification)
        FilledButton.tonalIcon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => OperatorVerificationPage(
                store: widget.store,
                reportId: report.id,
                operatorUser: actor!,
              ),
            ),
          ),
          icon: const Icon(Icons.fact_check_outlined, size: 16),
          label: const Text('Verifikasi Bukti'),
        )
      else if (canAssign)
        FilledButton.tonalIcon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => OperatorAssignmentPage(
                store: widget.store,
                reportId: report.id,
                operatorUser: actor!,
                availableOfficers:
                    widget.authStore?.activeOfficers ?? const [],
              ),
            ),
          ),
          icon: const Icon(Icons.assignment_ind_outlined, size: 16),
          label: Text(assignment == null ? 'Tugaskan' : 'Ubah Tugas'),
        ),
      if (isAdmin)
        OutlinedButton.icon(
          key: ValueKey('admin-pin-${report.id}'),
          onPressed: () {
            final wasPinned = report.isPinned;
            final ok = widget.store.toggleReportPinByAdmin(
              reportId: report.id,
              adminUser: actor!,
            );
            if (!ok) return;
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(
                SnackBar(
                  content: Text(
                    wasPinned
                        ? 'Sematan laporan dilepas.'
                        : 'Laporan disematkan sebagai prioritas.',
                  ),
                ),
              );
          },
          icon: Icon(
            report.isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
            size: 16,
          ),
          label: Text(report.isPinned ? 'Lepas Sematan' : 'Sematkan'),
        ),
    ];
    return OperationalReportCard(
      report: report,
      distanceMeters: _distanceToReport(report),
      footerActions: footerActions,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ReportDetailPage(
            store: widget.store,
            reportId: report.id,
            currentUser: widget.currentUser,
            availableOfficers: widget.authStore?.activeOfficers ?? const [],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 840;
        final isTwoColumn = constraints.maxWidth >= 960;
        final horizontalPad = isWide ? 24.0 : 16.0;

        return Column(
          children: [
            Container(
              color: c.surface,
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                horizontalPad,
                10,
                horizontalPad,
                8,
              ),
              child: Center(
                heightFactor: 1.0,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const ValueKey('operator-feed-search'),
                          controller: _searchController,
                          onChanged: (_) {
                            setState(() => _visibleCount = _pageSize);
                            _resetScrollToTop();
                          },
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: 'Cari laporan, jalan, atau petugas...',
                            prefixIcon: const Icon(Icons.search_rounded),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            suffixIcon: _searchController.text.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Hapus pencarian',
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _visibleCount = _pageSize);
                                    },
                                    icon: const Icon(Icons.close_rounded),
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      PopupMenuButton<String>(
                        key: const ValueKey('operator-feed-filter-menu'),
                        tooltip: 'Filter status, jarak & urutan',
                        onSelected: _selectMenuOption,
                        itemBuilder: (context) => [
                          PopupMenuItem<String>(
                            enabled: false,
                            child: Text(
                              'FILTER STATUS',
                              style: TextStyle(
                                color: c.textMuted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'status:all',
                            child: Text('Semua status'),
                          ),
                          for (final status in ReportStatus.values)
                            PopupMenuItem(
                              value: 'status:${status.name}',
                              child: Text(status.label),
                            ),
                          const PopupMenuDivider(),
                          PopupMenuItem<String>(
                            enabled: false,
                            child: Text(
                              'FILTER JARAK',
                              style: TextStyle(
                                color: c.textMuted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'dist:all',
                            child: Text('Semua jarak'),
                          ),
                          const PopupMenuItem(
                            value: 'dist:500',
                            child: Text('≤ 500 m'),
                          ),
                          const PopupMenuItem(
                            value: 'dist:1000',
                            child: Text('≤ 1 km'),
                          ),
                          const PopupMenuItem(
                            value: 'dist:2000',
                            child: Text('≤ 2 km'),
                          ),
                          const PopupMenuItem(
                            value: 'dist:5000',
                            child: Text('≤ 5 km'),
                          ),
                          const PopupMenuDivider(),
                          PopupMenuItem<String>(
                            enabled: false,
                            child: Text(
                              'URUTKAN',
                              style: TextStyle(
                                color: c.textMuted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'sort:Terbaru',
                            child: Text('Terbaru'),
                          ),
                          const PopupMenuItem(
                            value: 'sort:Terdekat',
                            child: Text('Terdekat'),
                          ),
                          const PopupMenuItem(
                            value: 'sort:Dukungan terbanyak',
                            child: Text('Dukungan terbanyak'),
                          ),
                          const PopupMenuItem(
                            value: 'sort:Keparahan tertinggi',
                            child: Text('Keparahan tertinggi'),
                          ),
                        ],
                        child: Container(
                          height: 44,
                          width: 44,
                          decoration: BoxDecoration(
                            color: _hasActiveFilters
                                ? c.primarySoft
                                : c.surface,
                            border: Border.all(
                              color: _hasActiveFilters ? c.primary : c.border,
                            ),
                            borderRadius: BorderRadius.circular(
                              KotaKuLayout.radiusButton,
                            ),
                          ),
                          child: Icon(
                            Icons.tune_rounded,
                            color: _hasActiveFilters
                                ? c.primary
                                : c.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(bottom: BorderSide(color: c.border, width: 1)),
              ),
              height: 46,
              child: Center(
                heightFactor: 1.0,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: ListView.separated(
                    key: const ValueKey('operator-feed-category-list'),
                    padding: EdgeInsets.fromLTRB(
                      horizontalPad,
                      0,
                      horizontalPad,
                      8,
                    ),
                    scrollDirection: Axis.horizontal,
                    itemCount: _categories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final item = _categories[index];
                      final selected = _category == item;
                      return ChoiceChip(
                        key: ValueKey('operator-feed-cat-$item'),
                        label: Text(item),
                        selected: selected,
                        onSelected: (_) {
                          setState(() {
                            _category = item;
                            _visibleCount = _pageSize;
                          });
                          _resetScrollToTop();
                        },
                        showCheckmark: false,
                        selectedColor: c.primarySoft,
                        backgroundColor: c.surfaceSubtle,
                        side: BorderSide(
                          color: selected ? c.primary : Colors.transparent,
                        ),
                        labelStyle: TextStyle(
                          color: selected ? c.primary : c.textSecondary,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                          fontSize: 12,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            if (_hasActiveFilters)
              Center(
                heightFactor: 1.0,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.fromLTRB(
                      horizontalPad,
                      8,
                      horizontalPad,
                      0,
                    ),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (_statusFilter != null)
                          InputChip(
                            label: Text('Status: ${_statusFilter!.label}'),
                            onDeleted: () {
                              setState(() => _statusFilter = null);
                              widget.externalStatusFilter?.value = null;
                            },
                          ),
                        if (_maxDistanceMeters != null)
                          InputChip(
                            label: Text(
                              'Jarak: ${_distanceLabel(_maxDistanceMeters!)}',
                            ),
                            onDeleted: () =>
                                setState(() => _maxDistanceMeters = null),
                          ),
                        if (_sortBy != 'Terbaru')
                          InputChip(
                            label: Text('Urut: $_sortBy'),
                            onDeleted: () =>
                                setState(() => _sortBy = 'Terbaru'),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              child: ListenableBuilder(
                listenable: widget.store,
                builder: (context, _) {
                  final allMatched = _filteredReports();
                  final shownCount = allMatched.length < _visibleCount
                      ? allMatched.length
                      : _visibleCount;
                  final hasMore = allMatched.length > shownCount;
                  final remaining = allMatched.length - shownCount;
                  final cardRowCount = isTwoColumn
                      ? (shownCount + 1) ~/ 2
                      : shownCount;

                  return RefreshIndicator(
                    color: c.primary,
                    onRefresh: _onRefresh,
                    child: ListView.builder(
                      key: const ValueKey('operator-feed-list'),
                      controller: _scrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        horizontalPad,
                        12,
                        horizontalPad,
                        28,
                      ),
                      itemCount: allMatched.isEmpty
                          ? 2
                          : cardRowCount + 1 + (hasMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return Center(
                            heightFactor: 1.0,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxWidth: 1120,
                              ),
                              child: widget.showOperatorKpiStrip
                                  ? Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 12,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          _OperatorKpiStrip(
                                            store: widget.store,
                                            onOpenAssignQueue:
                                                widget.onOpenAssignQueue,
                                            onOpenVerifyQueue:
                                                widget.onOpenVerifyQueue,
                                            onOpenModeration:
                                                widget.currentUser == null
                                                ? null
                                                : () => Navigator.of(context)
                                                      .push(
                                                        MaterialPageRoute<void>(
                                                          builder: (_) =>
                                                              OperatorModerationPage(
                                                                store: widget
                                                                    .store,
                                                                currentUser: widget
                                                                    .currentUser!,
                                                                authStore: widget
                                                                    .authStore,
                                                              ),
                                                        ),
                                                      ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            'Menampilkan ${allMatched.length} laporan',
                                            style: TextStyle(
                                              color: c.textMuted,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 12,
                                      ),
                                      child: _RoleHeaderCard(
                                        title: widget.title,
                                        subtitle:
                                            '${widget.subtitle} (${allMatched.length} laporan)',
                                        accentColor: widget.accentColor,
                                      ),
                                    ),
                            ),
                          );
                        }
                        if (allMatched.isEmpty) {
                          return Center(
                            heightFactor: 1.0,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxWidth: 1120,
                              ),
                              child: const EmptyStateView(
                                icon: Icons.search_off_rounded,
                                title: 'Laporan tidak ditemukan',
                                message:
                                    'Ubah kata kunci pencarian atau reset filter kategori/status/jarak.',
                              ),
                            ),
                          );
                        }
                        if (hasMore && index == cardRowCount + 1) {
                          return Center(
                            heightFactor: 1.0,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxWidth: 1120,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: SizedBox(
                                  width: isWide ? null : double.infinity,
                                  child: OutlinedButton.icon(
                                    key: const ValueKey(
                                      'operator-feed-load-more',
                                    ),
                                    onPressed: () => setState(
                                      () => _visibleCount += _pageSize,
                                    ),
                                    icon: const Icon(Icons.expand_more_rounded),
                                    label: Text(
                                      'Muat lebih banyak ($remaining tersisa)',
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }
                        if (!isTwoColumn) {
                          final report = allMatched[index - 1];
                          return Center(
                            heightFactor: 1.0,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxWidth: 1120,
                              ),
                              child: _buildOperationalCard(context, report),
                            ),
                          );
                        }
                        final leftIndex = (index - 1) * 2;
                        final leftReport = allMatched[leftIndex];
                        final rightReport = leftIndex + 1 < shownCount
                            ? allMatched[leftIndex + 1]
                            : null;
                        return Center(
                          heightFactor: 1.0,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1120),
                            child: _PairedRow(
                              left: _buildOperationalCard(context, leftReport),
                              right: rightReport != null
                                  ? _buildOperationalCard(context, rightReport)
                                  : null,
                            ),
                          ),
                        );
                      },
                    ),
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

class _OperatorKpiStrip extends StatelessWidget {
  const _OperatorKpiStrip({
    required this.store,
    this.onOpenAssignQueue,
    this.onOpenVerifyQueue,
    this.onOpenModeration,
  });

  final CitizenStore store;
  final VoidCallback? onOpenAssignQueue;
  final VoidCallback? onOpenVerifyQueue;
  final VoidCallback? onOpenModeration;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final assignCount = store.pendingAssignmentCount;
    final verifyCount = store.awaitingVerificationCount;
    final flagCount = store.pendingFlagsCount;

    return Row(
      children: [
        Expanded(
          child: _OperatorKpiTile(
            key: const ValueKey('operator-kpi-assign'),
            label: 'Perlu Ditugaskan',
            count: assignCount,
            highlight: assignCount > 0 ? c.primary : null,
            onTap: onOpenAssignQueue,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _OperatorKpiTile(
            key: const ValueKey('operator-kpi-verify'),
            label: 'Tunggu Verifikasi',
            count: verifyCount,
            highlight: verifyCount > 0 ? c.warningFg : null,
            onTap: onOpenVerifyQueue,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _OperatorKpiTile(
            key: const ValueKey('operator-kpi-moderation'),
            label: 'Moderasi',
            count: flagCount,
            highlight: flagCount > 0 ? c.danger : null,
            onTap: onOpenModeration,
          ),
        ),
      ],
    );
  }
}

class _OperatorKpiTile extends StatelessWidget {
  const _OperatorKpiTile({
    super.key,
    required this.label,
    required this.count,
    this.highlight,
    this.onTap,
  });

  final String label;
  final int count;
  final Color? highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final countColor = highlight ?? c.textPrimary;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$count',
                style: TextStyle(
                  color: countColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _AssignQueueFilter { unassigned, pendingAcceptance }

class _OperatorAssignmentQueueTab extends StatefulWidget {
  const _OperatorAssignmentQueueTab({
    required this.store,
    required this.operatorUser,
    required this.authStore,
  });

  final CitizenStore store;
  final AppUser operatorUser;
  final AuthStore authStore;

  @override
  State<_OperatorAssignmentQueueTab> createState() =>
      _OperatorAssignmentQueueTabState();
}

class _OperatorAssignmentQueueTabState
    extends State<_OperatorAssignmentQueueTab> {
  _AssignQueueFilter _filter = _AssignQueueFilter.unassigned;

  void _openAssignment(CityReport report) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OperatorAssignmentPage(
          store: widget.store,
          reportId: report.id,
          operatorUser: widget.operatorUser,
          availableOfficers: widget.authStore.activeOfficers,
        ),
      ),
    );
  }

  void _openDetail(CityReport report) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReportDetailPage(
          store: widget.store,
          reportId: report.id,
          currentUser: widget.operatorUser,
          availableOfficers: widget.authStore.activeOfficers,
        ),
      ),
    );
  }

  Widget _buildAssignCard(CityReport report) {
    final canEdit = !widget.operatorUser.isSuspended;
    return OperationalReportCard(
      report: report,
      onTap: () => _openDetail(report),
      footerActions: [
        if (canEdit)
          FilledButton.icon(
            key: ValueKey('queue-assign-${report.id}'),
            onPressed: () => _openAssignment(report),
            icon: const Icon(Icons.assignment_ind_outlined, size: 16),
            label: Text(
              report.assignment == null
                  ? 'Tugaskan ke Petugas'
                  : 'Ubah Penugasan Petugas',
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final unassigned = widget.store.unassignedReports;
        final pendingAccept = widget.store.pendingAcceptanceReports;
        final items = _filter == _AssignQueueFilter.unassigned
            ? unassigned
            : pendingAccept;

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 840;
            final isTwoColumn = constraints.maxWidth >= 960;
            final horizontalPad = isWide ? 24.0 : 16.0;
            final rowCount = isTwoColumn
                ? (items.length + 1) ~/ 2
                : items.length;

            return Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPad,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: c.surface,
                    border: Border(bottom: BorderSide(color: c.border)),
                  ),
                  child: Center(
                    heightFactor: 1.0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            ChoiceChip(
                              key: const ValueKey('assign-tab-unassigned'),
                              label: Text(
                                'Siap Ditugaskan (${unassigned.length})',
                              ),
                              selected:
                                  _filter == _AssignQueueFilter.unassigned,
                              onSelected: (_) => setState(
                                () => _filter = _AssignQueueFilter.unassigned,
                              ),
                              showCheckmark: false,
                            ),
                            ChoiceChip(
                              key: const ValueKey('assign-tab-pending'),
                              label: Text(
                                'Menunggu Petugas (${pendingAccept.length})',
                              ),
                              selected:
                                  _filter ==
                                  _AssignQueueFilter.pendingAcceptance,
                              onSelected: (_) => setState(
                                () => _filter =
                                    _AssignQueueFilter.pendingAcceptance,
                              ),
                              showCheckmark: false,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1120),
                            child: EmptyStateView(
                              icon: Icons.assignment_turned_in_outlined,
                              title: _filter == _AssignQueueFilter.unassigned
                                  ? 'Semua laporan sudah ditugaskan'
                                  : 'Belum ada penugasan menunggu konfirmasi',
                              message: _filter == _AssignQueueFilter.unassigned
                                  ? 'Tidak ada laporan baru yang menunggu penugasan Petugas.'
                                  : 'Semua penugasan aktif telah diterima oleh Petugas.',
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: EdgeInsets.fromLTRB(
                            horizontalPad,
                            12,
                            horizontalPad,
                            28,
                          ),
                          itemCount: rowCount,
                          itemBuilder: (context, index) {
                            if (!isTwoColumn) {
                              return Center(
                                heightFactor: 1.0,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 1120,
                                  ),
                                  child: _buildAssignCard(items[index]),
                                ),
                              );
                            }
                            final leftIndex = index * 2;
                            final left = items[leftIndex];
                            final right = leftIndex + 1 < items.length
                                ? items[leftIndex + 1]
                                : null;
                            return Center(
                              heightFactor: 1.0,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1120,
                                ),
                                child: _PairedRow(
                                  left: _buildAssignCard(left),
                                  right: right != null
                                      ? _buildAssignCard(right)
                                      : null,
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

enum _VerifyQueueFilter { awaiting, revision, verified }

class _OperatorVerificationQueueTab extends StatefulWidget {
  const _OperatorVerificationQueueTab({
    required this.store,
    required this.operatorUser,
    required this.authStore,
  });

  final CitizenStore store;
  final AppUser operatorUser;
  final AuthStore authStore;

  @override
  State<_OperatorVerificationQueueTab> createState() =>
      _OperatorVerificationQueueTabState();
}

class _OperatorVerificationQueueTabState
    extends State<_OperatorVerificationQueueTab> {
  _VerifyQueueFilter _filter = _VerifyQueueFilter.awaiting;

  void _openVerification(CityReport report) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OperatorVerificationPage(
          store: widget.store,
          reportId: report.id,
          operatorUser: widget.operatorUser,
        ),
      ),
    );
  }

  void _openDetail(CityReport report) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReportDetailPage(
          store: widget.store,
          reportId: report.id,
          currentUser: widget.operatorUser,
          availableOfficers: widget.authStore.activeOfficers,
        ),
      ),
    );
  }

  Widget _buildVerifyCard(CityReport report) {
    final isAwaiting =
        report.assignment?.status == AssignmentStatus.awaitingVerification;
    return OperationalReportCard(
      report: report,
      onTap: () => _openDetail(report),
      footerActions: [
        if (!widget.operatorUser.isSuspended && isAwaiting)
          FilledButton.icon(
            key: ValueKey('queue-verify-${report.id}'),
            onPressed: () => _openVerification(report),
            icon: const Icon(Icons.fact_check_outlined, size: 16),
            label: const Text('Verifikasi & Ubah Status'),
          )
        else
          OutlinedButton.icon(
            key: ValueKey('queue-verify-${report.id}'),
            onPressed: () => _openVerification(report),
            icon: const Icon(Icons.visibility_outlined, size: 16),
            label: Text(
              _filter == _VerifyQueueFilter.verified
                  ? 'Lihat Hasil Verifikasi'
                  : 'Lihat Detail Penugasan',
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final awaiting = widget.store.awaitingVerificationReports;
        final revisions = widget.store.needsRevisionReports;
        final verified = widget.store.verifiedReports;
        final items = switch (_filter) {
          _VerifyQueueFilter.awaiting => awaiting,
          _VerifyQueueFilter.revision => revisions,
          _VerifyQueueFilter.verified => verified,
        };

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 840;
            final isTwoColumn = constraints.maxWidth >= 960;
            final horizontalPad = isWide ? 24.0 : 16.0;
            final rowCount = isTwoColumn
                ? (items.length + 1) ~/ 2
                : items.length;

            return Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPad,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: c.surface,
                    border: Border(bottom: BorderSide(color: c.border)),
                  ),
                  child: Center(
                    heightFactor: 1.0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            ChoiceChip(
                              key: const ValueKey('verify-tab-awaiting'),
                              label: Text(
                                'Siap Verifikasi (${awaiting.length})',
                              ),
                              selected: _filter == _VerifyQueueFilter.awaiting,
                              onSelected: (_) => setState(
                                () => _filter = _VerifyQueueFilter.awaiting,
                              ),
                              showCheckmark: false,
                            ),
                            ChoiceChip(
                              key: const ValueKey('verify-tab-revision'),
                              label: Text('Revisi (${revisions.length})'),
                              selected: _filter == _VerifyQueueFilter.revision,
                              onSelected: (_) => setState(
                                () => _filter = _VerifyQueueFilter.revision,
                              ),
                              showCheckmark: false,
                            ),
                            ChoiceChip(
                              key: const ValueKey('verify-tab-verified'),
                              label: Text('Riwayat (${verified.length})'),
                              selected: _filter == _VerifyQueueFilter.verified,
                              onSelected: (_) => setState(
                                () => _filter = _VerifyQueueFilter.verified,
                              ),
                              showCheckmark: false,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1120),
                            child: EmptyStateView(
                              icon: Icons.fact_check_outlined,
                              title: _filter == _VerifyQueueFilter.awaiting
                                  ? 'Belum ada bukti menunggu verifikasi'
                                  : (_filter == _VerifyQueueFilter.revision
                                        ? 'Tidak ada penugasan dalam revisi'
                                        : 'Belum ada riwayat terverifikasi'),
                              message:
                                  'Laporan dengan bukti Petugas siap periksa akan '
                                  'muncul otomatis di sini.',
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: EdgeInsets.fromLTRB(
                            horizontalPad,
                            12,
                            horizontalPad,
                            28,
                          ),
                          itemCount: rowCount,
                          itemBuilder: (context, index) {
                            if (!isTwoColumn) {
                              return Center(
                                heightFactor: 1.0,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 1120,
                                  ),
                                  child: _buildVerifyCard(items[index]),
                                ),
                              );
                            }
                            final leftIndex = index * 2;
                            final left = items[leftIndex];
                            final right = leftIndex + 1 < items.length
                                ? items[leftIndex + 1]
                                : null;
                            return Center(
                              heightFactor: 1.0,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1120,
                                ),
                                child: _PairedRow(
                                  left: _buildVerifyCard(left),
                                  right: right != null
                                      ? _buildVerifyCard(right)
                                      : null,
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _AdminStatsTab extends StatelessWidget {
  const _AdminStatsTab({
    required this.store,
    required this.authStore,
    required this.adminUser,
    required this.onOpenReportsWithStatus,
    required this.onOpenModeration,
    required this.onOpenAccounts,
  });

  final CitizenStore store;
  final AuthStore authStore;
  final AppUser adminUser;
  final ValueChanged<ReportStatus?> onOpenReportsWithStatus;
  final VoidCallback onOpenModeration;
  final VoidCallback onOpenAccounts;

  Widget _buildStatGrid(List<Widget> tiles, {required bool isFourColumn}) {
    if (isFourColumn) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: tiles[i]),
          ],
        ],
      );
    }
    return Column(
      children: [
        for (var i = 0; i < tiles.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: tiles[i]),
              const SizedBox(width: 10),
              Expanded(
                child: i + 1 < tiles.length
                    ? tiles[i + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    return ListenableBuilder(
      listenable: Listenable.merge([store, authStore]),
      builder: (context, _) {
        final reports = store.reports.where((r) => !r.isDeleted).toList();
        final total = reports.length;
        final reported = reports
            .where((r) => r.status == ReportStatus.reported)
            .length;
        final inProgress = reports
            .where((r) => r.status == ReportStatus.inProgress)
            .length;
        final done = reports.where((r) => r.status == ReportStatus.done).length;
        final cannotResolve = reports
            .where((r) => r.status == ReportStatus.cannotResolve)
            .length;
        final completionRate = total == 0 ? 0 : ((done / total) * 100).round();
        final verifiedLogs = store.verifiedOversightLogs;

        final categoryCounts = <String, int>{};
        for (final report in reports) {
          categoryCounts.update(
            report.category,
            (val) => val + 1,
            ifAbsent: () => 1,
          );
        }
        final sortedCategories = categoryCounts.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

        final statusEntries = <(ReportStatus, int)>[
          (ReportStatus.reported, reported),
          (ReportStatus.inProgress, inProgress),
          (ReportStatus.done, done),
          (ReportStatus.cannotResolve, cannotResolve),
        ];

        final summaryTiles = <Widget>[
          _StatTile(
            key: const ValueKey('admin-stat-all'),
            label: 'Total Laporan',
            value: '$total',
            color: c.textPrimary,
            onTap: () => onOpenReportsWithStatus(null),
          ),
          _StatTile(
            key: const ValueKey('admin-stat-inProgress'),
            label: 'Sedang Diproses',
            value: '$inProgress',
            color: isDark
                ? const Color(0xFFFCD34D)
                : const Color(0xFF92400E),
            onTap: () => onOpenReportsWithStatus(ReportStatus.inProgress),
          ),
          _StatTile(
            key: const ValueKey('admin-stat-done'),
            label: 'Selesai',
            value: '$done',
            color: isDark
                ? const Color(0xFF86EFAC)
                : const Color(0xFF166534),
            onTap: () => onOpenReportsWithStatus(ReportStatus.done),
          ),
          _StatTile(
            label: 'Rasio Selesai',
            value: '$completionRate%',
            color: c.primary,
            onTap: () => onOpenReportsWithStatus(ReportStatus.done),
          ),
        ];

        final secondaryTiles = <Widget>[
          _StatTile(
            key: const ValueKey('admin-stat-reported'),
            label: 'Dilaporkan',
            value: '$reported',
            color: isDark
                ? const Color(0xFF7DD3FC)
                : const Color(0xFF075985),
            onTap: () => onOpenReportsWithStatus(ReportStatus.reported),
          ),
          _StatTile(
            key: const ValueKey('admin-stat-cannotResolve'),
            label: 'Tidak Selesai',
            value: '$cannotResolve',
            color: c.textSecondary,
            onTap: () => onOpenReportsWithStatus(ReportStatus.cannotResolve),
          ),
          _StatTile(
            key: const ValueKey('admin-stat-moderation'),
            label: 'Eskalasi Moderasi',
            value: '${store.escalatedFlagsCount}',
            color: store.escalatedFlagsCount > 0 ? c.danger : c.textSecondary,
            onTap: onOpenModeration,
          ),
          _StatTile(
            key: const ValueKey('admin-stat-accounts'),
            label: 'Total Akun (4 Peran)',
            value: '${authStore.allUsers.length}',
            color: isDark ? c.primary : UserRole.admin.color,
            onTap: onOpenAccounts,
          ),
        ];

        final categoryCard = Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Distribusi Kategori Laporan',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                if (sortedCategories.isEmpty)
                  Text(
                    'Belum ada laporan masuk.',
                    style: TextStyle(color: c.textMuted, fontSize: 13),
                  )
                else
                  ...sortedCategories.map((entry) {
                    final ratio = total == 0 ? 0.0 : entry.value / total;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                reportCategoryIcon(entry.key),
                                size: 15,
                                color: c.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  entry.key,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Text(
                                '${entry.value}',
                                style: TextStyle(
                                  color: c.textSecondary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 6,
                              backgroundColor: c.surfaceSubtle,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                c.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        );

        final publicStatusCard = Card(
          key: const ValueKey('admin-public-status-card'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Proporsi Status Publik',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                if (total == 0)
                  Text(
                    'Belum ada laporan masuk.',
                    style: TextStyle(color: c.textMuted, fontSize: 13),
                  )
                else
                  ...statusEntries.map((entry) {
                    final (status, count) = entry;
                    final ratio = count / total;
                    final pct = (ratio * 100).round();
                    final statusFg = status.foregroundColor(brightness);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => onOpenReportsWithStatus(status),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(status.icon, size: 15, color: statusFg),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    status.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: c.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                Text(
                                  '$count ($pct%)',
                                  style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: 6,
                                backgroundColor: c.surfaceSubtle,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  statusFg,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        );

        final oversightCard = Card(
          key: const ValueKey('admin-oversight-logs-card'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.verified_user_outlined,
                      size: 18,
                      color: c.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Pengawasan Hasil Verifikasi (${verifiedLogs.length})',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (verifiedLogs.isEmpty)
                  Text(
                    'Belum ada hasil penanganan yang terverifikasi Operator.',
                    style: TextStyle(color: c.textMuted, fontSize: 13),
                  )
                else
                  ...verifiedLogs.take(5).map((log) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(
                          KotaKuLayout.radiusChip,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ReportDetailPage(
                              store: store,
                              reportId: log.reportId,
                              currentUser: adminUser,
                              availableOfficers: authStore.activeOfficers,
                            ),
                          ),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: c.surfaceSubtle,
                            borderRadius: BorderRadius.circular(
                              KotaKuLayout.radiusChip,
                            ),
                            border: Border.all(color: c.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                log.reportTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: c.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Petugas: ${log.officerName}',
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.primarySoft,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      log.outcome.label,
                                      style: TextStyle(
                                        color: c.primary,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        );

        return LayoutBuilder(
          builder: (context, constraints) {
            final isExecutiveWide = constraints.maxWidth >= 900;
            final horizontalPad = constraints.maxWidth >= 840 ? 24.0 : 16.0;

            return ListView(
              padding: EdgeInsets.fromLTRB(
                horizontalPad,
                12,
                horizontalPad,
                28,
              ),
              children: [
                Center(
                  heightFactor: 1.0,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _RoleHeaderCard(
                          title: 'Ringkasan Operasional Kota',
                          subtitle:
                              'Ketuk kartu metrik di bawah untuk meninjau daftar laporan, '
                              'moderasi, atau akun terkait.',
                          accentColor:
                              isDark ? c.primary : UserRole.admin.color,
                        ),
                        const SizedBox(height: 12),
                        _buildStatGrid(
                          summaryTiles,
                          isFourColumn: isExecutiveWide,
                        ),
                        const SizedBox(height: 10),
                        _buildStatGrid(
                          secondaryTiles,
                          isFourColumn: isExecutiveWide,
                        ),
                        const SizedBox(height: 14),
                        if (isExecutiveWide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: categoryCard),
                              const SizedBox(width: 12),
                              Expanded(child: publicStatusCard),
                            ],
                          )
                        else ...[
                          categoryCard,
                          const SizedBox(height: 12),
                          publicStatusCard,
                        ],
                        const SizedBox(height: 12),
                        oversightCard,
                      ],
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
}

class _AppBarBadgedIconButton extends StatelessWidget {
  const _AppBarBadgedIconButton({
    required this.buttonKey,
    required this.tooltip,
    required this.icon,
    required this.badgeCount,
    required this.badgeColor,
    required this.onPressed,
  });

  final Key buttonKey;
  final String tooltip;
  final IconData icon;
  final int badgeCount;
  final Color badgeColor;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        IconButton(
          key: buttonKey,
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(icon),
        ),
        if (badgeCount > 0)
          Positioned(
            top: 8,
            right: 8,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  badgeCount > 9 ? '9+' : '$badgeCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

enum _AccountFilter { all, warga, operator, petugas, admin, suspended }

class _AdminAccountsTab extends StatefulWidget {
  const _AdminAccountsTab({
    required this.authStore,
    required this.currentUser,
  });

  final AuthStore authStore;
  final AppUser currentUser;

  @override
  State<_AdminAccountsTab> createState() => _AdminAccountsTabState();
}

class _AdminAccountsTabState extends State<_AdminAccountsTab> {
  final _searchController = TextEditingController();
  _AccountFilter _filter = _AccountFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openEditSheet(AppUser target) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => _AdminEditAccountSheet(
        authStore: widget.authStore,
        currentUser: widget.currentUser,
        targetUser: target,
      ),
    );
  }

  Widget _buildAccountCard(
    BuildContext context,
    AppUser user, {
    required KotaKuColors c,
    required bool isDark,
    double bottomPadding = KotaKuLayout.cardGap,
  }) {
    final roleColor = isDark ? c.primary : user.role.color;
    final roleBg = isDark
        ? c.primarySoft
        : user.role.color.withValues(alpha: 0.12);
    final isSelf = user.id == widget.currentUser.id;
    final reason = user.suspendedReason?.trim() ?? '';

    return Padding(
      padding: EdgeInsets.only(bottom: bottomPadding),
      child: Card(
        key: ValueKey('admin-account-card-${user.id}'),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openEditSheet(user),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: roleBg,
                  child: Icon(user.role.icon, color: roleColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            user.name,
                            style: TextStyle(
                              color: c.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (isSelf)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: c.primarySoft,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Anda',
                                style: TextStyle(
                                  color: c.primary,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.textMuted, fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: roleBg,
                              borderRadius: BorderRadius.circular(
                                KotaKuLayout.radiusChip,
                              ),
                            ),
                            child: Text(
                              user.role.label,
                              style: TextStyle(
                                color: roleColor,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: user.isSuspended
                                  ? c.dangerSoft
                                  : c.primarySoft,
                              borderRadius: BorderRadius.circular(
                                KotaKuLayout.radiusChip,
                              ),
                            ),
                            child: Text(
                              user.isSuspended ? 'Dinonaktifkan' : 'Aktif',
                              style: TextStyle(
                                color: user.isSuspended ? c.danger : c.primary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (user.isSuspended && reason.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Alasan: $reason',
                          style: TextStyle(color: c.danger, fontSize: 12),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(Icons.tune_rounded, size: 20, color: c.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListenableBuilder(
      listenable: widget.authStore,
      builder: (context, _) {
        final allUsers = widget.authStore.allUsers;
        final query = _searchController.text.trim().toLowerCase();
        final filtered = allUsers.where((user) {
          if (query.isNotEmpty) {
            final hay = '${user.name} ${user.email}'.toLowerCase();
            if (!hay.contains(query)) return false;
          }
          return switch (_filter) {
            _AccountFilter.all => true,
            _AccountFilter.warga => user.role == UserRole.warga,
            _AccountFilter.operator => user.role == UserRole.operator,
            _AccountFilter.petugas => user.role == UserRole.petugas,
            _AccountFilter.admin => user.role == UserRole.admin,
            _AccountFilter.suspended => user.isSuspended,
          };
        }).toList();

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 840;
            final isTwoColumn = constraints.maxWidth >= 960;
            final horizontalPad = isWide ? 24.0 : 16.0;
            final rowCount = isTwoColumn
                ? (filtered.length + 1) ~/ 2
                : filtered.length;

            return Column(
              children: [
                Container(
                  color: c.surface,
                  width: double.infinity,
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    10,
                    horizontalPad,
                    8,
                  ),
                  child: Center(
                    heightFactor: 1.0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: TextField(
                        key: const ValueKey('admin-account-search'),
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Cari nama atau email pengguna...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          suffixIcon: _searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Hapus pencarian',
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {});
                                  },
                                  icon: const Icon(Icons.close_rounded),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: c.surface,
                    border: Border(bottom: BorderSide(color: c.border)),
                  ),
                  child: Center(
                    heightFactor: 1.0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: SizedBox(
                        width: double.infinity,
                        child: SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                            horizontalPad,
                            0,
                            horizontalPad,
                            8,
                          ),
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final entry in const <(_AccountFilter, String)>[
                                (_AccountFilter.all, 'Semua'),
                                (_AccountFilter.warga, 'Warga'),
                                (_AccountFilter.operator, 'Operator'),
                                (_AccountFilter.petugas, 'Petugas'),
                                (_AccountFilter.admin, 'Admin'),
                                (_AccountFilter.suspended, 'Dinonaktifkan'),
                              ])
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    key: ValueKey(
                                      'admin-filter-${entry.$1.name}',
                                    ),
                                    label: Text(entry.$2),
                                    selected: _filter == entry.$1,
                                    onSelected: (_) =>
                                        setState(() => _filter = entry.$1),
                                    showCheckmark: false,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPad,
                      12,
                      horizontalPad,
                      28,
                    ),
                    itemCount: filtered.isEmpty ? 2 : rowCount + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Center(
                          heightFactor: 1.0,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1120),
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _RoleHeaderCard(
                                title:
                                    'Manajemen Akun (${filtered.length} dari '
                                    '${allUsers.length})',
                                subtitle:
                                    'Ketuk pengguna untuk mengubah peran atau '
                                    'mengaktifkan / menonaktifkan akun.',
                                accentColor:
                                    isDark ? c.primary : UserRole.admin.color,
                              ),
                            ),
                          ),
                        );
                      }
                      if (filtered.isEmpty) {
                        return Center(
                          heightFactor: 1.0,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1120),
                            child: EmptyStateView(
                              icon: Icons.manage_accounts_outlined,
                              title: 'Akun tidak ditemukan',
                              message:
                                  'Tidak ada akun yang cocok dengan filter saat ini.',
                              actionLabel:
                                  _filter != _AccountFilter.all ||
                                      query.isNotEmpty
                                  ? 'Reset Filter'
                                  : null,
                              onAction: () {
                                _searchController.clear();
                                setState(() => _filter = _AccountFilter.all);
                              },
                            ),
                          ),
                        );
                      }
                      if (!isTwoColumn) {
                        final user = filtered[index - 1];
                        return Center(
                          heightFactor: 1.0,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1120),
                            child: _buildAccountCard(
                              context,
                              user,
                              c: c,
                              isDark: isDark,
                            ),
                          ),
                        );
                      }
                      final leftIndex = (index - 1) * 2;
                      final leftUser = filtered[leftIndex];
                      final rightUser = leftIndex + 1 < filtered.length
                          ? filtered[leftIndex + 1]
                          : null;
                      return Center(
                        heightFactor: 1.0,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1120),
                          child: _PairedRow(
                            bottomSpacing: KotaKuLayout.cardGap,
                            left: _buildAccountCard(
                              context,
                              leftUser,
                              c: c,
                              isDark: isDark,
                              bottomPadding: 0,
                            ),
                            right: rightUser != null
                                ? _buildAccountCard(
                                    context,
                                    rightUser,
                                    c: c,
                                    isDark: isDark,
                                    bottomPadding: 0,
                                  )
                                : null,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _AdminEditAccountSheet extends StatefulWidget {
  const _AdminEditAccountSheet({
    required this.authStore,
    required this.currentUser,
    required this.targetUser,
  });

  final AuthStore authStore;
  final AppUser currentUser;
  final AppUser targetUser;

  @override
  State<_AdminEditAccountSheet> createState() => _AdminEditAccountSheetState();
}

class _AdminEditAccountSheetState extends State<_AdminEditAccountSheet> {
  late UserRole _selectedRole;
  late bool _isSuspended;
  late final TextEditingController _reasonController;
  bool _saving = false;
  String? _errorMessage;

  bool get _isSelf => widget.targetUser.id == widget.currentUser.id;

  @override
  void initState() {
    super.initState();
    _selectedRole = widget.targetUser.role;
    _isSuspended = widget.targetUser.isSuspended;
    _reasonController = TextEditingController(
      text: widget.targetUser.suspendedReason ?? '',
    );
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _errorMessage = null;
    });

    final result = await widget.authStore.updateUserByAdminAsync(
      userId: widget.targetUser.id,
      role: _selectedRole,
      isSuspended: _isSuspended,
      suspendedReason: _isSuspended ? _reasonController.text.trim() : null,
    );

    if (!mounted) return;
    if (result.status != AuthStatus.success) {
      setState(() {
        _saving = false;
        _errorMessage = result.message;
      });
      return;
    }

    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(result.message)));
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Center(
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            16,
            4,
            16,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Kelola Akun Pengguna',
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.targetUser.name} · ${widget.targetUser.email}',
            style: TextStyle(color: c.textSecondary, fontSize: 13),
          ),
          if (_isSelf) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.primarySoft,
                borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
              ),
              child: Text(
                'Akun Anda sendiri tidak dapat diturunkan perannya atau dinonaktifkan.',
                style: TextStyle(
                  color: c.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            'Peran Pengguna',
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: UserRole.values.map((role) {
              final selected = _selectedRole == role;
              return ChoiceChip(
                key: ValueKey('admin-edit-role-${role.name}'),
                label: Text(role.label),
                selected: selected,
                onSelected: _isSelf || _saving
                    ? null
                    : (_) => setState(() => _selectedRole = role),
                showCheckmark: false,
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            key: const ValueKey('admin-edit-suspend-switch'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Nonaktifkan Akun'),
            subtitle: const Text(
              'Pengguna tidak dapat masuk atau melakukan tindakan saat dinonaktifkan.',
            ),
            value: _isSuspended,
            onChanged: _isSelf || _saving
                ? null
                : (val) => setState(() => _isSuspended = val),
          ),
          if (_isSuspended) ...[
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('admin-edit-suspend-reason'),
              controller: _reasonController,
              maxLength: 300,
              maxLines: 2,
              enabled: !_saving,
              decoration: const InputDecoration(
                labelText: 'Alasan penonaktifan (opsional)',
                hintText: 'Contoh: Pelanggaran pedoman komunitas berulang',
              ),
            ),
          ],
          if (_errorMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              _errorMessage!,
              style: TextStyle(color: c.danger, fontSize: 12.5),
            ),
          ],
          const SizedBox(height: 14),
          FilledButton.icon(
            key: const ValueKey('admin-save-account-button'),
            onPressed: _isSelf || _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined, size: 18),
            label: Text(_saving ? 'Menyimpan...' : 'Simpan Perubahan'),
          ),
        ],
      ),
        ),
      ),
    );
  }
}

class _RoleProfileTab extends StatelessWidget {
  const _RoleProfileTab({
    required this.user,
    this.authStore,
    required this.reportStore,
    required this.scopeItems,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.onLogout,
  });

  final AppUser user;
  final AuthStore? authStore;
  final CitizenStore reportStore;
  final List<String> scopeItems;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode>? onThemeModeChanged;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final store = authStore;
    if (store == null) return _buildContent(context);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    final c = KotaKuColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeUser = authStore?.currentUser ?? user;
    final accent = isDark ? c.primary : activeUser.role.color;
    final accentBg = isDark
        ? c.primarySoft
        : activeUser.role.color.withValues(alpha: 0.12);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 840;
        final horizontalPad = isWide ? 24.0 : 16.0;
        return ListView(
          padding: EdgeInsets.fromLTRB(horizontalPad, 14, horizontalPad, 30),
          children: [
            Center(
              heightFactor: 1.0,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            AuthorAvatar(
                              name: activeUser.name,
                              initials: activeUser.initials,
                              photoUrl: activeUser.photoUrl,
                              size: 56,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    activeUser.name,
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
                                    activeUser.email,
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
                                      color: accentBg,
                                      borderRadius: BorderRadius.circular(
                                        KotaKuLayout.radiusChip,
                                      ),
                                    ),
                                    child: Text(
                                      '${activeUser.role.label} · ${activeUser.role.subtitle}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: accent,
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
                                if (authStore != null) {
                                  EditProfileDialog.show(
                                    context,
                                    user: activeUser,
                                    authStore: authStore!,
                                  );
                                }
                              },
                              icon: const Icon(Icons.edit_outlined),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hak Akses & Tugas Utama',
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            ...scopeItems.map(
                              (item) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.check_circle_outline_rounded,
                                      size: 18,
                                      color: accent,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        item,
                                        style: TextStyle(
                                          color: c.textPrimary,
                                          fontSize: 13,
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (onThemeModeChanged != null) ...[
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tema Aplikasi',
                                style: TextStyle(
                                  color: c.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                child: SegmentedButton<ThemeMode>(
                                  segments: const [
                                    ButtonSegment(
                                      value: ThemeMode.system,
                                      label: Text('Sistem'),
                                    ),
                                    ButtonSegment(
                                      value: ThemeMode.light,
                                      label: Text('Terang'),
                                    ),
                                    ButtonSegment(
                                      value: ThemeMode.dark,
                                      label: Text('Gelap'),
                                    ),
                                  ],
                                  selected: {themeMode},
                                  showSelectedIcon: false,
                                  onSelectionChanged: (selection) =>
                                      onThemeModeChanged!(selection.first),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Card(
                      child: ListTile(
                        key: const ValueKey('role-settings-button'),
                        leading: Icon(
                          Icons.settings_outlined,
                          color: c.textPrimary,
                        ),
                        title: Text(
                          'Pengaturan',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          'Tema, data lokal & info aplikasi',
                          style: TextStyle(color: c.textMuted, fontSize: 12),
                        ),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: c.textMuted,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => SettingsPage(
                              store: reportStore,
                              themeMode: themeMode,
                              onThemeModeChanged: onThemeModeChanged,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: ListTile(
                        key: const ValueKey('role-logout-button'),
                        leading: Icon(Icons.logout_rounded, color: c.danger),
                        title: Text(
                          'Keluar dari Akun',
                          style: TextStyle(
                            color: c.danger,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: c.danger,
                        ),
                        onTap: () => _confirmLogout(context, onLogout),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _RoleHeaderCard extends StatelessWidget {
  const _RoleHeaderCard({
    required this.title,
    required this.subtitle,
    required this.accentColor,
  });

  final String title;
  final String subtitle;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: accentColor, width: 3)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    super.key,
    required this.label,
    required this.value,
    required this.color,
    this.onTap,
  });

  final String label;
  final String value;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      value,
                      style: TextStyle(
                        color: color,
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  if (onTap != null)
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 13,
                      color: c.textMuted,
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _confirmLogout(BuildContext context, VoidCallback onLogout) async {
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
    onLogout();
  }
}
