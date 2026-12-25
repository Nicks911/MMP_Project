import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../app/design_tokens.dart';
import '../config/env_config.dart';
import '../services/reverse_geocoding_service.dart';
import '../state/citizen_store.dart';
import '../widgets/platform_image.dart';

/// Create Report form page matching `design.md` Section 6.2 #8:
/// - Linear step-by-step form layout (Step 0: Photo & Location, Step 1: Report Details)
/// - 16:9 Photo area + 1-click "Analisis dengan AI" multimodal simulation
/// - Interactive mini map (160 dp) + GPS accuracy & reverse-geocoded address autofill
/// - Kategori choices: Jalan, Sampah, Banjir & Drainase, Lampu Jalan, Fasilitas Umum, Pohon Tumbang
/// - Severity selector (1–5) + Voice input microphone icon button for description
/// - Duplicate report detection banner (< 100m)
/// - Automatic draft saving on exit
class CreateReportPage extends StatefulWidget {
  const CreateReportPage({
    super.key,
    required this.store,
    this.geocodingService,
    this.reverseGeocodeOverride,
    this.currentLocationOverride,
  });

  final CitizenStore store;
  final ReverseGeocodingService? geocodingService;
  final Future<String?> Function(double latitude, double longitude)?
      reverseGeocodeOverride;
  final Future<LatLng?> Function()? currentLocationOverride;

  @override
  State<CreateReportPage> createState() => _CreateReportPageState();
}

