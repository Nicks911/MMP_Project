import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../app/design_tokens.dart';
import '../config/env_config.dart';
import '../models/app_user.dart';
import '../models/city_report.dart';
import '../state/citizen_store.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/kotaku_bottom_nav_bar.dart';
import '../widgets/report_card.dart';
import '../widgets/report_status_style.dart';
import 'create_report_page.dart';
import 'report_detail_page.dart';

class CitizenShell extends StatefulWidget {
  const CitizenShell({
    super.key,
    required this.store,
    required this.user,
    required this.onLogout,
    this.themeMode = ThemeMode.system,
    this.onThemeModeChanged,
  });

  final CitizenStore store;
  final AppUser user;
  final VoidCallback onLogout;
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

  void _openCreateReport() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CreateReportPage(store: widget.store),
      ),
    );
  }

  void _openReport(CityReport report) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ReportDetailPage(store: widget.store, reportId: report.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const titles = ['KotaKu Lapor', 'Peta Situasi', 'Asisten Kota', 'Profil'];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: KotaKuLayout.screenPaddingX,
        title: Text(titles[_tab]),
        actions: [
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
          _HomeTab(store: widget.store, onOpenReport: _openReport),
          _visitedTabs.contains(1)
              ? _CitizenMapTab(
                  store: widget.store,
                  onReportTap: _openReport,
                )
              : const SizedBox.shrink(),
          const _AssistantTab(),
          _ProfileTab(
            user: widget.user,
            store: widget.store,
            themeMode: widget.themeMode,
            onThemeModeChanged: widget.onThemeModeChanged,
            onLogout: widget.onLogout,
          ),
        ],
      ),
      bottomNavigationBar: KotaKuBottomNavBar(
        leftItems: const [
          KotaKuNavItem(
            key: ValueKey('citizen-nav-home'),
            icon: Icons.home_outlined,
            label: 'Beranda',
          ),
          KotaKuNavItem(
            key: ValueKey('citizen-nav-map'),
            icon: Icons.map_outlined,
            label: 'Peta',
          ),
        ],
        rightItems: const [
          KotaKuNavItem(
            key: ValueKey('citizen-nav-assistant'),
            icon: Icons.smart_toy_outlined,
            label: 'Asisten',
          ),
          KotaKuNavItem(
            key: ValueKey('citizen-nav-profile'),
            icon: Icons.person_outline_rounded,
            label: 'Profil',
          ),
        ],
        selectedSideIndex: _tab,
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
  }
}

class _HomeTab extends StatefulWidget {
  const _HomeTab({required this.store, required this.onOpenReport});

  final CitizenStore store;
  final ValueChanged<CityReport> onOpenReport;

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  final _searchController = TextEditingController();
  String _category = 'Semua';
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

