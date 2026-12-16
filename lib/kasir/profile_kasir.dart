import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class ProfileKasir extends StatefulWidget {
  const ProfileKasir({super.key});

  @override
  State<ProfileKasir> createState() => _ProfileKasirState();
}

class _ProfileKasirState extends State<ProfileKasir> {
  static const Color primary = Color(0xFF143C2D);
  static const Color background = Color(0xFFF4F8F5);
  static const Color textColor = Color(0xFF17212D);
  static const Color muted = Color(0xFF758078);

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;
  bool _dialogOpen = false;

  Future<Map<String, dynamic>?> _getProfile() async {
    final user = currentUser;
    if (user == null) return null;
    final doc = await _firestore.collection('users').doc(user.uid).get();
    return doc.data();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _editProfile(String currentName) async {
    final user = currentUser;
    if (user == null || _dialogOpen || !mounted) return;

    _dialogOpen = true;
    String? result;
    try {
      result = await showDialog<String>(
        context: context,
        useRootNavigator: true,
        builder: (_) => _EditNameDialog(initialName: currentName),
      );
    } finally {
      _dialogOpen = false;
    }

    if (!mounted || result == null) return;
    if (result.trim().isEmpty) {
      _showMessage('Nama tidak boleh kosong.');
      return;
    }

    try {
      await _firestore.collection('users').doc(user.uid).update({
        'nama': result.trim(),
      });
      await user.updateDisplayName(result.trim());
      await user.reload();
      if (!mounted) return;
      setState(() {});
      _showMessage('Nama profil berhasil diperbarui.');
    } on FirebaseException catch (e) {
      _showMessage('Gagal memperbarui profil: ${e.message ?? e.code}');
    } catch (_) {
      _showMessage('Terjadi kesalahan saat memperbarui profil.');
    }
  }

  Future<void> _changePassword() async {
    final user = currentUser;
    if (user == null || _dialogOpen || !mounted) return;

    _dialogOpen = true;
    List<String>? result;
    try {
      result = await showDialog<List<String>>(
        context: context,
        useRootNavigator: true,
        builder: (_) => const _ChangePasswordDialog(),
      );
    } finally {
      _dialogOpen = false;
    }

    if (!mounted || result == null) return;

    final oldPassword = result[0];
    final newPassword = result[1];
    final confirmPassword = result[2];

    if (oldPassword.isEmpty || newPassword.isEmpty || confirmPassword.isEmpty) {
      _showMessage('Semua kolom harus diisi.');
      return;
    }
    if (newPassword.length < 6) {
      _showMessage('Password baru minimal 6 karakter.');
      return;
    }
    if (newPassword != confirmPassword) {
      _showMessage('Konfirmasi password tidak cocok.');
      return;
    }

    try {
      final email = user.email;
      if (email == null) {
        _showMessage('Akun ini tidak memiliki email.');
        return;
      }

      final credential = EmailAuthProvider.credential(
        email: email,
        password: oldPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
      if (!mounted) return;
      _showMessage('Password berhasil diperbarui.');
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        _showMessage('Password saat ini salah.');
      } else {
        _showMessage('Gagal mengubah password: ${e.message ?? e.code}');
      }
    } catch (_) {
      _showMessage('Terjadi kesalahan saat mengubah password.');
    }
  }

  Future<void> _logout() async {
    if (_dialogOpen || !mounted) return;
    _dialogOpen = true;
    bool? confirm;
    try {
      confirm = await showDialog<bool>(
        context: context,
        useRootNavigator: true,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Keluar dari akun?'),
          content: const Text(
            'Apakah kamu yakin ingin keluar dari akun Kasir?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Logout'),
            ),
          ],
        ),
      );
    } finally {
      _dialogOpen = false;
    }
    if (!mounted || confirm != true) return;

    try {
      await _auth.signOut();
      if (!mounted) return;
      Navigator.of(
        context,
        rootNavigator: true,
      ).popUntil((route) => route.isFirst);
    } catch (_) {
      _showMessage('Gagal logout. Silakan coba lagi.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = currentUser;
    final email = user?.email ?? '-';

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded, color: primary),
        ),
        title: const Text(
          'Profil Saya',
          style: TextStyle(
            color: textColor,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: _getProfile(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: primary),
            );
          }
          if (snapshot.hasError) {
            return const Center(child: Text('Gagal memuat informasi profil.'));
          }

          final data = snapshot.data ?? {};
          final firestoreName = (data['nama'] ?? '').toString().trim();
          final name = firestoreName.isNotEmpty
              ? firestoreName
              : (user?.displayName?.isNotEmpty == true
                    ? user!.displayName!
                    : 'Kasir SAVORA');

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 26),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: [
                      const CircleAvatar(
                        radius: 43,
                        backgroundColor: Color(0xFFDCE8DF),
                        child: Icon(
                          Icons.person_rounded,
                          color: primary,
                          size: 48,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        email,
                        style: const TextStyle(fontSize: 13, color: muted),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE1F0E5),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'KASIR',
                          style: TextStyle(
                            color: primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                _sectionTitle('Informasi Akun'),
                const SizedBox(height: 12),
                _infoCard(
                  icon: Icons.person_outline,
                  title: 'Nama Lengkap',
                  value: name,
                ),
                const SizedBox(height: 10),
                _infoCard(
                  icon: Icons.email_outlined,
                  title: 'Email',
                  value: email,
                ),
                const SizedBox(height: 10),
                _infoCard(
                  icon: Icons.verified_user_outlined,
                  title: 'Hak Akses',
                  value: 'Kasir',
                ),
                const SizedBox(height: 24),
                _sectionTitle('Pengaturan Akun'),
                const SizedBox(height: 12),
                _menuCard(
                  icon: Icons.edit_outlined,
                  title: 'Edit Profil',
                  subtitle: 'Ubah nama akun',
                  onTap: () => _editProfile(name),
                ),
                const SizedBox(height: 10),
                _menuCard(
                  icon: Icons.lock_outline,
                  title: 'Ubah Password',
                  subtitle: 'Perbarui password akun',
                  onTap: _changePassword,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: _logout,
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text(
                      'Logout',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 25),
                const Text(
                  'SAVORA Management System',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _sectionTitle(String title) => Align(
    alignment: Alignment.centerLeft,
    child: Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: textColor,
      ),
    ),
  );

  Widget _infoCard({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          Icon(icon, color: primary, size: 23),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: muted, fontSize: 11)),
                const SizedBox(height: 5),
                Text(
                  value,
                  style: const TextStyle(
                    color: textColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _menuCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, color: primary, size: 23),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(color: muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditNameDialog extends StatefulWidget {
  const _EditNameDialog({required this.initialName});

  final String initialName;

  @override
  State<_EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<_EditNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Nama Profil'),
      content: TextField(
        controller: _controller,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          labelText: 'Nama Lengkap',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF143C2D),
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final TextEditingController _currentController = TextEditingController();
  final TextEditingController _newController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ubah Password'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _currentController,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password Saat Ini'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _newController,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password Baru'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _confirmController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Konfirmasi Password Baru',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF143C2D),
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(context).pop([
            _currentController.text,
            _newController.text,
            _confirmController.text,
          ]),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