class _CreateReportPageState extends State<CreateReportPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _addressController = TextEditingController();
  final _mapController = MapController();
  final _picker = ImagePicker();
  late final ReverseGeocodingService _geocodingService;
  late final bool _ownsGeocodingService;

  XFile? _photo;
  LatLng? _location;
  String _category = 'Jalan';
  int _severity = 3;
  int _step = 0;
  bool _anonymous = false;
  bool _busy = false;
  bool _isLocating = false;
  bool _isResolvingAddress = false;
  bool _isAnalyzingAi = false;
  bool _submitted = false;
  String? _addressStatusMessage;
  int _geocodeRequestId = 0;
  Timer? _geocodeDebounceTimer;

  static const _categories = [
    'Jalan',
    'Sampah',
    'Banjir & Drainase',
    'Lampu Jalan',
    'Fasilitas Umum',
    'Pohon Tumbang',
  ];

  @override
  void initState() {
    super.initState();
    _ownsGeocodingService = widget.geocodingService == null;
    _geocodingService = widget.geocodingService ?? ReverseGeocodingService();

    // Load draft if available
    final draft = widget.store.currentDraft;
    if (draft != null && !draft.isEmpty) {
      _titleController.text = draft.title;
      _descriptionController.text = draft.description;
      _addressController.text = draft.address;
      _category = draft.category;
      _severity = draft.severity;
      _anonymous = draft.isAnonymous;
      if (draft.latitude != null && draft.longitude != null) {
        _location = LatLng(draft.latitude!, draft.longitude!);
      }
      if (draft.photoPath != null) {
        _photo = XFile(draft.photoPath!);
      }
    }

    if (_location != null && _addressController.text.trim().isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _location != null) {
          _autofillAddressFor(_location!, debounce: false);
        }
      });
    }
  }

  @override
  void dispose() {
    _geocodeDebounceTimer?.cancel();
    if (!_submitted) {
      _saveCurrentDraft();
    }
    if (_ownsGeocodingService) {
      _geocodingService.dispose();
    }
    _mapController.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _saveCurrentDraft() {
    if (_titleController.text.isNotEmpty ||
        _descriptionController.text.isNotEmpty ||
        _addressController.text.isNotEmpty ||
        _photo != null) {
      widget.store.saveDraft(
        ReportDraft(
          title: _titleController.text,
          description: _descriptionController.text,
          category: _category,
          address: _addressController.text,
          latitude: _location?.latitude,
          longitude: _location?.longitude,
          photoPath: _photo?.path,
          severity: _severity,
          isAnonymous: _anonymous,
        ),
        notify: false,
      );
    }
  }

  bool get _hasNearbyDuplicate {
    if (_location == null) return false;
    const distance = Distance();
    final point = _location!;
    for (final report in widget.store.reports) {
      if (report.category == _category) {
        final meters = distance.as(
          LengthUnit.Meter,
          point,
          LatLng(report.latitude, report.longitude),
        );
        if (meters < 100) return true;
      }
    }
    return false;
  }

  double _maxWidthForStep(double width) {
    if (_step == 0 && width >= 840) return 960;
    if (width >= 720) return 760;
    return double.infinity;
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Buat Laporan'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth = _maxWidthForStep(constraints.maxWidth);
              final horizontalPad = constraints.maxWidth >= 720 ? 24.0 : 16.0;
              final availableWidth =
                  (constraints.maxWidth - (horizontalPad * 2))
                      .clamp(0.0, maxWidth);
              final compactStepper =
                  availableWidth < 520 ||
                  MediaQuery.textScalerOf(context).scale(12) > 15;
              return Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  0,
                  horizontalPad,
                  12,
                ),
                child: Align(
                  alignment: Alignment.center,
                  heightFactor: 1.0,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            if (compactStepper) ...[
                              Flexible(
                                child: _StepLabel(
                                  index: 0,
                                  current: _step,
                                  title: 'Foto & Lokasi',
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: SizedBox(
                                  width: 16,
                                  child: Divider(color: c.border),
                                ),
                              ),
                              Flexible(
                                child: _StepLabel(
                                  index: 1,
                                  current: _step,
                                  title: 'Detail Laporan',
                                ),
                              ),
                            ] else ...[
                              _StepLabel(
                                index: 0,
                                current: _step,
                                title: 'Foto & Lokasi',
                              ),
                              Expanded(
                                child: Divider(
                                  indent: 8,
                                  endIndent: 8,
                                  color: c.border,
                                ),
                              ),
                              _StepLabel(
                                index: 1,
                                current: _step,
                                title: 'Detail Laporan',
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: _step == 0 ? 0.5 : 1.0,
                            minHeight: 4,
                            backgroundColor: c.surfaceSubtle,
                            color: c.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return _step == 0
                ? _buildPhotoAndLocation(constraints.maxWidth)
                : _buildDetails(constraints.maxWidth);
          },
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.border, width: 1)),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = _maxWidthForStep(constraints.maxWidth);
            final horizontalPad = constraints.maxWidth >= 720 ? 24.0 : 16.0;
            return SafeArea(
              minimum: EdgeInsets.fromLTRB(horizontalPad, 10, horizontalPad, 12),
              child: Align(
                alignment: Alignment.center,
                heightFactor: 1.0,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: Row(
                    children: [
                      if (_step == 1) ...[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _busy
                                ? null
                                : () => setState(() => _step = 0),
                            child: const Text('Kembali'),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        flex: _step == 0 ? 1 : 2,
                        child: FilledButton.icon(
                          onPressed: _busy
                              ? null
                              : (_step == 0 ? _continue : _submit),
                          icon: _busy
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: c.onPrimary,
                                  ),
                                )
                              : Icon(
                                  _step == 0
                                      ? Icons.arrow_forward_rounded
                                      : Icons.send_rounded,
                                ),
                          label: Text(_step == 0 ? 'Lanjut' : 'Kirim Laporan'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPhotoAndLocation(double width) {
    final c = KotaKuColors.of(context);
    final isWideTwoColumn = width >= 840;
    final isMedium = width >= 720;

    if (isWideTwoColumn) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: _buildPhotoSection(c),
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: _buildLocationSection(c, mapHeight: 210),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final horizontalPad = isMedium ? 24.0 : 16.0;
    Widget constrain(Widget child) {
      if (!isMedium) return child;
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: SizedBox(width: double.infinity, child: child),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(
        horizontalPad,
        isMedium ? 20 : 16,
        horizontalPad,
        24,
      ),
      children: [
        for (final item in _photoWidgets(c, constrainPreview: isMedium))
          constrain(item),
        const SizedBox(height: KotaKuLayout.sectionGap),
        for (final item in _locationWidgets(c, mapHeight: 170)) constrain(item),
      ],
    );
  }

  Widget _buildPhotoSection(KotaKuColors c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _photoWidgets(c),
    );
  }

  List<Widget> _photoWidgets(
    KotaKuColors c, {
    bool constrainPreview = false,
  }) {
    final preview = AspectRatio(
      aspectRatio: 16 / 9,
      child: Material(
        color: c.surfaceSubtle,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _choosePhoto,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
              border: Border.all(
                color: _photo == null ? c.border : c.primary,
                width: _photo == null ? 1 : 1.5,
              ),
            ),
            child: _photo == null
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_a_photo_outlined,
                        size: 32,
                        color: c.primary,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Pilih Kamera atau Galeri',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Maks. 1 MB setelah kompresi otomatis',
                        style: TextStyle(color: c.textMuted, fontSize: 12),
                      ),
                    ],
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      PlatformImage(
                        path: _photo!.path,
                        fit: BoxFit.cover,
                        cacheWidth: 1080,
                      ),
                      Positioned(
                        right: 8,
                        top: 8,
                        child: IconButton.filledTonal(
                          tooltip: 'Hapus foto',
                          onPressed: () => setState(() => _photo = null),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );

    return [
      const _FormHeading(
        title: 'Foto Bukti Lapangan',
        description: 'Ambil atau pilih foto kondisi masalah di lokasi.',
      ),
      const SizedBox(height: 12),
      if (constrainPreview)
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: preview,
          ),
        )
      else
        preview,
      if (_photo != null) ...[
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _isAnalyzingAi ? null : _runAiAnalysis,
          icon: _isAnalyzingAi
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: c.primary,
                  ),
                )
              : Icon(Icons.auto_awesome_rounded, color: c.primary, size: 18),
          label: Text(
            _isAnalyzingAi ? 'Menyusun Draf...' : 'Bantu Isi Draf',
            style: TextStyle(color: c.primary),
          ),
        ),
      ],
    ];
  }

  Widget _buildLocationSection(
    KotaKuColors c, {
    required double mapHeight,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _locationWidgets(c, mapHeight: mapHeight),
    );
  }

  List<Widget> _locationWidgets(
    KotaKuColors c, {
    required double mapHeight,
  }) {
    return [
      Row(
        children: [
          const Expanded(
            child: _FormHeading(
              title: 'Lokasi Laporan',
              description:
                  'Ketuk peta atau gunakan Lokasi Saya untuk mengisi alamat otomatis.',
            ),
          ),
          TextButton.icon(
            key: const ValueKey('create-report-current-location-button'),
            onPressed: (_busy || _isLocating) ? null : _useCurrentLocation,
            icon: _isLocating
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: c.primary,
                    ),
                  )
                : const Icon(Icons.my_location_rounded, size: 18),
            label: Text(_isLocating ? 'Mencari...' : 'Lokasi Saya'),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Container(
        height: mapHeight,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
          border: Border.all(color: c.border, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: FlutterMap(
          key: const ValueKey('create-report-mini-map'),
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _location ?? const LatLng(-6.9147, 107.6098),
            initialZoom: 15,
            onTap: (tapPosition, point) => _selectLocation(point),
          ),
          children: [
            TileLayer(
              urlTemplate: EnvConfig.osmTileUrl,
              userAgentPackageName: 'com.example.mmp_project',
              panBuffer: 0,
              keepBuffer: 2,
              maxNativeZoom: 19,
            ),
            if (_location != null)
              MarkerLayer(
                markers: [
                  Marker(
                    point: _location!,
                    width: 42,
                    height: 42,
                    alignment: Alignment.topCenter,
                    child: Icon(
                      Icons.location_on_rounded,
                      size: 38,
                      color: c.primary,
                    ),
                  ),
                ],
              ),
            RichAttributionWidget(
              attributions: [
                TextSourceAttribution('© OpenStreetMap contributors'),
              ],
            ),
          ],
        ),
      ),
      if (_location != null) ...[
        const SizedBox(height: 6),
        Text(
          'GPS: ${_location!.latitude.toStringAsFixed(5)}, '
          '${_location!.longitude.toStringAsFixed(5)}',
          style: TextStyle(
            color: c.textMuted,
            fontSize: 12,
            fontFamily: 'monospace',
          ),
        ),
      ],
      const SizedBox(height: 14),
      TextFormField(
        key: const ValueKey('create-report-address-input'),
        controller: _addressController,
        maxLength: 300,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: 'Nama Jalan / Patokan Lokasi',
          hintText: 'Otomatis terisi saat lokasi dipilih, atau ketik manual',
          helperText: _addressStatusMessage,
          helperMaxLines: 2,
          prefixIcon: const Icon(Icons.place_outlined),
          suffixIcon: _isResolvingAddress
              ? Padding(
                  padding: const EdgeInsets.all(14),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: c.primary,
                    ),
                  ),
                )
              : _location != null
              ? IconButton(
                  key: const ValueKey('create-report-autofill-address-button'),
                  tooltip: 'Isi alamat otomatis dari lokasi peta',
                  onPressed: () =>
                      _autofillAddressFor(_location!, debounce: false),
                  icon: const Icon(Icons.auto_fix_high_rounded),
                )
              : null,
          counterText: '',
        ),
        validator: (value) {
          final address = value?.trim() ?? '';
          if (address.length < 3) {
            return 'Nama jalan atau patokan minimal 3 karakter';
          }
          return null;
        },
      ),
    ];
  }

  Widget _buildDetails(double width) {
    final c = KotaKuColors.of(context);
    final isWide = width >= 720;
    final detailsForm = _buildDetailsFields(c);

    return Form(
      key: _formKey,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          isWide ? 24 : 16,
          isWide ? 24 : 16,
          isWide ? 24 : 16,
          24,
        ),
        children: [
          if (isWide)
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: detailsForm,
                  ),
                ),
              ),
            )
          else
            detailsForm,
        ],
      ),
    );
  }

  Widget _buildDetailsFields(KotaKuColors c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _FormHeading(
          title: 'Detail Laporan',
          description: 'Lengkapi kategori, judul, dan kronologi kondisi.',
        ),
        const SizedBox(height: 12),
        if (_hasNearbyDuplicate) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.warningBg,
              borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
              border: Border.all(color: c.warningFg.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: c.warningFg, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Terdeteksi laporan serupa < 100 m di lokasi ini. Anda dapat mendukung laporan tersebut.',
                    style: TextStyle(
                      color: c.warningFg,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        Text(
          'Kategori Masalah',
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
          children: _categories.map((category) {
            final selected = _category == category;
            return ChoiceChip(
              label: Text(category),
              selected: selected,
              onSelected: (_) => setState(() => _category = category),
              showCheckmark: false,
              selectedColor: c.primarySoft,
              backgroundColor: c.surfaceSubtle,
              side: BorderSide(
                color: selected ? c.primary : Colors.transparent,
              ),
              labelStyle: TextStyle(
                color: selected ? c.primary : c.textSecondary,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _titleController,
          maxLength: 100,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Judul Laporan',
            hintText: 'Ringkas masalah yang ditemukan',
            prefixIcon: Icon(Icons.title_rounded),
            counterText: '',
          ),
          validator: (value) {
            final title = value?.trim() ?? '';
            if (title.length < 5) return 'Judul minimal 5 karakter';
            if (title.length > 100) return 'Judul maksimal 100 karakter';
            return null;
          },
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _descriptionController,
          maxLength: 500,
          minLines: 4,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Deskripsi',
            hintText: 'Jelaskan kondisi, waktu, atau dampaknya...',
            alignLabelWithHint: true,
          ),
          validator: (value) {
            final description = value?.trim() ?? '';
            if (description.length < 5) {
              return 'Deskripsi minimal 5 karakter';
            }
            if (description.length > 500) {
              return 'Deskripsi maksimal 500 karakter';
            }
            return null;
          },
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Tingkat Keparahan',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '$_severity / 5',
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (var value = 1; value <= 5; value++)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: value < 5 ? 6 : 0,
                          ),
                          child: Semantics(
                            button: true,
                            selected: value == _severity,
                            label: 'Tingkat keparahan $value dari 5',
                            child: InkWell(
                              borderRadius: BorderRadius.circular(
                                KotaKuLayout.radiusChip,
                              ),
                              onTap: () => setState(() => _severity = value),
                              child: Container(
                                height: 44,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: value <= _severity
                                      ? _severityColor(value)
                                          .withValues(alpha: 0.14)
                                      : c.surfaceSubtle,
                                  borderRadius: BorderRadius.circular(
                                    KotaKuLayout.radiusChip,
                                  ),
                                  border: Border.all(
                                    color: value == _severity
                                        ? _severityColor(value)
                                        : c.border,
                                    width: value == _severity ? 1.5 : 1,
                                  ),
                                ),
                                child: Text(
                                  '$value',
                                  style: TextStyle(
                                    color: value <= _severity
                                        ? _severityColor(value)
                                        : c.textMuted,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Perkiraan pelapor; Operator dan Petugas dapat menyesuaikan.',
                  style: TextStyle(color: c.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: SwitchListTile(
            value: _anonymous,
            onChanged: (value) => setState(() => _anonymous = value),
            secondary: const Icon(Icons.visibility_off_outlined),
            title: const Text('Kirim sebagai Anonim'),
            subtitle: const Text('Nama tidak ditampilkan di forum publik'),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Laporan langsung tayang di forum publik setelah dikirim. Hindari mencantumkan data pribadi.',
          style: TextStyle(color: c.textMuted, fontSize: 12, height: 1.4),
        ),
      ],
    );
  }

  Future<void> _choosePhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Kamera'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Galeri'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    try {
      final photo = await _picker.pickImage(
        source: source,
        imageQuality: 65,
        maxWidth: 960,
      );
      if (photo != null && mounted) setState(() => _photo = photo);
    } catch (error) {
      debugPrint('CreateReportPage._choosePhoto error: $error');
      if (mounted) {
        _showMessage('Tidak dapat membuka foto. Silakan coba lagi.');
      }
    }
  }

  Future<void> _runAiAnalysis() async {
    setState(() => _isAnalyzingAi = true);
    await Future<void>.delayed(const Duration(milliseconds: 600));

    final aiResult = widget.store.analyzePhotoWithAi(_category);
    if (!mounted) return;

    setState(() {
      _isAnalyzingAi = false;
      _category = aiResult['category'] as String;
      _severity = aiResult['severity'] as int;
      _titleController.text = aiResult['title'] as String;
      _descriptionController.text = aiResult['description'] as String;
    });

    _showMessage(
      'Draf laporan berhasil disusun. Silakan periksa kembali sebelum mengirim.',
    );
  }

  void _selectLocation(LatLng point) {
    setState(() => _location = point);
    _autofillAddressFor(point, debounce: true);
  }

  void _autofillAddressFor(LatLng point, {required bool debounce}) {
    final requestId = ++_geocodeRequestId;
    _geocodeDebounceTimer?.cancel();

    setState(() {
      _isResolvingAddress = true;
      _addressStatusMessage = 'Mencari alamat dari lokasi...';
    });

    Future<void> runLookup() async {
      String? resolved;
      try {
        final override = widget.reverseGeocodeOverride;
        resolved = override != null
            ? await override(point.latitude, point.longitude)
            : await _geocodingService.reverseGeocode(
                point.latitude,
                point.longitude,
              );
      } catch (error) {
        debugPrint('CreateReportPage reverseGeocode error: $error');
        resolved = null;
      }

      if (!mounted || requestId != _geocodeRequestId) return;

      final cleaned = resolved?.trim();
      if (cleaned != null && cleaned.isNotEmpty) {
        _addressController.value = TextEditingValue(
          text: cleaned,
          selection: TextSelection.collapsed(offset: cleaned.length),
          composing: TextRange.empty,
        );
        setState(() {
          _isResolvingAddress = false;
          _addressStatusMessage =
              'Alamat terisi otomatis dari lokasi (dapat diubah).';
        });
      } else {
        setState(() {
          _isResolvingAddress = false;
          _addressStatusMessage =
              'Alamat otomatis tidak tersedia. Silakan ketik alamat secara manual.';
        });
      }
    }

    if (debounce) {
      _geocodeDebounceTimer = Timer(const Duration(milliseconds: 250), () {
        unawaited(runLookup());
      });
    } else {
      unawaited(runLookup());
    }
  }

  Future<void> _useCurrentLocation() async {
    if (_isLocating) return;
    setState(() => _isLocating = true);
    try {
      LatLng? point;
      if (widget.currentLocationOverride != null) {
        point = await widget.currentLocationOverride!();
      } else {
        if (!await Geolocator.isLocationServiceEnabled()) {
          if (mounted) {
            _showMessage('Aktifkan layanan lokasi atau pilih titik pada peta.');
          }
          return;
        }

        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          if (mounted) {
            _showMessage(
              'Izin lokasi ditolak. Pilih titik lokasi langsung pada peta.',
            );
          }
          return;
        }

        final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 15),
          ),
        );
        point = LatLng(position.latitude, position.longitude);
      }

      if (!mounted || point == null) return;
      setState(() => _location = point);
      try {
        _mapController.move(point, 16);
      } catch (_) {
        // Ignore if map camera is not yet attached (e.g., during early layout).
      }
      _autofillAddressFor(point, debounce: false);
    } catch (error) {
      debugPrint('CreateReportPage._useCurrentLocation error: $error');
      if (mounted) {
        _showMessage(
          'Lokasi tidak dapat diambil saat ini. Pilih titik langsung pada peta.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _continue() {
    if (_photo == null) {
      _showMessage('Tambahkan foto kondisi terlebih dahulu.');
      return;
    }
    if (_location == null) {
      _showMessage('Pilih titik lokasi pada peta atau gunakan Lokasi Saya.');
      return;
    }
    if (_addressController.text.trim().length < 3) {
      _showMessage(
        _isResolvingAddress
            ? 'Sedang mengambil alamat dari lokasi, tunggu sebentar...'
            : 'Isi nama jalan atau patokan lokasi minimal 3 karakter.',
      );
      return;
    }
    setState(() => _step = 1);
  }

  Future<String> _preparePhotoForUpload(XFile photo) async {
    try {
      final bytes = await photo.readAsBytes();
      const maxInlinePhotoBytes = 180 * 1024;
      if (bytes.isNotEmpty && bytes.length <= maxInlinePhotoBytes) {
        final lower = photo.path.toLowerCase();
        final mime = lower.endsWith('.png')
            ? 'image/png'
            : lower.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg';
        return 'data:$mime;base64,${base64Encode(bytes)}';
      }
    } catch (e) {
      debugPrint('CreateReportPage._preparePhotoForUpload note: $e');
    }
    return photo.path;
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    final location = _location!;
    final photo = _photo!;

    setState(() => _busy = true);
    try {
      final uploadPhotoPath = widget.store.isFirebaseSession
          ? await _preparePhotoForUpload(photo)
          : photo.path;

      final result = await widget.store.submitReportAsync(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _category,
        address: _addressController.text.trim(),
        latitude: location.latitude,
        longitude: location.longitude,
        photoPath: uploadPhotoPath,
        isAnonymous: _anonymous,
        severity: _severity,
      );

      if (!mounted) return;
      if (!result.success) {
        setState(() => _busy = false);
        _showMessage(
          result.errorMessage ?? 'Gagal mengirim laporan. Silakan coba lagi.',
        );
        return;
      }

      _submitted = true;
      widget.store.clearDraft();
      final feedback = result.savedOffline
          ? 'Laporan disimpan sementara dan akan dikirim saat koneksi tersedia.'
          : 'Laporan berhasil dikirim.';
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: Text(feedback)));
    } catch (error) {
      debugPrint('CreateReportPage._submit error: $error');
      if (!mounted) return;
      setState(() => _busy = false);
      _showMessage('Terjadi kesalahan saat mengirim laporan. Silakan coba lagi.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

class _StepLabel extends StatelessWidget {
  const _StepLabel({
    required this.index,
    required this.current,
    required this.title,
  });

  final int index;
  final int current;
  final String title;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final complete = current >= index;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 11,
          backgroundColor: complete ? c.primary : c.surfaceSubtle,
          child: Text(
            '${index + 1}',
            style: TextStyle(
              color: complete ? c.onPrimary : c.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: complete ? c.textPrimary : c.textMuted,
              fontSize: 12,
              fontWeight: complete ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _FormHeading extends StatelessWidget {
  const _FormHeading({required this.title, required this.description});

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          description,
          style: TextStyle(color: c.textSecondary, fontSize: 13, height: 1.4),
        ),
      ],
    );
  }
}

Color _severityColor(int severity) {
  if (severity < 3) return const Color(0xFF166534);
  if (severity < 5) return const Color(0xFF92400E);
  return const Color(0xFFB91C1C);
}
