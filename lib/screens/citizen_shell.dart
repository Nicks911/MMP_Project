import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../app/kotaku_app.dart';
import '../models/app_user.dart';
import '../models/city_report.dart';
import '../state/citizen_store.dart';
import '../widgets/report_card.dart';
import 'create_report_page.dart';
import 'report_detail_page.dart';

class CitizenShell extends StatefulWidget {
  const CitizenShell({
    super.key,
    required this.store,
    required this.user,
    required this.onLogout,
  });

  final CitizenStore store;
  final AppUser user;
  final VoidCallback onLogout;

  @override
  State<CitizenShell> createState() => _CitizenShellState();
}

class _CitizenShellState extends State<CitizenShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final titles = ['Beranda', 'Laporanku', 'Profil'];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: _tab == 0
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Halo, ${widget.user.firstName}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                  const Text(
                    'KotaKu Lapor · Bandung',
                    style: TextStyle(color: muted, fontSize: 11),
                  ),
                ],
              )
            : Text(
                titles[_tab],
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
        actions: [
          if (_tab == 0) ...[
            IconButton(
              tooltip: 'Asisten AI',
              onPressed: () => _showInfo(
                context,
                'Asisten AI',
                'Asisten Gemini akan tersedia setelah layanan AI '
                    'dihubungkan.',
              ),
              icon: const Icon(Icons.auto_awesome_outlined),
            ),
          ],
          IconButton(
            tooltip: 'Notifikasi',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const _NotificationsPage(),
              ),
            ),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          _HomeTab(store: widget.store),
          _MyReportsTab(store: widget.store),
          _ProfileTab(
            user: widget.user,
            store: widget.store,
            onLogout: widget.onLogout,
          ),
        ],
      ),
      floatingActionButton: _tab == 0
          ? FloatingActionButton.extended(
              key: const ValueKey('create-report'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CreateReportPage(store: widget.store),
                ),
              ),
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('Lapor'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment_rounded),
            label: 'Laporanku',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

class _HomeTab extends StatefulWidget {
  const _HomeTab({required this.store});

  final CitizenStore store;

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  final _searchController = TextEditingController();
  String _category = 'Semua';
  bool _showMap = false;
  String _sort = 'Terbaru';
  String _status = 'Semua status';
  Position? _userPosition;

