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
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 840;
                  final tabBar = TabBar(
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
                  );

                  return Container(
                    color: c.surface,
                    width: double.infinity,
                    child: isWide
                        ? Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Align(
                              alignment: Alignment.center,
                              heightFactor: 1.0,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1040,
                                ),
                                child: SizedBox(
                                  width: double.infinity,
                                  child: tabBar,
                                ),
                              ),
                            ),
                          )
                        : tabBar,
                  );
                },
              ),
            ),
          ),
          body: Column(
            children: [
              if (store.isOffline || store.pendingSyncCount > 0)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final banner = OfflineBanner(
                      pendingSyncCount: store.pendingSyncCount,
                      onSync: store.syncOfflineReports,
                    );
                    if (constraints.maxWidth < 840) return banner;
                    return ColoredBox(
                      color: c.warningBg,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Center(
                          heightFactor: 1.0,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1040),
                            child: banner,
                          ),
                        ),
                      ),
                    );
                  },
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

    return _buildReportsCollection(
      store,
      reports: reports,
      emptyIcon: status == ReportStatus.inProgress
          ? Icons.engineering_outlined
          : Icons.campaign_outlined,
      emptyTitle: status == null
          ? 'Belum ada laporan'
          : 'Belum ada laporan ${status.label.toLowerCase()}',
      emptyMessage: status == null
          ? 'Laporan yang Anda kirim akan muncul pada daftar ini.'
          : 'Laporan Anda yang berstatus ${status.label.toLowerCase()} akan tampil di sini.',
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

    return _buildReportsCollection(
      store,
      reports: reports,
      emptyIcon: Icons.check_circle_outline_rounded,
      emptyTitle: 'Belum ada laporan selesai',
      emptyMessage: 'Laporan yang telah selesai ditangani akan tampil di sini.',
    );
  }

  Widget _buildReportsCollection(
    CitizenStore store, {
    required List<CityReport> reports,
    required IconData emptyIcon,
    required String emptyTitle,
    required String emptyMessage,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isCenteredWidth = width >= 840;
        final isTwoColumn = width >= 900;
        final horizontalPad = isCenteredWidth ? 24.0 : 16.0;

        if (reports.isEmpty) {
          return ListView(
            padding: EdgeInsets.fromLTRB(horizontalPad, 48, horizontalPad, 24),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isCenteredWidth ? 1040 : double.infinity,
                  ),
                  child: EmptyStateView(
                    icon: emptyIcon,
                    title: emptyTitle,
                    message: emptyMessage,
                  ),
                ),
              ),
            ],
          );
        }

        if (isTwoColumn) {
          final rowCount = (reports.length + 1) ~/ 2;
          return ListView.builder(
            padding: EdgeInsets.fromLTRB(horizontalPad, 16, horizontalPad, 24),
            itemCount: rowCount,
            itemBuilder: (context, rowIndex) {
              final leftIndex = rowIndex * 2;
              final rightIndex = leftIndex + 1;
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1040),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _buildReportCard(store, reports[leftIndex]),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: rightIndex < reports.length
                            ? _buildReportCard(store, reports[rightIndex])
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        }

        return ListView.builder(
          padding: EdgeInsets.fromLTRB(
            horizontalPad,
            isCenteredWidth ? 16 : 12,
            horizontalPad,
            24,
          ),
          itemCount: reports.length,
          itemBuilder: (context, index) {
            final card = _buildReportCard(store, reports[index]);
            if (!isCenteredWidth) return card;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1040),
                child: card,
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReportCard(CitizenStore store, CityReport report) {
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
  }

  Widget _buildDraftList(CitizenStore store) {
    final draft = store.currentDraft;
    final c = KotaKuColors.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCenteredWidth = constraints.maxWidth >= 840;
        final horizontalPad = isCenteredWidth ? 24.0 : 16.0;

        if (draft == null || draft.isEmpty) {
          return ListView(
            padding: EdgeInsets.fromLTRB(horizontalPad, 48, horizontalPad, 24),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isCenteredWidth ? 1040 : double.infinity,
                  ),
                  child: const EmptyStateView(
                    icon: Icons.edit_note_rounded,
                    title: 'Belum ada draft laporan',
                    message:
                        'Draf laporan yang tersimpan otomatis saat pengisian akan tampil di sini.',
                  ),
                ),
              ),
            ],
          );
        }

        final draftCard = Card(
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
        );

        return ListView(
          padding: EdgeInsets.fromLTRB(
            horizontalPad,
            isCenteredWidth ? 16 : 12,
            horizontalPad,
            24,
          ),
          children: [
            if (isCenteredWidth)
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1040),
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: draftCard,
                    ),
                  ),
                ),
              )
            else
              draftCard,
          ],
        );
      },
    );
  }
}