  bool get _hasActiveMenuFilter =>
      _status != 'Semua status' || _sort != 'Terbaru';

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Column(
      children: [
        Container(
          color: c.surface,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Cari laporan atau jalan...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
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
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                tooltip: 'Filter status dan urutan',
                onSelected: _selectMenuOption,
                itemBuilder: (context) => [
                  PopupMenuItem<String>(
                    enabled: false,
                    child: Text(
                      'FILTER STATUS',
                      style: TextStyle(
                        color: c.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'status:Semua status',
                    child: Text('Semua status'),
                  ),
                  const PopupMenuItem(
                    value: 'status:Dilaporkan',
                    child: Text('Dilaporkan'),
                  ),
                  const PopupMenuItem(
                    value: 'status:Diproses',
                    child: Text('Diproses'),
                  ),
                  const PopupMenuItem(
                    value: 'status:Selesai',
                    child: Text('Selesai'),
                  ),
                  const PopupMenuItem(
                    value: 'status:Tidak Dapat Diselesaikan',
                    child: Text('Tidak Dapat Diselesaikan'),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem<String>(
                    enabled: false,
                    child: Text(
                      'URUTKAN',
                      style: TextStyle(
                        color: c.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'sort:Terbaru',
                    child: Text('Terbaru'),
                  ),
                  const PopupMenuItem(
                    value: 'sort:Dukungan terbanyak',
                    child: Text('Dukungan terbanyak'),
                  ),
                  const PopupMenuItem(
                    value: 'sort:Terdekat',
                    child: Text('Terdekat'),
                  ),
                ],
                child: Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: _hasActiveMenuFilter ? c.primarySoft : c.surface,
                    border: Border.all(
                      color: _hasActiveMenuFilter ? c.primary : c.border,
                    ),
                    borderRadius: BorderRadius.circular(
                      KotaKuLayout.radiusButton,
                    ),
                  ),
                  child: Icon(
                    Icons.tune_rounded,
                    color: _hasActiveMenuFilter ? c.primary : c.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(bottom: BorderSide(color: c.border, width: 1)),
          ),
          height: 50,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            scrollDirection: Axis.horizontal,
            itemCount: _categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final item = _categories[index];
              final selected = _category == item;
              return ChoiceChip(
                label: Text(item),
                selected: selected,
                onSelected: (_) => setState(() => _category = item),
                showCheckmark: false,
                selectedColor: c.primarySoft,
                backgroundColor: c.surfaceSubtle,
                side: BorderSide(
                  color: selected ? c.primary : Colors.transparent,
                ),
                labelStyle: TextStyle(
                  color: selected ? c.primary : c.textSecondary,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  fontSize: 12,
                ),
              );
            },
          ),
        ),
        if (_hasActiveMenuFilter)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (_status != 'Semua status')
                  InputChip(
                    label: Text('Status: $_status'),
                    onDeleted: () => setState(() => _status = 'Semua status'),
                  ),
                if (_sort != 'Terbaru')
                  InputChip(
                    label: Text('Urut: $_sort'),
                    onDeleted: () => setState(() => _sort = 'Terbaru'),
                  ),
              ],
            ),
          ),
        Expanded(
          child: AnimatedBuilder(
            animation: widget.store,
            builder: (context, _) {
              final reports = _filteredReports();
              return RefreshIndicator(
                color: c.primary,
                onRefresh: () async =>
                    Future<void>.delayed(const Duration(milliseconds: 350)),
                child: reports.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          const SizedBox(height: 64),
                          EmptyStateView(
                            icon: Icons.search_off_rounded,
                            title: 'Tidak ada laporan ditemukan',
                            message:
                                'Ubah kata kunci, kategori, atau filter status.',
                            actionLabel: 'Reset Filter',
                            onAction: () => setState(() {
                              _searchController.clear();
                              _category = 'Semua';
                              _status = 'Semua status';
                              _sort = 'Terbaru';
                            }),
                          ),
                        ],
                      )
                    : ListView.builder(
                        key: const PageStorageKey('report-feed'),
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: reports.length,
                        itemBuilder: (context, index) {
                          final report = reports[index];
                          return ReportCard(
                            report: report,
                            onTap: () => widget.onOpenReport(report),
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
      SnackBar(content: Text(message)),
    );
  }
}

class _CitizenMapTab extends StatelessWidget {
  const _CitizenMapTab({required this.store, required this.onReportTap});

  final CitizenStore store;
  final ValueChanged<CityReport> onReportTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final reports = store.reports;
        return Stack(
          children: [
            RepaintBoundary(
              child: FlutterMap(
                options: const MapOptions(
                  initialCenter: LatLng(-6.9147, 107.6098),
                  initialZoom: 14,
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
                                onTap: () => onReportTap(report),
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
                                          reportCategoryIcon(report.category),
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
            if (reports.isEmpty)
              const Center(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('Belum ada laporan di peta.'),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AssistantTab extends StatelessWidget {
  const _AssistantTab();

  static const _quickPrompts = [
    'Cara melaporkan lampu jalan mati',
    'Kategori masalah yang tersedia',
    'Alur penanganan laporan',
  ];

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
        const EmptyStateView(
          icon: Icons.smart_toy_outlined,
          title: 'Asisten Kota belum terhubung',
          message:
              'Tanya jawab otomatis dan bantuan pelaporan akan aktif setelah '
              'layanan AI dihubungkan.',
        ),
        const SizedBox(height: 12),
        Text(
          'Topik Bantuan',
          style: TextStyle(
            color: c.textSecondary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _quickPrompts
              .map(
                (prompt) => ActionChip(
                  label: Text(prompt),
                  onPressed: () => _showInfo(
                    context,
                    'Asisten Kota',
                    'Layanan AI untuk "$prompt" akan tersedia setelah backend '
                        'dihubungkan.',
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _MyReportsPage extends StatefulWidget {
  const _MyReportsPage({required this.store});

  final CitizenStore store;

  @override
  State<_MyReportsPage> createState() => _MyReportsPageState();
}

class _MyReportsPageState extends State<_MyReportsPage> {
  String _filter = 'Semua';

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    const filters = [
      'Semua',
      'Dilaporkan',
      'Diproses',
      'Selesai',
      'Tidak Dapat Diselesaikan',
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Laporanku')),
      body: AnimatedBuilder(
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
              Container(
                height: 54,
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border(bottom: BorderSide(color: c.border, width: 1)),
                ),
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
                    final selected = _filter == filter;
                    return ChoiceChip(
                      label: Text(filter),
                      selected: selected,
                      onSelected: (_) => setState(() => _filter = filter),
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
              Expanded(
                child: reports.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.fromLTRB(16, 48, 16, 24),
                        children: [
                          EmptyStateView(
                            icon: Icons.assignment_outlined,
                            title: _filter == 'Semua'
                                ? 'Belum ada laporan'
                                : 'Tidak ada laporan ${_filter.toLowerCase()}',
                            message:
                                'Laporan yang Anda kirim akan muncul pada daftar ini.',
                          ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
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
      ),
    );
  }
}

class _ProfileTab extends StatefulWidget {
  const _ProfileTab({
    required this.user,
    required this.store,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.onLogout,
  });

  final AppUser user;
  final CitizenStore store;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode>? onThemeModeChanged;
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: c.primarySoft,
                  child: Text(
                    user.initials,
                    style: TextStyle(
                      color: c.primary,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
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
                Icon(Icons.verified_user_outlined, color: c.primary, size: 22),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        ListenableBuilder(
          listenable: widget.store,
          builder: (context, _) => Column(
            children: [
              Card(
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
                          value: '${widget.store.myReports.length}',
                        ),
                      ),
                      Container(width: 1, height: 36, color: c.border),
                      Expanded(
                        child: _ProfileStat(
                          label: 'Poin',
                          value: '${user.points}',
                        ),
                      ),
                      Container(width: 1, height: 36, color: c.border),
                      Expanded(
                        child: _ProfileStat(
                          label: 'Lencana',
                          value: '${user.badgesCount}',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  key: const ValueKey('citizen-my-reports-button'),
                  leading: Icon(Icons.assignment_outlined, color: c.primary),
                  title: const Text('Laporanku'),
                  subtitle: Text(
                    '${widget.store.myReports.length} laporan yang Anda kirim',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => _MyReportsPage(store: widget.store),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: KotaKuLayout.sectionGap),
        const _SectionTitle('Tampilan & Preferensi'),
        Card(
          child: Column(
            children: [
              if (widget.onThemeModeChanged != null) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tema Aplikasi',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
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
                          selected: {widget.themeMode},
                          showSelectedIcon: false,
                          onSelectionChanged: (selection) =>
                              widget.onThemeModeChanged!(selection.first),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
              ],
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
                title: const Text('Guncang HP untuk lapor cepat'),
                subtitle: const Text('Buka form laporan saat perangkat diguncang'),
              ),
              const Divider(height: 1, indent: 56),
              ListTile(
                leading: const Icon(Icons.language_rounded),
                title: const Text('Bahasa'),
                trailing: Text(
                  'Indonesia',
                  style: TextStyle(color: c.textMuted, fontSize: 13),
                ),
                onTap: () => _showInfo(
                  context,
                  'Bahasa',
                  'Pilihan bahasa Inggris akan ditambahkan pada tahap berikutnya.',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: KotaKuLayout.sectionGap),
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
                  'Pengelolaan cache lokal tersedia setelah backend dihubungkan.',
                ),
              ),
              const Divider(height: 1, indent: 56),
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
                trailing: Icon(Icons.chevron_right_rounded, color: c.danger),
                onTap: _confirmLogout,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Center(
          child: Text(
            'KotaKu Lapor · Data Peta © OpenStreetMap',
            style: TextStyle(color: c.textMuted, fontSize: 12),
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
          style: TextStyle(fontSize: 12, color: c.textMuted),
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

class _NotificationsPage extends StatelessWidget {
  const _NotificationsPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifikasi')),
      body: const EmptyStateView(
        icon: Icons.notifications_none_rounded,
        title: 'Belum ada notifikasi',
        message:
            'Pembaruan status laporan dan diskusi akan tampil di sini.',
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
          child: const Text('Tutup'),
        ),
      ],
    ),
  );
}
