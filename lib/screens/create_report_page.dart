import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../app/kotaku_app.dart';
import '../state/citizen_store.dart';

class CreateReportPage extends StatefulWidget {
  const CreateReportPage({super.key, required this.store});

  final CitizenStore store;

  @override
  State<CreateReportPage> createState() => _CreateReportPageState();
}

class _CreateReportPageState extends State<CreateReportPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _addressController = TextEditingController();
  final _picker = ImagePicker();

  XFile? _photo;
  LatLng? _location;
  String _category = 'Jalan';
  int _severity = 3;
  int _step = 0;
  bool _anonymous = false;
  bool _busy = false;

  static const _categories = [
    'Jalan',
    'Sampah',
    'Banjir & Drainase',
    'Lampu Jalan',
    'Fasilitas Umum',
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Buat laporan'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
            child: Column(
              children: [
                Row(
                  children: [
                    _StepLabel(
                      index: 0,
                      current: _step,
                      title: 'Foto & lokasi',
                    ),
                    const Expanded(child: Divider(indent: 8, endIndent: 8)),
                    _StepLabel(
                      index: 1,
                      current: _step,
                      title: 'Detail laporan',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: _step == 0 ? 0.5 : 1,
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: _step == 0 ? _buildPhotoAndLocation() : _buildDetails(),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Row(
          children: [
            if (_step == 1) ...[
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy ? null : () => setState(() => _step = 0),
                  child: const Text('Kembali'),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              flex: _step == 0 ? 1 : 2,
              child: FilledButton.icon(
                onPressed: _busy ? null : (_step == 0 ? _continue : _submit),
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        _step == 0
                            ? Icons.arrow_forward_rounded
                            : Icons.send_rounded,
                      ),
                label: Text(_step == 0 ? 'Lanjut' : 'Kirim laporan'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoAndLocation() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        const _FormHeading(
          title: 'Tambahkan foto dan lokasi',
          description:
              'Foto dan titik lokasi membantu warga lain memahami masalah.',
        ),
        const SizedBox(height: 16),
        InkWell(
          onTap: _choosePhoto,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            height: 190,
            decoration: BoxDecoration(
              color: const Color(0xFFE8F4F2),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _photo == null ? border : teal,
                width: _photo == null ? 1 : 2,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: _photo == null
                ? const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_a_photo_outlined, size: 36, color: teal),
                      SizedBox(height: 10),
                      Text(
                        'Tambah foto kondisi',
                        style: TextStyle(
                          color: ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Kamera atau galeri · Maks. 1 MB setelah kompresi',
                        style: TextStyle(color: muted, fontSize: 11),
                      ),
                    ],
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.file(File(_photo!.path), fit: BoxFit.cover),
                      Positioned(
                        right: 10,
                        top: 10,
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
        const SizedBox(height: 20),
        Row(
          children: [
            const Expanded(
              child: _FormHeading(
                title: 'Tentukan titik lokasi',
                description: 'Ketuk peta untuk memilih titik.',
              ),
            ),
            TextButton.icon(
              onPressed: _busy ? null : _useCurrentLocation,
              icon: const Icon(Icons.my_location_rounded, size: 18),
              label: const Text('Lokasi saya'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 220,
            child: FlutterMap(
              options: MapOptions(
                initialCenter: _location ?? const LatLng(-6.9147, 107.6098),
                initialZoom: 15,
                onTap: (tapPosition, point) =>
                    setState(() => _location = point),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.mmp_project',
                ),
                if (_location != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: _location!,
                        width: 42,
                        height: 42,
                        child: const Icon(
                          Icons.location_on,
                          size: 38,
                          color: teal,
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
        ),
        if (_location != null) ...[
          const SizedBox(height: 8),
          Text(
            'Koordinat: ${_location!.latitude.toStringAsFixed(5)}, '
            '${_location!.longitude.toStringAsFixed(5)}',
            style: const TextStyle(color: muted, fontSize: 12),
          ),
        ],
        const SizedBox(height: 14),
        TextFormField(
          controller: _addressController,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Nama jalan / patokan',
            hintText: 'Contoh: Jl. Merdeka dekat taman',
            prefixIcon: Icon(Icons.place_outlined),
          ),
          validator: (value) => value == null || value.trim().isEmpty
              ? 'Nama jalan atau patokan wajib diisi'
              : null,
        ),
        const SizedBox(height: 4),
      ],
    );
  }

  Widget _buildDetails() {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          const _FormHeading(
            title: 'Ceritakan masalahnya',
            description:
                'Laporan akan langsung tampil di forum setelah dikirim.',
          ),
          const SizedBox(height: 18),
          Card(
            color: const Color(0xFFEAF7F4),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome_outlined, color: teal),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Analisis foto Gemini akan memberi saran kategori dan '
                      'deskripsi setelah layanan AI diaktifkan.',
                      style: TextStyle(color: ink, fontSize: 12, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: const InputDecoration(
              labelText: 'Kategori masalah',
              prefixIcon: Icon(Icons.category_outlined),
            ),
            items: _categories
                .map(
                  (category) =>
                      DropdownMenuItem(value: category, child: Text(category)),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) setState(() => _category = value);
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _titleController,
            maxLength: 100,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Judul laporan',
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
          const SizedBox(height: 14),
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
              if (description.isEmpty) return 'Deskripsi wajib diisi';
              if (description.length > 500) {
                return 'Deskripsi maksimal 500 karakter';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Perkiraan urgensi',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (var value = 1; value <= 5; value++)
                        IconButton(
                          tooltip: 'Urgensi $value dari 5',
                          onPressed: () => setState(() => _severity = value),
                          icon: Icon(
                            Icons.circle,
                            size: 20,
                            color: value <= _severity
                                ? _severityColor(value)
                                : const Color(0xFFE4E8EC),
                          ),
                        ),
                      const Spacer(),
                      Text(
                        '$_severity / 5',
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                    ],
                  ),
                  const Text(
                    'Ini hanya saran warga; petugas akan menilai kembali.',
                    style: TextStyle(color: muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 6),
            value: _anonymous,
            onChanged: (value) => setState(() => _anonymous = value),
            secondary: const Icon(Icons.visibility_off_outlined),
            title: const Text('Kirim sebagai warga anonim'),
            subtitle: const Text('Nama tidak ditampilkan di forum publik'),
          ),
          const SizedBox(height: 8),
          const Text(
            'Dengan mengirim, laporan langsung dapat dilihat warga lain. '
            'Jangan sertakan data pribadi.',
            style: TextStyle(color: muted, fontSize: 12, height: 1.4),
          ),
        ],
      ),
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
              title: const Text('Ambil foto'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari galeri'),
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
        imageQuality: 80,
        maxWidth: 1280,
      );
      if (photo != null && mounted) setState(() => _photo = photo);
    } catch (error) {
      if (mounted) {
        _showMessage('Tidak dapat membuka foto: $error');
      }
    }
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _busy = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _showMessage('Aktifkan layanan lokasi atau pilih titik pada peta.');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showMessage(
          'Izin lokasi ditolak. Kamu tetap bisa memilih titik peta.',
        );
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;
      setState(() {
        _location = LatLng(position.latitude, position.longitude);
      });
    } catch (error) {
      if (mounted) _showMessage('Lokasi tidak dapat diambil: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _continue() {
    if (_photo == null) {
      _showMessage('Tambahkan foto kondisi terlebih dahulu.');
      return;
    }
    if (_location == null) {
      _showMessage('Pilih titik lokasi pada peta atau gunakan lokasi GPS.');
      return;
    }
    if (_addressController.text.trim().isEmpty) {
      _showMessage('Isi nama jalan atau patokan lokasi.');
      return;
    }
    setState(() => _step = 1);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final location = _location!;
    widget.store.addReport(
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      category: _category,
      address: _addressController.text.trim(),
      latitude: location.latitude,
      longitude: location.longitude,
      photoPath: _photo!.path,
      isAnonymous: _anonymous,
      severity: _severity,
    );
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Laporan ditambahkan ke feed demo.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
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
    final complete = current >= index;
    return Row(
      children: [
        CircleAvatar(
          radius: 11,
          backgroundColor: complete ? teal : border,
          child: Text(
            '${index + 1}',
            style: TextStyle(
              color: complete ? Colors.white : muted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            color: complete ? ink : muted,
            fontSize: 11,
            fontWeight: complete ? FontWeight.w700 : FontWeight.w500,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: ink,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          description,
          style: const TextStyle(color: muted, fontSize: 13, height: 1.4),
        ),
      ],
    );
  }
}

Color _severityColor(int severity) {
  if (severity < 3) return const Color(0xFF22A06B);
  if (severity < 5) return const Color(0xFFF59E0B);
  return const Color(0xFFEF4444);
}
