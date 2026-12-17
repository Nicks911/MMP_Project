import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../app/design_tokens.dart';
import '../models/app_user.dart';
import '../state/auth_store.dart';
import 'platform_image.dart';

/// Modal dialog for editing the logged-in user's profile (name & profile picture).
/// Internal photo path/URI is managed in state and hidden from the text UI.
class EditProfileDialog extends StatefulWidget {
  const EditProfileDialog({
    super.key,
    required this.user,
    required this.authStore,
  });

  final AppUser user;
  final AuthStore authStore;

  static Future<bool?> show(
    BuildContext context, {
    required AppUser user,
    required AuthStore authStore,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => EditProfileDialog(
        user: user,
        authStore: authStore,
      ),
    );
  }

  @override
  State<EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  final ImagePicker _picker = ImagePicker();
  String? _photoPath;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user.name);
    _photoPath = widget.user.photoUrl?.trim();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 384,
        maxHeight: 384,
        imageQuality: 75,
      );
      if (file != null) {
        final bytes = await file.readAsBytes();
        if (bytes.length <= 180 * 1024) {
          final lower = file.path.toLowerCase();
          final mime = lower.endsWith('.png')
              ? 'image/png'
              : lower.endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg';
          setState(() {
            _photoPath = 'data:$mime;base64,${base64Encode(bytes)}';
          });
        } else if (widget.authStore.isFirebaseSession) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Ukuran foto terlalu besar. Pilih foto dengan ukuran lebih kecil.',
                ),
              ),
            );
          }
        } else {
          setState(() {
            _photoPath = file.path;
          });
        }
      }
    } catch (e) {
      debugPrint('EditProfileDialog._pickImage note: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak dapat memilih gambar. Silakan coba lagi.'),
          ),
        );
      }
    }
  }

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);

    try {
      final cleanPath = _photoPath?.trim();
      final result = await widget.authStore.updateUserProfileAsync(
        name: _nameController.text.trim(),
        photoUrl: (cleanPath != null && cleanPath.isNotEmpty) ? cleanPath : null,
      );

      if (!mounted) return;
      if (result.isSuccess) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.message.isNotEmpty
                  ? result.message
                  : 'Profil berhasil diperbarui.',
            ),
          ),
        );
      } else {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.message.isNotEmpty
                  ? result.message
                  : 'Gagal memperbarui profil.',
            ),
          ),
        );
      }
    } catch (error) {
      debugPrint('EditProfileDialog._save error: $error');
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Terjadi kesalahan saat menyimpan profil. Silakan coba lagi.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final currentPhoto = _photoPath?.trim() ?? '';

    return AlertDialog(
      title: const Text('Edit Profil'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Stack(
                  children: [
                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: c.primarySoft,
                        border: Border.all(color: c.border, width: 2),
                      ),
                      child: ClipOval(
                        child: currentPhoto.isNotEmpty
                            ? PlatformImage(
                                path: currentPhoto,
                                width: 84,
                                height: 84,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => _buildInitials(c),
                              )
                            : _buildInitials(c),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Material(
                        color: c.primary,
                        shape: const CircleBorder(),
                        elevation: 2,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: _busy
                              ? null
                              : () => _showPhotoSourceBottomSheet(context),
                          child: const Padding(
                            padding: EdgeInsets.all(6),
                            child: Icon(
                              Icons.camera_alt_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: const Text('Galeri'),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined, size: 18),
                    label: const Text('Kamera'),
                  ),
                ],
              ),
              if (currentPhoto.isNotEmpty)
                TextButton.icon(
                  onPressed: _busy
                      ? null
                      : () => setState(() => _photoPath = null),
                  icon: Icon(Icons.delete_outline_rounded,
                      size: 16, color: c.danger),
                  label: Text(
                    'Hapus Foto Profil',
                    style: TextStyle(color: c.danger, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameController,
                enabled: !_busy,
                decoration: const InputDecoration(
                  labelText: 'Nama Lengkap / Username',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: (val) {
                  final trimmed = val?.trim() ?? '';
                  if (trimmed.length < 2) {
                    return 'Nama minimal 2 karakter.';
                  }
                  if (trimmed.length > 60) {
                    return 'Nama maksimal 60 karakter.';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Simpan'),
        ),
      ],
    );
  }

  Widget _buildInitials(KotaKuColors c) {
    return Center(
      child: Text(
        widget.user.initials,
        style: TextStyle(
          color: c.primary,
          fontSize: 28,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  void _showPhotoSourceBottomSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari Galeri'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Ambil dari Kamera'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            if ((_photoPath?.trim() ?? '').isNotEmpty)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded,
                    color: Colors.red),
                title: const Text('Hapus Foto Profil',
                    style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _photoPath = null);
                },
              ),
          ],
        ),
      ),
    );
  }
}
