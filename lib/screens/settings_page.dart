import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../state/citizen_store.dart';

/// Settings page matching `design.md` Section 6.1 #5:
/// Grouped in 3 section headings (Tampilan, Sensor & Data, Tentang):
/// - Theme selection (Sistem / Terang / Gelap) with SegmentedButton
/// - Language choice (Indonesia / English)
/// - Switch "Guncang HP untuk Lapor Cepat" (default: disabled)
/// - Action "Hapus Cache & Riwayat Chat" (with dialog confirmation)
/// - App Info & OpenStreetMap Attribution line
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.store,
    required this.themeMode,
    this.onThemeModeChanged,
  });

  final CitizenStore store;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode>? onThemeModeChanged;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _shakeToReport = false;
  bool _anonymousByDefault = false;
  String _selectedLanguage = 'Indonesia';

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          const _SubSectionTitle('Tampilan'),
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
                ListTile(
                  leading: const Icon(Icons.language_rounded),
                  title: const Text('Bahasa Antarmuka'),
                  trailing: DropdownButton<String>(
                    value: _selectedLanguage,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(
                        value: 'Indonesia',
                        child: Text('Indonesia'),
                      ),
                      DropdownMenuItem(
                        value: 'English',
                        child: Text('English'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedLanguage = value);
                        if (value == 'English') {
                          _showMessage('Language support is coming soon.');
                        }
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: KotaKuLayout.sectionGap),
          const _SubSectionTitle('Sensor & Data'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  value: _shakeToReport,
                  onChanged: _toggleShakeToReport,
                  secondary: const Icon(Icons.vibration_rounded),
                  title: const Text('Guncang HP untuk Lapor Cepat'),
                  subtitle: const Text(
                    'Pemicu sensor accelerometer untuk membuka form laporan',
                  ),
                ),
                const Divider(height: 1, indent: 56),
                SwitchListTile(
                  value: _anonymousByDefault,
                  onChanged: (val) => setState(() => _anonymousByDefault = val),
                  secondary: const Icon(Icons.visibility_off_outlined),
                  title: const Text('Kirim Anonim secara Default'),
                  subtitle: const Text(
                    'Aktifkan opsi anonim otomatis pada laporan baru',
                  ),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: Icon(
                    Icons.wifi_off_rounded,
                    color: widget.store.isOffline ? c.primary : c.textMuted,
                  ),
                  title: const Text('Simulasi Mode Offline'),
                  subtitle: Text(
                    widget.store.isOffline ? 'Aktif (Offline)' : 'Nonaktif (Online)',
                  ),
                  trailing: Switch(
                    value: widget.store.isOffline,
                    onChanged: (_) => widget.store.toggleOfflineMode(),
                  ),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: Icon(Icons.cloud_upload_outlined, color: c.primary),
                  title: const Text('Unggah Seed Data ke Firestore'),
                  subtitle: const Text('Sinkronkan 17 akun demo & 9 laporan warga'),
                  onTap: () async {
                    try {
                      final result = await widget.store.seedDemoDataToFirestore();
                      if (!context.mounted) return;
                      _showMessage(
                        'Berhasil mengunggah ${result.users} user dan ${result.reports} laporan ke Firestore.',
                      );
                    } catch (e) {
                      if (!context.mounted) return;
                      _showMessage('Gagal mengunggah seed data: $e');
                    }
                  },
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: Icon(Icons.cleaning_services_outlined, color: c.danger),
                  title: Text(
                    'Hapus Cache & Riwayat Chat',
                    style: TextStyle(color: c.danger, fontWeight: FontWeight.w500),
                  ),
                  subtitle: const Text('Bersihkan data lokal dan percakapan AI'),
                  onTap: _confirmClearCache,
                ),
              ],
            ),
          ),
          const SizedBox(height: KotaKuLayout.sectionGap),
          const _SubSectionTitle('Tentang'),
          Card(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.info_outline_rounded),
                  title: Text('KotaKu Lapor'),
                  subtitle: Text('Versi 1.0.0 (SDG 11 - Civic Utility)'),
                ),
                const Divider(height: 1, indent: 56),
                const ListTile(
                  leading: Icon(Icons.map_outlined),
                  title: Text('Data Peta & Geocoding'),
                  subtitle: Text('© OpenStreetMap contributors & Nominatim'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _toggleShakeToReport(bool value) {
    if (value) {
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Fitur Guncang HP'),
          content: const Text(
            'Saat diaktifkan, mengguncang perangkat akan memicu pendaftaran '
            'laporan cepat dengan konfirmasi 3 detik anti-salah pemicu.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Mengerti'),
            ),
          ],
        ),
      );
    }
    setState(() => _shakeToReport = value);
  }

  Future<void> _confirmClearCache() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus cache dan riwayat?'),
        content: const Text(
          'Cache peta, draft tersimpan, dan riwayat chat Asisten Kota akan dibersihkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      widget.store.clearChatHistory();
      widget.store.clearDraft();
      _showMessage('Cache dan riwayat berhasil dibersihkan.');
    }
  }

  void _showMessage(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }
}

class _SubSectionTitle extends StatelessWidget {
  const _SubSectionTitle(this.title);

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
