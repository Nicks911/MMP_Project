import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../app/design_tokens.dart';
import '../config/env_config.dart';
import '../models/app_user.dart';
import '../models/city_report.dart';
import '../state/auth_store.dart';
import '../state/citizen_store.dart';
import '../widgets/report_status_style.dart';
import 'report_detail_page.dart';

/// Peta Situasi for Operator: OSM map with status-colored markers, a status
/// filter, recenter and "my location" controls, and a marker summary sheet
/// leading to the report detail.
class OperatorMapTab extends StatefulWidget {
  const OperatorMapTab({
    super.key,
    required this.store,
    this.currentUser,
    this.authStore,
  });

  final CitizenStore store;
  final AppUser? currentUser;
  final AuthStore? authStore;

  @override
  State<OperatorMapTab> createState() => _OperatorMapTabState();
}

class _OperatorMapTabState extends State<OperatorMapTab> {
  static const _defaultCenter = LatLng(-6.9147, 107.6098);
  static const _defaultZoom = 14.0;

  final _mapController = MapController();
  ReportStatus? _statusFilter;
  LatLng? _userLocation;
  bool _locating = false;

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  List<CityReport> _visibleReports() {
    final reports = widget.store.reports.where(
      (report) => _statusFilter == null || report.status == _statusFilter,
    );
    // Pinned reports are drawn last so they stay on top of overlapping markers.
    return reports.toList()
      ..sort((a, b) => (a.isPinned ? 1 : 0).compareTo(b.isPinned ? 1 : 0));
  }

  void _fitToReports(List<CityReport> reports) {
    final points = [
      for (final report in reports) LatLng(report.latitude, report.longitude),
    ];
    if (points.isEmpty) {
      _mapController.move(_defaultCenter, _defaultZoom);
      return;
    }
    if (points.length == 1) {
      _mapController.move(points.first, 16);
      return;
    }
    _mapController.fitCamera(
      CameraFit.coordinates(
        coordinates: points,
        padding: const EdgeInsets.fromLTRB(48, 120, 48, 140),
        maxZoom: 16,
      ),
    );
  }

