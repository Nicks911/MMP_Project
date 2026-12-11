import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../models/app_user.dart';
import '../models/city_report.dart';
import '../state/auth_store.dart';
import '../state/citizen_store.dart';
import '../widgets/edit_profile_dialog.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/kotaku_bottom_nav_bar.dart';
import '../widgets/report_card.dart';
import '../widgets/report_status_style.dart';
import 'officer_tasks_tab.dart';
import 'operator_assignment_page.dart';
import 'operator_map_tab.dart';
import 'operator_verification_page.dart';
import 'report_detail_page.dart';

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

  @override
  void initState() {
    super.initState();
    // Petugas lands directly on their primary "Tugas" tab (center button).
    _tab = widget.user.role == UserRole.petugas ? 1 : 0;
    _visitedTabs = {_tab};
  }

  void _selectTab(int pageIndex) {
    setState(() {
      _tab = pageIndex;
      _visitedTabs.add(pageIndex);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final navSpec = _navSpecForRole(widget.user.role);
    final pages = _pagesForRole(widget.user.role);
    final safeIndex = _tab.clamp(0, pages.length - 1);
    final centerTabIndex = navSpec.leftItems.length;
    final int? selectedSideIndex = safeIndex == centerTabIndex
        ? null
        : (safeIndex < centerTabIndex ? safeIndex : safeIndex - 1);

    final roleAccent = isDark ? c.primary : widget.user.role.color;
    final roleBg = isDark
        ? c.primarySoft
        : widget.user.role.color.withValues(alpha: 0.1);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: KotaKuLayout.screenPaddingX,
        title: Column(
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
              'Dashboard ${widget.user.role.label} · KotaKu Lapor',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.textMuted, fontSize: 12),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: roleBg,
                borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.user.role.icon, size: 14, color: roleAccent),
                  const SizedBox(width: 4),
                  Text(
                    widget.user.role.label,
                    style: TextStyle(
                      color: roleAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('role-logout-button'),
            tooltip: 'Keluar',
            onPressed: () => _confirmLogout(context, widget.onLogout),
            icon: const Icon(Icons.logout_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: IndexedStack(index: safeIndex, children: pages),
      bottomNavigationBar: KotaKuBottomNavBar(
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
          onTap: () => _selectTab(centerTabIndex),
        ),
      ),
    );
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
      UserRole.operator => const _RoleNavSpec(
        leftItems: [
          KotaKuNavItem(icon: Icons.dashboard_outlined, label: 'Pantau'),
          KotaKuNavItem(icon: Icons.map_outlined, label: 'Peta'),
        ],
        centerIcon: Icons.assignment_ind_outlined,
        centerSelectedIcon: Icons.assignment_ind_rounded,
        centerTooltip: 'Antrean Penugasan',
        rightItems: [
          KotaKuNavItem(icon: Icons.fact_check_outlined, label: 'Verifikasi'),
          KotaKuNavItem(icon: Icons.person_outline_rounded, label: 'Profil'),
        ],
      ),
      UserRole.petugas => const _RoleNavSpec(
        leftItems: [
          KotaKuNavItem(icon: Icons.history_rounded, label: 'Riwayat'),
        ],
        centerIcon: Icons.engineering_outlined,
        centerSelectedIcon: Icons.engineering_rounded,
        centerTooltip: 'Tugas Lapangan',
        rightItems: [
          KotaKuNavItem(icon: Icons.person_outline_rounded, label: 'Profil'),
        ],
      ),
      UserRole.admin => const _RoleNavSpec(
        leftItems: [
          KotaKuNavItem(icon: Icons.bar_chart_outlined, label: 'Statistik'),
          KotaKuNavItem(icon: Icons.home_outlined, label: 'Laporan'),
        ],
        centerIcon: Icons.gavel_outlined,
        centerSelectedIcon: Icons.gavel_rounded,
        centerTooltip: 'Moderasi Konten',
        rightItems: [
          KotaKuNavItem(icon: Icons.manage_accounts_outlined, label: 'Akun'),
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
        ),
        _visitedTabs.contains(1)
            ? OperatorMapTab(
                store: widget.reportStore,
                currentUser: widget.user,
                authStore: widget.authStore,
              )
            : const SizedBox.shrink(),
        _StatusFilteredReportsTab(
          title: 'Antrean Penugasan Petugas',
          subtitle:
              'Laporan berstatus Dilaporkan siap diteruskan ke Petugas '
              'lapangan menjadi Diproses.',
          store: widget.reportStore,
          statuses: const {ReportStatus.reported, ReportStatus.inProgress},
          currentUser: widget.user,
          authStore: widget.authStore,
        ),
        _StatusFilteredReportsTab(
          title: 'Verifikasi Bukti Lapangan',
          subtitle:
              'Periksa foto bukti dan catatan Petugas untuk menetapkan status '
              'akhir publik atau meminta revisi.',
          store: widget.reportStore,
          statuses: const {
            ReportStatus.inProgress,
            ReportStatus.done,
            ReportStatus.cannotResolve,
          },
          prioritizeAwaitingVerification: true,
          currentUser: widget.user,
          authStore: widget.authStore,
        ),
        _RoleProfileTab(
          user: widget.user,
          authStore: widget.authStore,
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
        _AdminStatsTab(store: widget.reportStore, authStore: widget.authStore),
        _ReportsMonitorTab(
          title: 'Pantauan Laporan Publik',
          subtitle:
              'Pengawasan lintas laporan warga dan hasil verifikasi lapangan '
              'secara keseluruhan.',
          store: widget.reportStore,
          accentColor: role.color,
        ),
        _ReportsMonitorTab(
          title: 'Antrean Moderasi & Pin Darurat',
          subtitle:
              'Soft-delete pelanggaran (<telah dihapus admin>) dan sematkan '
              'laporan darurat. Status operasional akhir ditetapkan Operator.',
          store: widget.reportStore,
          accentColor: role.color,
        ),
        _AdminAccountsTab(authStore: widget.authStore),
        _RoleProfileTab(
          user: widget.user,
          authStore: widget.authStore,
          scopeItems: const [
            'Mengelola akun & mengubah peran (Warga, Operator, Petugas)',
            'Menonaktifkan (suspend) atau mengaktifkan kembali akun',
            'Soft-delete laporan/komentar pelanggar & pin laporan darurat',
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
  });

  final List<KotaKuNavItem> leftItems;
  final List<KotaKuNavItem> rightItems;
  final IconData centerIcon;
  final IconData centerSelectedIcon;
  final String centerTooltip;
}

class _ReportsMonitorTab extends StatelessWidget {
  const _ReportsMonitorTab({
    required this.title,
    required this.subtitle,
    required this.store,
    required this.accentColor,
    this.currentUser,
    this.authStore,
  });

  final String title;
  final String subtitle;
  final CitizenStore store;
  final Color accentColor;
  final AppUser? currentUser;
  final AuthStore? authStore;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final reports = store.reports;
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          itemCount: reports.isEmpty ? 2 : reports.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _RoleHeaderCard(
                  title: title,
                  subtitle: subtitle,
                  accentColor: accentColor,
                ),
              );
            }
            if (reports.isEmpty) {
              return const EmptyStateView(
                icon: Icons.inbox_outlined,
                title: 'Belum ada laporan',
                message: 'Laporan masyarakat yang masuk akan tampil di sini.',
              );
            }
            final report = reports[index - 1];
            return ReportCard(
              report: report,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ReportDetailPage(
                    store: store,
                    reportId: report.id,
                    currentUser: currentUser,
                    availableOfficers: authStore?.activeOfficers ?? const [],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _StatusFilteredReportsTab extends StatelessWidget {
  const _StatusFilteredReportsTab({
    required this.title,
    required this.subtitle,
    required this.store,
    required this.statuses,
    this.prioritizeAwaitingVerification = false,
    this.currentUser,
    this.authStore,
  });

  final String title;
  final String subtitle;
  final CitizenStore store;
  final Set<ReportStatus> statuses;
  final bool prioritizeAwaitingVerification;
  final AppUser? currentUser;
  final AuthStore? authStore;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final filtered = store.reports
            .where((report) => statuses.contains(report.status))
            .toList();
        if (prioritizeAwaitingVerification) {
          filtered.sort((a, b) {
            final aWaiting =
                a.assignment?.status == AssignmentStatus.awaitingVerification;
            final bWaiting =
                b.assignment?.status == AssignmentStatus.awaitingVerification;
            if (aWaiting != bWaiting) return aWaiting ? -1 : 1;
            return b.createdAt.compareTo(a.createdAt);
          });
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          itemCount: filtered.isEmpty ? 2 : filtered.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _RoleHeaderCard(
                  title: title,
                  subtitle: subtitle,
                  accentColor: c.primary,
                ),
              );
            }
            if (filtered.isEmpty) {
              return const EmptyStateView(
                icon: Icons.assignment_outlined,
                title: 'Tidak ada laporan',
                message: 'Belum ada laporan pada antrean ini.',
              );
            }
            final report = filtered[index - 1];
            final operatorUser = currentUser;
            final isOperator =
                operatorUser?.role == UserRole.operator &&
                !(operatorUser?.isSuspended ?? true);
            final assignment = report.assignment;
            final canAssign =
                isOperator &&
                (report.status == ReportStatus.reported ||
                    (report.status == ReportStatus.inProgress &&
                        (assignment == null ||
                            assignment.status ==
                                AssignmentStatus.pendingAcceptance)));
            final isAwaitingVerification =
                isOperator &&
                assignment?.status == AssignmentStatus.awaitingVerification;

            void openDetail() {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ReportDetailPage(
                    store: store,
                    reportId: report.id,
                    currentUser: currentUser,
                    availableOfficers: authStore?.activeOfficers ?? const [],
                  ),
                ),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ReportCard(report: report, onTap: openDetail),
                if (prioritizeAwaitingVerification && isAwaitingVerification)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: FilledButton.icon(
                      key: ValueKey('queue-verify-${report.id}'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => OperatorVerificationPage(
                            store: store,
                            reportId: report.id,
                            operatorUser: operatorUser!,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.fact_check_outlined, size: 18),
                      label: const Text('Verifikasi & Ubah Status'),
                    ),
                  )
                else if (!prioritizeAwaitingVerification && canAssign)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: FilledButton.icon(
                      key: ValueKey('queue-assign-${report.id}'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => OperatorAssignmentPage(
                            store: store,
                            reportId: report.id,
                            operatorUser: operatorUser!,
                            availableOfficers:
                                authStore?.activeOfficers ?? const [],
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.assignment_ind_outlined, size: 18),
                      label: Text(
                        assignment == null
                            ? 'Tugaskan ke Petugas'
                            : 'Ubah Penugasan Petugas',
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

class _AdminStatsTab extends StatelessWidget {
  const _AdminStatsTab({required this.store, required this.authStore});

  final CitizenStore store;
  final AuthStore authStore;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListenableBuilder(
      listenable: Listenable.merge([store, authStore]),
      builder: (context, _) {
        final reports = store.reports;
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

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            _RoleHeaderCard(
              title: 'Ringkasan Operasional Kota',
              subtitle:
                  'Status penanganan laporan masyarakat dan jumlah akun '
                  'terdaftar pada 4 peran.',
              accentColor: isDark ? c.primary : UserRole.admin.color,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _StatTile(
                    label: 'Total Laporan',
                    value: '$total',
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatTile(
                    label: 'Sedang Diproses',
                    value: '$inProgress',
                    color: isDark
                        ? const Color(0xFFFCD34D)
                        : const Color(0xFF92400E),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _StatTile(
                    label: 'Selesai',
                    value: '$done',
                    color: isDark
                        ? const Color(0xFF86EFAC)
                        : const Color(0xFF166534),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatTile(
                    label: 'Rasio Selesai',
                    value: '$completionRate%',
                    color: c.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _StatTile(
                    label: 'Dilaporkan',
                    value: '$reported',
                    color: isDark
                        ? const Color(0xFF7DD3FC)
                        : const Color(0xFF075985),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatTile(
                    label: 'Tidak Selesai',
                    value: '$cannotResolve',
                    color: c.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _StatTile(
              label: 'Total Akun Terdaftar (4 Peran)',
              value: '${authStore.allUsers.length}',
              color: isDark ? c.primary : UserRole.admin.color,
            ),
          ],
        );
      },
    );
  }
}

class _AdminAccountsTab extends StatelessWidget {
  const _AdminAccountsTab({required this.authStore});

  final AuthStore authStore;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListenableBuilder(
      listenable: authStore,
      builder: (context, _) {
        final users = authStore.allUsers;
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          itemCount: users.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _RoleHeaderCard(
                  title: 'Manajemen Akun (4 Peran)',
                  subtitle:
                      'Daftar akun aktif dan suspended. Pengubahan peran penuh '
                      'terhubung ke Firestore pada tahap backend.',
                  accentColor: isDark ? c.primary : UserRole.admin.color,
                ),
              );
            }
            final user = users[index - 1];
            final roleColor = isDark ? c.primary : user.role.color;
            final roleBg = isDark
                ? c.primarySoft
                : user.role.color.withValues(alpha: 0.12);
            return Padding(
              padding: const EdgeInsets.only(bottom: KotaKuLayout.cardGap),
              child: Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: roleBg,
                    child: Icon(user.role.icon, color: roleColor, size: 20),
                  ),
                  title: Text(
                    user.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    '${user.email} · ${user.role.label}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.textMuted, fontSize: 12),
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: user.isSuspended ? c.dangerSoft : c.primarySoft,
                      borderRadius: BorderRadius.circular(
                        KotaKuLayout.radiusChip,
                      ),
                    ),
                    child: Text(
                      user.isSuspended ? 'Suspended' : 'Aktif',
                      style: TextStyle(
                        color: user.isSuspended ? c.danger : c.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _RoleProfileTab extends StatelessWidget {
  const _RoleProfileTab({
    required this.user,
    this.authStore,
    required this.scopeItems,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.onLogout,
  });

  final AppUser user;
  final AuthStore? authStore;
  final List<String> scopeItems;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode>? onThemeModeChanged;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? c.primary : user.role.color;
    final accentBg = isDark
        ? c.primarySoft
        : user.role.color.withValues(alpha: 0.12);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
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
                          color: accentBg,
                          borderRadius: BorderRadius.circular(
                            KotaKuLayout.radiusChip,
                          ),
                        ),
                        child: Text(
                          '${user.role.label} · ${user.role.subtitle}',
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
                        user: user,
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
            leading: Icon(Icons.logout_rounded, color: c.danger),
            title: Text(
              'Keluar dari Akun',
              style: TextStyle(
                color: c.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
            trailing: Icon(Icons.chevron_right_rounded, color: c.danger),
            onTap: () => _confirmLogout(context, onLogout),
          ),
        ),
      ],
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
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 22,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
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
