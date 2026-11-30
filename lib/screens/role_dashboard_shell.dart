import 'package:flutter/material.dart';

import '../app/kotaku_app.dart';
import '../models/app_user.dart';
import '../models/city_report.dart';
import '../state/auth_store.dart';
import '../state/citizen_store.dart';
import '../widgets/report_card.dart';
import 'operator_map_tab.dart';
import 'report_detail_page.dart';

class RoleDashboardShell extends StatefulWidget {
  const RoleDashboardShell({
    super.key,
    required this.user,
    required this.authStore,
    required this.reportStore,
    required this.onLogout,
  });

  final AppUser user;
  final AuthStore authStore;
  final CitizenStore reportStore;
  final VoidCallback onLogout;

  @override
  State<RoleDashboardShell> createState() => _RoleDashboardShellState();
}

class _RoleDashboardShellState extends State<RoleDashboardShell> {
  int _tab = 0;

  /// Tabs opened at least once. Heavy tabs (the map) are only built after the
  /// first visit so OSM tiles are not requested until the user needs them.
  final Set<int> _visitedTabs = {0};

  @override
  Widget build(BuildContext context) {
    final destinations = _destinationsForRole(widget.user.role);
    final safeIndex = _tab.clamp(0, destinations.length - 1);
    final pages = _pagesForRole(widget.user.role);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Halo, ${widget.user.firstName}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
            Text(
              'Dashboard ${widget.user.role.label} · KotaKu Lapor',
              style: const TextStyle(color: muted, fontSize: 11),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Chip(
              visualDensity: VisualDensity.compact,
              side: BorderSide(
                color: widget.user.role.color.withValues(alpha: 0.35),
              ),
              backgroundColor: widget.user.role.color.withValues(alpha: 0.1),
              avatar: Icon(
                widget.user.role.icon,
                size: 15,
                color: widget.user.role.color,
              ),
              label: Text(
                widget.user.role.label,
                style: TextStyle(
                  color: widget.user.role.color,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIndex,
        onDestinationSelected: (index) => setState(() {
          _tab = index;
          _visitedTabs.add(index);
        }),
        destinations: destinations,
      ),
    );
  }

  List<NavigationDestination> _destinationsForRole(UserRole role) {
    return switch (role) {
      UserRole.operator => const [
        NavigationDestination(
          icon: Icon(Icons.dashboard_outlined),
          selectedIcon: Icon(Icons.dashboard_rounded),
          label: 'Pantau',
        ),
        NavigationDestination(
          icon: Icon(Icons.map_outlined),
          selectedIcon: Icon(Icons.map_rounded),
          label: 'Peta',
        ),
        NavigationDestination(
          icon: Icon(Icons.assignment_ind_outlined),
          selectedIcon: Icon(Icons.assignment_ind_rounded),
          label: 'Penugasan',
        ),
        NavigationDestination(
          icon: Icon(Icons.fact_check_outlined),
          selectedIcon: Icon(Icons.fact_check_rounded),
          label: 'Verifikasi',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'Profil',
        ),
      ],
      UserRole.petugas => const [
        NavigationDestination(
          icon: Icon(Icons.engineering_outlined),
          selectedIcon: Icon(Icons.engineering_rounded),
          label: 'Tugas',
        ),
        NavigationDestination(
          icon: Icon(Icons.history_rounded),
          selectedIcon: Icon(Icons.history_rounded),
          label: 'Riwayat',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'Profil',
        ),
      ],
      UserRole.admin => const [
        NavigationDestination(
          icon: Icon(Icons.bar_chart_outlined),
          selectedIcon: Icon(Icons.bar_chart_rounded),
          label: 'Statistik',
        ),
        NavigationDestination(
          icon: Icon(Icons.gavel_outlined),
          selectedIcon: Icon(Icons.gavel_rounded),
          label: 'Moderasi',
        ),
        NavigationDestination(
          icon: Icon(Icons.manage_accounts_outlined),
          selectedIcon: Icon(Icons.manage_accounts_rounded),
          label: 'Akun',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'Profil',
        ),
      ],
      UserRole.warga => const [
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'Profil',
        ),
      ],
    };
  }

  List<Widget> _pagesForRole(UserRole role) {
    return switch (role) {
      UserRole.operator => [
        _ReportsMonitorTab(
          title: 'Pantauan Laporan Masuk',
          subtitle:
              'Operator memantau feed laporan warga, memilih Petugas aktif, '
              'dan menetapkan status publik setelah verifikasi.',
          store: widget.reportStore,
          accentColor: role.color,
        ),
        _visitedTabs.contains(1)
            ? OperatorMapTab(store: widget.reportStore)
            : const SizedBox.shrink(),
        _StatusFilteredReportsTab(
          title: 'Antrean Penugasan Petugas',
          subtitle:
              'Laporan berstatus Dilaporkan siap diteruskan ke Petugas '
              'lapangan sehingga status publik berubah menjadi Diproses.',
          store: widget.reportStore,
          statuses: const {ReportStatus.reported, ReportStatus.inProgress},
        ),
        _StatusFilteredReportsTab(
          title: 'Verifikasi Bukti Lapangan',
          subtitle:
              'Periksa foto bukti dan catatan Petugas untuk menetapkan status '
              'Selesai, Tidak Dapat Diselesaikan, atau Perlu Revisi.',
          store: widget.reportStore,
          statuses: const {
            ReportStatus.inProgress,
            ReportStatus.done,
            ReportStatus.cannotResolve,
          },
        ),
        _RoleProfileTab(
          user: widget.user,
          scopeItems: const [
            'Memantau feed forum dan peta situasi',
            'Meninjau antrean moderasi untuk klasifikasi & eskalasi',
            'Menugaskan laporan aktif ke Petugas lapangan',
            'Memverifikasi foto bukti & menetapkan status akhir publik',
          ],
          onLogout: widget.onLogout,
        ),
      ],
      UserRole.petugas => [
        _StatusFilteredReportsTab(
          title: 'Daftar Tugas Lapangan',
          subtitle:
              'Status internal Petugas: Menunggu Diterima, Diterima, Dalam '
              'Pengerjaan, Menunggu Verifikasi, Perlu Revisi, dan Terverifikasi. '
              'Petugas tidak mengubah status publik secara langsung.',
          store: widget.reportStore,
          statuses: const {ReportStatus.inProgress},
        ),
        _StatusFilteredReportsTab(
          title: 'Riwayat Penanganan',
          subtitle:
              'Riwayat tugas yang telah dikirimkan foto bukti dan catatannya '
              'kepada Operator untuk diverifikasi.',
          store: widget.reportStore,
          statuses: const {ReportStatus.done, ReportStatus.cannotResolve},
        ),
        _RoleProfileTab(
          user: widget.user,
          scopeItems: const [
            'Menerima penugasan khusus dari Operator',
            'Menangani masalah di titik lokasi laporan',
            'Mengunggah foto bukti dan catatan penanganan lapangan',
            'Mengirim laporan hasil pekerjaan ke Operator',
          ],
          onLogout: widget.onLogout,
        ),
      ],
      UserRole.admin => [
        _AdminStatsTab(store: widget.reportStore, authStore: widget.authStore),
        _ReportsMonitorTab(
          title: 'Antrean Moderasi & Pin Darurat',
          subtitle:
              'Admin berwenang melakukan soft-delete pelanggaran '
              '(<telah dihapus admin>) dan menyematkan laporan darurat. '
              'Admin tidak menetapkan status operasional akhir laporan.',
          store: widget.reportStore,
          accentColor: role.color,
        ),
        _AdminAccountsTab(authStore: widget.authStore),
        _RoleProfileTab(
          user: widget.user,
          scopeItems: const [
            'Mengelola akun & mengubah peran (Warga, Operator, Petugas)',
            'Menonaktifkan (suspend) atau mengaktifkan kembali akun',
            'Soft-delete laporan/komentar pelanggar & pin laporan darurat',
            'Memantau statistik kota dan pengawasan hasil verifikasi',
          ],
          onLogout: widget.onLogout,
        ),
      ],
      UserRole.warga => [
        _RoleProfileTab(
          user: widget.user,
          scopeItems: const ['Akses standar Warga'],
          onLogout: widget.onLogout,
        ),
      ],
    };
  }
}

class _ReportsMonitorTab extends StatelessWidget {
  const _ReportsMonitorTab({
    required this.title,
    required this.subtitle,
    required this.store,
    required this.accentColor,
  });

