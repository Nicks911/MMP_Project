import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../models/app_user.dart';
import '../models/city_report.dart';
import '../state/auth_store.dart';
import '../state/citizen_store.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/offline_banner.dart';
import '../widgets/report_card.dart';
import 'create_report_page.dart';
import 'report_detail_page.dart';

/// Dedicated "Laporanku" page matching `design.md` Section 6.2 #10:
/// - TabBar 4 tabs: Dilaporkan, Diproses, Selesai, Draft
/// - Displays own reports with offline indicator ('Menunggu sinkron') and retry button
/// - Draft tab shows saved drafts; tapping resumes editing in CreateReportPage
class MyReportsPage extends StatefulWidget {
  const MyReportsPage({
    super.key,
    required this.store,
    this.currentUser,
    this.authStore,
  });

  final CitizenStore store;
  final AppUser? currentUser;
  final AuthStore? authStore;

  @override
  State<MyReportsPage> createState() => _MyReportsPageState();
}

class _MyReportsPageState extends State<MyReportsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  static const _tabs = ['Semua', 'Dilaporkan', 'Diproses', 'Selesai', 'Draft'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);

    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final store = widget.store;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Laporanku'),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(48),
              child: Container(
                color: c.surface,
                width: double.infinity,
                child: TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  indicatorColor: c.primary,
                  indicatorWeight: 3,
                  labelColor: c.primary,
                  unselectedLabelColor: c.textMuted,
                  labelStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  tabs: _tabs.map((tab) => Tab(text: tab)).toList(),
                ),
              ),
            ),
          ),
          body: Column(
            children: [
              if (store.isOffline || store.pendingSyncCount > 0)
                OfflineBanner(
                  pendingSyncCount: store.pendingSyncCount,
                  onSync: store.syncOfflineReports,
                ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildReportList(store, null),
                    _buildReportList(store, ReportStatus.reported),
                    _buildReportList(store, ReportStatus.inProgress),
                    _buildCompletedList(store),
                    _buildDraftList(store),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildReportList(CitizenStore store, ReportStatus? status) {
    final reports = status == null
        ? store.myReports
        : store.myReports
              .where((report) => report.status == status)
              .toList();

    if (reports.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 48, 16, 24),
        children: [
          EmptyStateView(
            icon: status == ReportStatus.inProgress
                ? Icons.engineering_outlined
                : Icons.campaign_outlined,
            title: status == null
                ? 'Belum ada laporan'
                : 'Belum ada laporan ${status.label.toLowerCase()}',
            message: status == null
                ? 'Laporan yang Anda kirim akan muncul pada daftar ini.'
                : 'Laporan Anda yang berstatus ${status.label.toLowerCase()} akan tampil di sini.',
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: reports.length,
      itemBuilder: (context, index) {
        final report = reports[index];
        return ReportCard(
          report: report,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ReportDetailPage(
                store: store,
                reportId: report.id,
                currentUser: widget.currentUser,
                availableOfficers: widget.authStore?.activeOfficers ?? const [],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCompletedList(CitizenStore store) {
    final reports = store.myReports
        .where(
          (report) =>
              report.status == ReportStatus.done ||
              report.status == ReportStatus.cannotResolve,
        )
        .toList();

    if (reports.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 48, 16, 24),
        children: const [
          EmptyStateView(
            icon: Icons.check_circle_outline_rounded,
            title: 'Belum ada laporan selesai',
            message:
                'Laporan yang telah selesai ditangani akan tampil di sini.',
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: reports.length,
      itemBuilder: (context, index) {
        final report = reports[index];
        return ReportCard(
          report: report,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ReportDetailPage(
                store: store,
                reportId: report.id,
                currentUser: widget.currentUser,
                availableOfficers: widget.authStore?.activeOfficers ?? const [],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDraftList(CitizenStore store) {
    final draft = store.currentDraft;
    final c = KotaKuColors.of(context);

    if (draft == null || draft.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 48, 16, 24),
        children: const [
          EmptyStateView(
            icon: Icons.edit_note_rounded,
            title: 'Belum ada draft laporan',
            message:
                'Draf laporan yang tersimpan otomatis saat pengisian akan tampil di sini.',
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: c.surfaceSubtle,
                        borderRadius: BorderRadius.circular(
                          KotaKuLayout.radiusChip,
                        ),
                      ),
                      child: Text(
                        'Draft Tersimpan',
                        style: TextStyle(
                          color: c.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Hapus draft',
                      onPressed: store.clearDraft,
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: c.danger,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  draft.title.isNotEmpty ? draft.title : '(Tanpa Judul)',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  draft.address.isNotEmpty
                      ? draft.address
                      : 'Lokasi belum ditentukan',
                  style: TextStyle(color: c.textMuted, fontSize: 13),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => CreateReportPage(store: store),
                          ),
                        ),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Lanjutkan Pengisian'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