  static const _categories = [
    'Semua',
    'Jalan',
    'Sampah',
    'Banjir & Drainase',
    'Lampu Jalan',
    'Fasilitas Umum',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Cari laporan di sekitar...',
                  prefixIcon: const Icon(Icons.search_rounded),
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
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(
                          value: false,
                          icon: Icon(Icons.view_agenda_outlined),
                          label: Text('Daftar'),
                        ),
                        ButtonSegment(
                          value: true,
                          icon: Icon(Icons.map_outlined),
                          label: Text('Peta'),
                        ),
                      ],
                      selected: {_showMap},
                      showSelectedIcon: false,
                      onSelectionChanged: (selection) =>
                          setState(() => _showMap = selection.first),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<String>(
                    tooltip: 'Filter dan urutkan',
                    onSelected: _selectMenuOption,
                    itemBuilder: (context) => const [
                      PopupMenuItem<String>(
                        enabled: false,
                        child: Text('FILTER STATUS'),
                      ),
                      PopupMenuItem(
                        value: 'status:Semua status',
                        child: Text('Semua status'),
                      ),
                      PopupMenuItem(
                        value: 'status:Dilaporkan',
                        child: Text('Dilaporkan'),
                      ),
                      PopupMenuItem(
                        value: 'status:Diproses',
                        child: Text('Diproses'),
                      ),
                      PopupMenuItem(
                        value: 'status:Selesai',
                        child: Text('Selesai'),
                      ),
                      PopupMenuItem(
                        value: 'status:Tidak Dapat Diselesaikan',
                        child: Text('Tidak Dapat Diselesaikan'),
                      ),
                      PopupMenuDivider(),
                      PopupMenuItem<String>(
                        enabled: false,
                        child: Text('URUTKAN'),
                      ),
                      PopupMenuItem(
                        value: 'sort:Terbaru',
                        child: Text('Terbaru'),
                      ),
                      PopupMenuItem(
                        value: 'sort:Dukungan terbanyak',
                        child: Text('Dukungan terbanyak'),
                      ),
                      PopupMenuItem(
                        value: 'sort:Terdekat',
                        child: Text('Terdekat'),
                      ),
                    ],
                    child: Container(
                      height: 48,
                      width: 48,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: border),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.tune_rounded, color: ink),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(
          height: 42,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: _categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final item = _categories[index];
              return ChoiceChip(
                label: Text(item),
                selected: _category == item,
                onSelected: (_) => setState(() => _category = item),
                showCheckmark: false,
                selectedColor: teal.withValues(alpha: 0.12),
                labelStyle: TextStyle(
                  color: _category == item ? teal : muted,
                  fontWeight: _category == item
                      ? FontWeight.w700
                      : FontWeight.w500,
                  fontSize: 12,
                ),
                side: BorderSide(color: _category == item ? teal : border),
                backgroundColor: Colors.white,
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: AnimatedBuilder(
            animation: widget.store,
            builder: (context, _) {
              final reports = _filteredReports();
              if (_showMap) {
                return _ReportsMap(
                  reports: reports,
                  onReportTap: (report) => _openReport(context, report),
                );
              }
              return RefreshIndicator(
                onRefresh: () async =>
                    Future<void>.delayed(const Duration(milliseconds: 350)),
                child: reports.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: const [
                          SizedBox(height: 100),
                          _EmptyState(
                            icon: Icons.search_off_rounded,
                            title: 'Belum ada laporan',
                            message:
                                'Coba ubah kata kunci atau kategori pencarian.',
                          ),
                        ],
                      )
                    : ListView.builder(
                        key: const PageStorageKey('report-feed'),
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: reports.length,
                        itemBuilder: (context, index) {
                          final report = reports[index];
                          return ReportCard(
                            report: report,
                            onTap: () => _openReport(context, report),
                            onVote: report.isMine
                                ? null
                                : () => widget.store.toggleUpvote(report.id),
                          );
                        },
                      ),
              );
            },
          ),
        ),
      ],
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
          report.address.toLowerCase().contains(query);
      return matchesCategory && matchesStatus && matchesQuery;
    }).toList();

    final origin = _userPosition == null
        ? null
        : LatLng(_userPosition!.latitude, _userPosition!.longitude);
    const distance = Distance();
    reports.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return switch (_sort) {
        'Dukungan terbanyak' => b.votes.compareTo(a.votes),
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

  Future<void> _selectMenuOption(String value) async {
    if (value.startsWith('status:')) {
      setState(() => _status = value.substring('status:'.length));
      return;
    }

    final sort = value.substring('sort:'.length);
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
        _showMessage('Lokasi tidak dapat diambil: $error');
        return;
      }
    }
    setState(() => _sort = sort);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  void _openReport(BuildContext context, CityReport report) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ReportDetailPage(store: widget.store, reportId: report.id),
      ),
    );
  }
}

class _ReportsMap extends StatelessWidget {
  const _ReportsMap({required this.reports, required this.onReportTap});