  final String title;
  final String subtitle;
  final CitizenStore store;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final reports = store.reports;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          children: [
            _RoleHeaderCard(
              title: title,
              subtitle: subtitle,
              accentColor: accentColor,
            ),
            const SizedBox(height: 14),
            ...reports.map(
              (report) => ReportCard(
                report: report,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ReportDetailPage(
                      store: store,
                      reportId: report.id,
                    ),
                  ),
                ),
              ),
            ),
          ],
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
  });

  final String title;
  final String subtitle;
  final CitizenStore store;
  final Set<ReportStatus> statuses;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final filtered = store.reports
            .where((report) => statuses.contains(report.status))
            .toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          children: [
            _RoleHeaderCard(
              title: title,
              subtitle: subtitle,
              accentColor: teal,
            ),
            const SizedBox(height: 14),
            if (filtered.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Belum ada laporan pada daftar ini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: muted),
                  ),
                ),
              )
            else
              ...filtered.map(
                (report) => ReportCard(
                  report: report,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ReportDetailPage(
                        store: store,
                        reportId: report.id,
                      ),
                    ),
                  ),
                ),
              ),
          ],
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
    return ListenableBuilder(
      listenable: Listenable.merge([store, authStore]),
      builder: (context, _) {
        final reports = store.reports;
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

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          children: [
            const _RoleHeaderCard(
              title: 'Ringkasan Statistik Kota',
              subtitle:
                  'Pengawasan status laporan masyarakat dan total akun '
                  'terdaftar across 4 peran.',
              accentColor: Color(0xFF7C3AED),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _StatTile(
                  label: 'Dilaporkan',
                  value: '$reported',
                  color: const Color(0xFF2563EB),
                ),
                _StatTile(
                  label: 'Diproses',
                  value: '$inProgress',
                  color: const Color(0xFFD97706),
                ),
                _StatTile(
                  label: 'Selesai',
                  value: '$done',
                  color: teal,
                ),
                _StatTile(
                  label: 'Tidak Selesai',
                  value: '$cannotResolve',
                  color: const Color(0xFFDC2626),
                ),
                _StatTile(
                  label: 'Total Akun',
                  value: '${authStore.allUsers.length}',
                  color: const Color(0xFF7C3AED),
                ),
              ],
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
    return ListenableBuilder(
      listenable: authStore,
      builder: (context, _) {
        final users = authStore.allUsers;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          children: [
            const _RoleHeaderCard(
              title: 'Manajemen Akun (4 Peran)',
              subtitle:
                  'Daftar akun sementara. Pengubahan role dan suspend penuh '
                  'akan terhubung ke Firestore pada tahap backend.',
              accentColor: Color(0xFF7C3AED),
            ),
            const SizedBox(height: 14),
            ...users.map(
              (user) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: user.role.color.withValues(alpha: 0.14),
                      child: Icon(user.role.icon, color: user.role.color),
                    ),
                    title: Text(
                      user.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${user.email} · ${user.role.label}',
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: user.isSuspended
                            ? const Color(0xFFFEE2E2)
                            : const Color(0xFFD8F1EB),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        user.isSuspended ? 'Suspended' : 'Aktif',
                        style: TextStyle(
                          color: user.isSuspended
                              ? const Color(0xFFB91C1C)
                              : teal,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _RoleProfileTab extends StatelessWidget {
  const _RoleProfileTab({
    required this.user,
    required this.scopeItems,
    required this.onLogout,
  });

  final AppUser user;
  final List<String> scopeItems;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: user.role.color.withValues(alpha: 0.14),
                  child: Text(
                    user.initials,
                    style: TextStyle(
                      color: user.role.color,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        style: const TextStyle(
                          color: ink,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user.email,
                        style: const TextStyle(color: muted, fontSize: 13),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${user.role.label} · ${user.role.subtitle}',
                        style: TextStyle(
                          color: user.role.color,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Hak Akses & Tugas Utama',
                  style: TextStyle(
                    color: ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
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
                          size: 17,
                          color: user.role.color,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item,
                            style: const TextStyle(
                              color: ink,
                              fontSize: 13,
                              height: 1.35,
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
        const SizedBox(height: 14),
        Card(
          child: ListTile(
            leading: const Icon(Icons.logout_rounded, color: Color(0xFFB91C1C)),
            title: const Text(
              'Keluar dari Akun',
              style: TextStyle(
                color: Color(0xFFB91C1C),
                fontWeight: FontWeight.w700,
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: accentColor,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: const TextStyle(color: muted, fontSize: 12.5, height: 1.4),
            ),
          ],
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
    return SizedBox(
      width: 148,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: const TextStyle(
                  color: muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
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
        'Anda akan kembali ke halaman login KotaKu Lapor.',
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
