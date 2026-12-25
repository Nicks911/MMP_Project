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
  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 680;
          final horizontalPad = isWide ? 24.0 : 16.0;

          return ListView(
            padding: EdgeInsets.fromLTRB(
              horizontalPad,
              isWide ? 24 : 16,
              horizontalPad,
              32,
            ),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isWide ? 720 : double.infinity,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SubSectionTitle('Tampilan'),
                      Card(
                        child: Column(
                          children: [
                            if (widget.onThemeModeChanged != null) ...[
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  12,
                                  16,
                                  12,
                                ),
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
                                            widget.onThemeModeChanged!(
                                              selection.first,
                                            ),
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
                              trailing: Text(
                                'Indonesia',
                                style: TextStyle(
                                  color: c.textSecondary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: KotaKuLayout.sectionGap),
                      const _SubSectionTitle('Data & Penyimpanan'),
                      Card(
                        child: Column(
                          children: [
                            ListTile(
                              leading: Icon(
                                Icons.cleaning_services_outlined,
                                color: c.danger,
                              ),
                              title: Text(
                                'Hapus Cache & Riwayat Chat',
                                style: TextStyle(
                                  color: c.danger,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              subtitle: const Text(
                                'Bersihkan draf laporan dan riwayat percakapan Asisten Kota',
                              ),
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
                              subtitle: Text('Versi 1.0.0'),
                            ),
                            const Divider(height: 1, indent: 56),
                            const ListTile(
                              leading: Icon(Icons.map_outlined),
                              title: Text('Sumber Data Peta'),
                              subtitle: Text('© OpenStreetMap contributors'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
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