  Future<void> _goToMyLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _showMessage('Aktifkan layanan lokasi untuk melihat posisi Anda.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showMessage('Izin lokasi ditolak.');
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;
      final location = LatLng(position.latitude, position.longitude);
      setState(() => _userLocation = location);
      _mapController.move(location, 16);
    } catch (error) {
      _showMessage('Lokasi tidak dapat diambil: $error');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _openDetail(CityReport report) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReportDetailPage(
          store: widget.store,
          reportId: report.id,
          currentUser: widget.currentUser,
          availableOfficers: widget.authStore?.activeOfficers ?? const [],
        ),
      ),
    );
  }

  void _showReportSheet(CityReport report) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => _ReportSummarySheet(
        report: report,
        onOpenDetail: () {
          Navigator.pop(sheetContext);
          _openDetail(report);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final reports = _visibleReports();
        final counts = <ReportStatus, int>{};
        for (final report in widget.store.reports) {
          counts[report.status] = (counts[report.status] ?? 0) + 1;
        }
        return Stack(
          children: [
            RepaintBoundary(
              child: FlutterMap(
                mapController: _mapController,
                options: const MapOptions(
                  initialCenter: _defaultCenter,
                  initialZoom: _defaultZoom,
                  minZoom: 5,
                  maxZoom: 19,
                ),
                children: [
                  TileLayer(
                    urlTemplate: EnvConfig.osmTileUrl,
                    userAgentPackageName: 'com.example.mmp_project',
                    maxZoom: 19,
                    maxNativeZoom: 19,
                    panBuffer: 0,
                    keepBuffer: 2,
                  ),
                  if (_userLocation != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _userLocation!,
                          width: 22,
                          height: 22,
                          child: const _UserLocationDot(),
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      for (final report in reports)
                        Marker(
                          key: ValueKey('operator-map-marker-${report.id}'),
                          point: LatLng(report.latitude, report.longitude),
                          width: 48,
                          height: 52,
                          alignment: Alignment.topCenter,
                          child: _StatusMarker(
                            report: report,
                            onTap: () => _showReportSheet(report),
                          ),
                        ),
                    ],
                  ),
                  RichAttributionWidget(
                    alignment: AttributionAlignment.bottomLeft,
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
            Positioned(
              top: 12,
              left: 12,
              right: 12,
              child: _StatusFilterBar(
                selected: _statusFilter,
                counts: counts,
                total: widget.store.reports.length,
                onSelected: (status) => setState(() => _statusFilter = status),
              ),
            ),
            Positioned(
              right: 12,
              bottom: 24,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _MapActionButton(
                    tooltip: 'Tampilkan semua laporan',
                    icon: Icons.fit_screen_rounded,
                    onPressed: () => _fitToReports(reports),
                  ),
                  const SizedBox(height: 10),
                  _MapActionButton(
                    tooltip: 'Lokasi saya',
                    icon: Icons.my_location_rounded,
                    loading: _locating,
                    onPressed: _goToMyLocation,
                  ),
                ],
              ),
            ),
            Positioned(
              left: 12,
              bottom: 40,
              child: _MapCountBadge(count: reports.length),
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
      },
    );
  }
}

class _StatusFilterBar extends StatelessWidget {
  const _StatusFilterBar({
    required this.selected,
    required this.counts,
    required this.total,
    required this.onSelected,
  });

  final ReportStatus? selected;
  final Map<ReportStatus, int> counts;
  final int total;
  final ValueChanged<ReportStatus?> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final brightness = Theme.of(context).brightness;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
        border: Border.all(color: c.border, width: 1),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          children: [
            _FilterChip(
              label: 'Semua ($total)',
              fg: c.primary,
              bg: c.primarySoft,
              icon: Icons.layers_outlined,
              selected: selected == null,
              onTap: () => onSelected(null),
            ),
            for (final status in ReportStatus.values) ...[
              const SizedBox(width: 6),
              _FilterChip(
                label: '${status.label} (${counts[status] ?? 0})',
                fg: status.foregroundColor(brightness),
                bg: status.backgroundColor(brightness),
                icon: status.icon,
                selected: selected == status,
                onTap: () => onSelected(status),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.fg,
    required this.bg,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color fg;
  final Color bg;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? bg : c.surfaceSubtle,
            borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
            border: Border.all(
              color: selected ? fg.withValues(alpha: 0.6) : c.border,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: selected ? fg : c.textMuted),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: selected ? fg : c.textPrimary,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusMarker extends StatelessWidget {
  const _StatusMarker({required this.report, required this.onTap});

  final CityReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final color = report.status.color;
    return Semantics(
      button: true,
      label: 'Laporan ${report.title}, status ${report.status.label}',
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Icon(Icons.location_on_rounded, color: color, size: 46),
            Positioned(
              top: 8,
              child: Container(
                width: 20,
                height: 20,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  reportCategoryIcon(report.category),
                  size: 13,
                  color: color,
                ),
              ),
            ),
            if (report.isPinned)
              Positioned(
                top: -2,
                right: 2,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: c.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.push_pin_rounded,
                    size: 10,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _UserLocationDot extends StatelessWidget {
  const _UserLocationDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF075985),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
      ),
    );
  }
}

class _MapActionButton extends StatelessWidget {
  const _MapActionButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.loading = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: c.surface,
        shape: BoxShape.circle,
        border: Border.all(color: c.border, width: 1),
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: loading ? null : onPressed,
        icon: loading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: c.primary,
                ),
              )
            : Icon(icon, color: c.textPrimary),
      ),
    );
  }
}

class _MapCountBadge extends StatelessWidget {
  const _MapCountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
        border: Border.all(color: c.border, width: 1),
      ),
      child: Text(
        '$count laporan di peta',
        style: TextStyle(
          color: c.textPrimary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _ReportSummarySheet extends StatelessWidget {
  const _ReportSummarySheet({required this.report, required this.onOpenDetail});

  final CityReport report;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                StatusBadge(status: report.status),
                CategoryBadge(category: report.category),
                if (report.isPinned) const PinnedBadge(),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              report.title,
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.place_outlined, size: 16, color: c.textMuted),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    report.address,
                    style: TextStyle(color: c.textSecondary, fontSize: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              report.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 14,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                _SheetMeta(
                  icon: Icons.priority_high_rounded,
                  label: 'Keparahan ${report.severity}/5',
                ),
                _SheetMeta(
                  icon: Icons.thumb_up_alt_outlined,
                  label: '${report.votes} dukungan',
                ),
                _SheetMeta(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: '${report.effectiveCommentsCount} komentar',
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('operator-map-open-detail'),
                onPressed: onOpenDetail,
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Lihat Detail'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetMeta extends StatelessWidget {
  const _SheetMeta({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: c.textMuted),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(color: c.textMuted, fontSize: 12)),
      ],
    );
  }
}
