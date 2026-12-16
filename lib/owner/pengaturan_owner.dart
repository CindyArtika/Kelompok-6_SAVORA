import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:tubes_pemmob/owner/profile_owner.dart';

class PengaturanOwnerPage extends StatefulWidget {
  const PengaturanOwnerPage({super.key});

  @override
  State<PengaturanOwnerPage> createState() => _PengaturanOwnerPageState();
}

class _PengaturanOwnerPageState extends State<PengaturanOwnerPage> {
  static const Color primary = Color(0xFF143C2D);
  static const Color background = Color(0xFFF4F8F5);
  static const Color textColor = Color(0xFF17212D);
  static const Color muted = Color(0xFF758078);

  final DocumentReference<Map<String, dynamic>> _settingsRef =
      FirebaseFirestore.instance
          .collection('pengaturan_outlet')
          .doc('status_operasional');

  bool _saving = false;

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value)),
    );
  }

  Future<void> _setOutletStatus(bool value) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _settingsRef.set({
        'isOpen': value,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': FirebaseAuth.instance.currentUser?.uid,
      }, SetOptions(merge: true));
      _message(value ? 'Status outlet diubah menjadi Buka.' : 'Status outlet diubah menjadi Tutup.');
    } on FirebaseException catch (e) {
      _message(e.code == 'permission-denied'
          ? 'Tidak memiliki izin untuk mengubah status outlet. Periksa Firestore Rules.'
          : 'Gagal menyimpan status outlet: ${e.message ?? e.code}');
    } catch (_) {
      _message('Terjadi kesalahan saat menyimpan status outlet.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setNotification(String key, bool value) async {
    try {
      await _settingsRef.set({
        'notifications': {key: value},
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': FirebaseAuth.instance.currentUser?.uid,
      }, SetOptions(merge: true));
      _message('Preferensi notifikasi berhasil disimpan.');
    } on FirebaseException catch (e) {
      _message(e.code == 'permission-denied'
          ? 'Tidak memiliki izin untuk menyimpan pengaturan. Periksa Firestore Rules.'
          : 'Gagal menyimpan pengaturan notifikasi.');
    } catch (_) {
      _message('Terjadi kesalahan saat menyimpan pengaturan notifikasi.');
    }
  }

  
Future<void> _editOutletName(String currentName) async {
  String newName = currentName;

  final value = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Informasi Outlet'),
      content: TextFormField(
        initialValue: currentName,
        maxLength: 60,
        decoration: const InputDecoration(
          labelText: 'Nama outlet',
          hintText: 'Masukkan nama outlet',
        ),
        onChanged: (text) {
          newName = text;
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: primary,
          ),
          onPressed: () {
            Navigator.pop(dialogContext, newName.trim());
          },
          child: const Text('Simpan'),
        ),
      ],
    ),
  );

  if (value == null) return;

  if (value.isEmpty) {
    _message('Nama outlet tidak boleh kosong.');
    return;
  }

  try {
    await _settingsRef.set({
      'outletName': value,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': FirebaseAuth.instance.currentUser?.uid,
    }, SetOptions(merge: true));

    _message('Nama outlet berhasil diperbarui.');
  } on FirebaseException catch (e) {
    _message(
      e.code == 'permission-denied'
          ? 'Tidak memiliki izin untuk mengubah informasi outlet. Periksa Firestore Rules.'
          : 'Gagal memperbarui nama outlet.',
    );
  } catch (_) {
    _message('Terjadi kesalahan saat memperbarui nama outlet.');
  }
}

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text('Apakah kamu yakin ingin keluar dari akun Owner?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await FirebaseAuth.instance.signOut();
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true)
          .popUntil((route) => route.isFirst);
    } catch (_) {
      _message('Gagal keluar. Silakan coba lagi.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _settingsRef.snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data() ?? <String, dynamic>{};
        final isOpen = data['isOpen'] as bool? ?? true;
        final outletName = data['outletName'] as String? ?? 'Outlet SAVORA';
        final notifications =
            Map<String, dynamic>.from(data['notifications'] as Map? ?? {});
        final approvalNotification =
            notifications['approval'] as bool? ?? true;
        final stockNotification = notifications['stock'] as bool? ?? true;
        final reportNotification = notifications['report'] as bool? ?? true;

        return Container(
          color: background,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
            children: [
              const Text(
                'Pengaturan',
                style: TextStyle(
                  color: textColor,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Kelola operasional outlet dan preferensi akun Owner.',
                style: TextStyle(color: muted, fontSize: 13),
              ),
              const SizedBox(height: 20),
              _sectionTitle('Pengaturan Outlet'),
              _card([
                _settingTile(
                  icon: Icons.store_outlined,
                  title: 'Informasi Outlet',
                  subtitle: outletName,
                  onTap: () => _editOutletName(outletName),
                ),
                const Divider(height: 1, indent: 58),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                  child: Row(
                    children: [
                      _iconBox(Icons.power_settings_new_rounded),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Status Operasional',
                                style: TextStyle(fontWeight: FontWeight.w700, color: textColor)),
                            const SizedBox(height: 3),
                            Text(
                              isOpen ? 'Outlet sedang beroperasi' : 'Outlet sedang tutup',
                              style: const TextStyle(color: muted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      if (_saving)
                        const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        Switch.adaptive(
                          value: isOpen,
                          activeThumbColor: primary,
                          onChanged: _setOutletStatus,
                        ),
                    ],
                  ),
                ),
              ]),
              const SizedBox(height: 22),
              _sectionTitle('Notifikasi'),
              _card([
                _switchTile(
                  icon: Icons.fact_check_outlined,
                  title: 'Notifikasi Persetujuan',
                  subtitle: 'Pemberitahuan pengajuan yang membutuhkan persetujuan.',
                  value: approvalNotification,
                  onChanged: (v) => _setNotification('approval', v),
                ),
                const Divider(height: 1, indent: 58),
                _switchTile(
                  icon: Icons.inventory_2_outlined,
                  title: 'Notifikasi Stok',
                  subtitle: 'Pemberitahuan kondisi persediaan bahan.',
                  value: stockNotification,
                  onChanged: (v) => _setNotification('stock', v),
                ),
                const Divider(height: 1, indent: 58),
                _switchTile(
                  icon: Icons.bar_chart_rounded,
                  title: 'Notifikasi Laporan',
                  subtitle: 'Pemberitahuan laporan dan ringkasan kinerja.',
                  value: reportNotification,
                  onChanged: (v) => _setNotification('report', v),
                ),
              ]),
              const SizedBox(height: 22),
              _sectionTitle('Keamanan Akun'),
              _card([
                _settingTile(
                  icon: Icons.manage_accounts_outlined,
                  title: 'Informasi dan Keamanan Akun',
                  subtitle: 'Kelola profil dan ubah kata sandi.',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ProfileOwner()),
                  ),
                ),
              ]),
              const SizedBox(height: 22),
              _sectionTitle('Tentang SAVORA'),
              _card([
                _settingTile(
                  icon: Icons.info_outline_rounded,
                  title: 'Tentang Aplikasi',
                  subtitle: 'SAVORA — Sistem Manajemen Operasional Outlet.',
                  onTap: () => showAboutDialog(
                    context: context,
                    applicationName: 'SAVORA',
                    applicationVersion: '1.0.0',
                    applicationLegalese: 'Sistem Manajemen Operasional Outlet',
                  ),
                ),
                const Divider(height: 1, indent: 58),
                const ListTile(
                  leading: Icon(Icons.verified_outlined, color: primary),
                  title: Text('Versi Aplikasi',
                      style: TextStyle(fontWeight: FontWeight.w700, color: textColor)),
                  subtitle: Text('1.0.0'),
                ),
              ]),
              const SizedBox(height: 22),
              SizedBox(
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: _logout,
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Keluar dari Akun',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                    side: BorderSide(color: Colors.red.shade200),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              if (snapshot.hasError) ...[
                const SizedBox(height: 12),
                const Text(
                  'Tidak dapat memuat pengaturan dari Firestore. Periksa koneksi dan izin akses.',
                  style: TextStyle(color: Colors.red, fontSize: 12),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _sectionTitle(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 10, left: 2),
        child: Text(title,
            style: const TextStyle(
                color: primary, fontSize: 15, fontWeight: FontWeight.w800)),
      );

  Widget _card(List<Widget> children) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: primary.withValues(alpha: 0.045),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      );

  Widget _iconBox(IconData icon) => Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: const Color(0xFFEAF2EC),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon, color: primary, size: 21),
      );

  Widget _settingTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) =>
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
        leading: _iconBox(icon),
        title: Text(title,
            style: const TextStyle(
                color: textColor, fontWeight: FontWeight.w700, fontSize: 14)),
        subtitle: Text(subtitle,
            style: const TextStyle(color: muted, fontSize: 12)),
        trailing: const Icon(Icons.chevron_right_rounded, color: muted),
        onTap: onTap,
      );

  Widget _switchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) =>
      SwitchListTile.adaptive(
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
        secondary: _iconBox(icon),
        title: Text(title,
            style: const TextStyle(
                color: textColor, fontWeight: FontWeight.w700, fontSize: 14)),
        subtitle: Text(subtitle,
            style: const TextStyle(color: muted, fontSize: 12)),
        value: value,
        activeThumbColor: primary,
        onChanged: onChanged,
      );
}