  final List<CityReport> reports;
  final ValueChanged<CityReport> onReportTap;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        FlutterMap(
          options: const MapOptions(
            initialCenter: LatLng(-6.9147, 107.6098),
            initialZoom: 14,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.mmp_project',
            ),
            MarkerLayer(
              markers: reports
                  .map(
                    (report) => Marker(
                      point: LatLng(report.latitude, report.longitude),
                      width: 44,
                      height: 44,
                      child: Semantics(
                        button: true,
                        label: 'Buka laporan ${report.title}',
                        child: GestureDetector(
                          onTap: () => onReportTap(report),
                          child: const Icon(
                            Icons.location_on,
                            color: teal,
                            size: 38,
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
        if (reports.isEmpty)
          const Center(
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text('Tidak ada laporan pada filter ini.'),
              ),
            ),
          ),
      ],
    );
  }
}

class _MyReportsTab extends StatefulWidget {
  const _MyReportsTab({required this.store});

  final CitizenStore store;

  @override
  State<_MyReportsTab> createState() => _MyReportsTabState();
}

class _MyReportsTabState extends State<_MyReportsTab> {
  String _filter = 'Semua';

  @override
  Widget build(BuildContext context) {
    const filters = [
      'Semua',
      'Dilaporkan',
      'Diproses',
      'Selesai',
      'Tidak Dapat Diselesaikan',
    ];
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        var reports = widget.store.myReports;
        if (_filter != 'Semua') {
          reports = reports
              .where((report) => report.status.label == _filter)
              .toList();
        }
        return Column(
          children: [
            SizedBox(
              height: 58,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                scrollDirection: Axis.horizontal,
                itemCount: filters.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final filter = filters[index];
                  return ChoiceChip(
                    label: Text(filter),
                    selected: _filter == filter,
                    onSelected: (_) => setState(() => _filter = filter),
                    showCheckmark: false,
                  );
                },
              ),
            ),
            Expanded(
              child: reports.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(24, 72, 24, 24),
                      children: [
                        _EmptyState(
                          icon: Icons.assignment_outlined,
                          title: _filter == 'Semua'
                              ? 'Belum ada laporan'
                              : 'Tidak ada laporan ${_filter.toLowerCase()}',
                          message: 'Laporan yang kamu buat akan muncul di halaman ini.',
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: reports.length,
                      itemBuilder: (context, index) {
                        final report = reports[index];
                        return ReportCard(
                          report: report,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ReportDetailPage(
                                store: widget.store,
                                reportId: report.id,
                              ),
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
  }
}

class _ProfileTab extends StatefulWidget {
  const _ProfileTab({
    required this.user,
    required this.store,
    required this.onLogout,
  });

  final AppUser user;
  final CitizenStore store;
  final VoidCallback onLogout;

  @override
  State<_ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<_ProfileTab> {
  bool _shakeToReport = false;
  bool _anonymousByDefault = false;

  Future<void> _confirmLogout() async {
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
      widget.onLogout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: const Color(0xFFD8F1EB),
                  child: Text(
                    user.initials,
                    style: const TextStyle(
                      color: teal,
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
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: teal.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          user.role.label,
                          style: const TextStyle(
                            color: teal,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.verified_user_outlined, color: teal),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ListenableBuilder(
          listenable: widget.store,
          builder: (context, _) => Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: _ProfileStat(
                      label: 'Poin',
                      value: '${user.points}',
                      icon: Icons.stars_rounded,
                    ),
                  ),
                  Container(width: 1, height: 44, color: border),
                  Expanded(
                    child: _ProfileStat(
                      label: 'Laporan',
                      value: '${widget.store.myReports.length}',
                      icon: Icons.assignment_turned_in_outlined,
                    ),
                  ),
                  Container(width: 1, height: 44, color: border),
                  Expanded(
                    child: _ProfileStat(
                      label: 'Lencana',
                      value: '${user.badgesCount}',
                      icon: Icons.workspace_premium_outlined,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        const _SectionTitle('Preferensi'),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                value: _anonymousByDefault,
                onChanged: (value) =>
                    setState(() => _anonymousByDefault = value),
                secondary: const Icon(Icons.visibility_off_outlined),
                title: const Text('Laporan anonim'),
                subtitle: const Text('Sembunyikan nama di laporan baru'),
              ),
              const Divider(height: 1, indent: 56),
              SwitchListTile(
                value: _shakeToReport,
                onChanged: (value) => setState(() => _shakeToReport = value),
                secondary: const Icon(Icons.vibration_rounded),
                title: const Text('Guncang untuk melapor'),
                subtitle: const Text('Buka form laporan dengan mengguncang HP'),
              ),
              const Divider(height: 1, indent: 56),
              ListTile(
                leading: const Icon(Icons.language_rounded),
                title: const Text('Bahasa'),
                trailing: const Text(
                  'Indonesia',
                  style: TextStyle(color: muted),
                ),
                onTap: () => _showInfo(
                  context,
                  'Bahasa',
                  'Bahasa Inggris dapat ditambahkan pada tahap berikutnya.',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _SectionTitle('Akun'),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded),
                title: const Text('Hapus cache dan riwayat'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _showInfo(
                  context,
                  'Penyimpanan lokal',
                  'Penyimpanan akun dan cache akan tersedia setelah '
                      'backend dihubungkan.',
                ),
              ),
              const Divider(height: 1, indent: 56),
              ListTile(
                key: const ValueKey('citizen-logout-button'),
                leading: const Icon(
                  Icons.logout_rounded,
                  color: Color(0xFFB91C1C),
                ),
                title: const Text(
                  'Keluar',
                  style: TextStyle(
                    color: Color(0xFFB91C1C),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _confirmLogout,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Center(
          child: Text(
            'KotaKu Lapor · Mode demo',
            style: TextStyle(color: muted, fontSize: 12),
          ),
        ),
      ],
    );
  }
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, size: 20, color: teal),
        const SizedBox(height: 5),
        Text(
          value,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        Text(label, style: const TextStyle(fontSize: 11, color: muted)),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: teal, size: 40),
        const SizedBox(height: 10),
        Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, color: ink),
        ),
        const SizedBox(height: 5),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: muted, height: 1.4),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 2),
      child: Text(
        title,
        style: const TextStyle(
          color: ink,
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _NotificationsPage extends StatelessWidget {
  const _NotificationsPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifikasi')),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.notifications_none_rounded, size: 44, color: teal),
              SizedBox(height: 12),
              Text(
                'Belum ada notifikasi',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 5),
              Text(
                'Pembaruan laporan akan tampil di sini setelah notifikasi '
                'backend diaktifkan.',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _showInfo(BuildContext context, String title, String message) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Mengerti'),
        ),
      ],
    ),
  );
}
