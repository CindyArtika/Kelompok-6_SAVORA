
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationKasir extends StatefulWidget {
  const NotificationKasir({super.key});

  @override
  State<NotificationKasir> createState() =>
      _NotificationKasirState();
}

class _NotificationKasirState extends State<NotificationKasir> {
  static const Color primary = Color(0xFF143C2D);
  static const Color background = Color(0xFFF2F6F2);
  static const Color muted = Color(0xFF758078);

  final CollectionReference<Map<String, dynamic>> _notificationRef =
      FirebaseFirestore.instance.collection('notifikasi_kasir');

  Stream<QuerySnapshot<Map<String, dynamic>>> get _notificationStream {
    return _notificationRef
        .where('recipientRole', isEqualTo: 'kasir')
        .snapshots();
  }

  DateTime? _getDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  String _formatDate(dynamic value) {
    final date = _getDate(value);

    if (date == null) return 'Baru saja';

    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '$day/$month/${date.year} • $hour:$minute';
  }

  Future<void> _markAsRead(String id) async {
    try {
      await _notificationRef.doc(id).update({
        'isRead': true,
        'readAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memperbarui notifikasi: $e'),
        ),
      );
    }
  }

  Future<void> _markAllAsRead(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) async {
    final unreadDocs = docs.where(
      (doc) => doc.data()['isRead'] != true,
    ).toList();

    if (unreadDocs.isEmpty) return;

    try {
      final batch = FirebaseFirestore.instance.batch();

      for (final doc in unreadDocs) {
        batch.update(doc.reference, {
          'isRead': true,
          'readAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Semua notifikasi sudah dibaca.'),
          backgroundColor: primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memperbarui notifikasi: $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Notifikasi',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 19,
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _notificationStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _buildMessage(
              icon: Icons.cloud_off_outlined,
              title: 'Gagal memuat notifikasi',
              subtitle: 'Periksa koneksi dan izin akses Firestore.',
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: primary),
            );
          }

          final docs = snapshot.data?.docs ?? [];

          docs.sort((a, b) {
            final dateA = _getDate(a.data()['createdAt']);
            final dateB = _getDate(b.data()['createdAt']);

            if (dateA == null && dateB == null) return 0;
            if (dateA == null) return 1;
            if (dateB == null) return -1;

            return dateB.compareTo(dateA);
          });

          final unreadCount = docs.where(
            (doc) => doc.data()['isRead'] != true,
          ).length;

          if (docs.isEmpty) {
            return _buildMessage(
              icon: Icons.notifications_none_rounded,
              title: 'Belum Ada Notifikasi',
              subtitle: 'Notifikasi perubahan status menu akan muncul di sini.',
            );
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 45,
                        height: 45,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE6F1E2),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.notifications_active_outlined,
                          color: primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Pemberitahuan Kasir',
                              style: TextStyle(
                                color: primary,
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$unreadCount notifikasi belum dibaca',
                              style: const TextStyle(
                                color: muted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (unreadCount > 0)
                        TextButton(
                          onPressed: () => _markAllAsRead(docs),
                          child: const Text(
                            'Baca Semua',
                            style: TextStyle(
                              color: primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final data = doc.data();

                    final isRead = data['isRead'] == true;
                    final menuName =
                        (data['menuName'] ?? 'Menu').toString();
                    final status = (data['status'] ?? 'Habis').toString();
                    final notificationTitle =
                        status.toLowerCase() == 'tersedia'
                            ? 'Menu Tersedia'
                            : 'Menu Habis';
                    final message = (data['message'] ??
                            (status.toLowerCase() == 'tersedia'
                                ? '$menuName sudah tersedia dan dapat dipesan kembali.'
                                : '$menuName sedang habis dan tidak tersedia untuk dipesan.'))
                        .toString();

                    return _notificationCard(
                      id: doc.id,
                      title: notificationTitle,
                      menuName: menuName,
                      message: message,
                      date: data['createdAt'],
                      isRead: isRead,
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _notificationCard({
    required String id,
    required String title,
    required String menuName,
    required String message,
    required dynamic date,
    required bool isRead,
  }) {
    return GestureDetector(
      onTap: isRead ? null : () => _markAsRead(id),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: isRead ? Colors.white : const Color(0xFFF0F7ED),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isRead
                ? const Color(0xFFE5ECE5)
                : const Color(0xFFCFE3C9),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isRead
                    ? const Color(0xFFEAF0EA)
                    : const Color(0xFFDCEED6),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.restaurant_menu_rounded,
                color: isRead ? muted : primary,
                size: 23,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                    Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        color: primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                      if (!isRead)
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFF4C9A55),
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    menuName,
                    style: const TextStyle(
                      color: primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    message,
                    style: const TextStyle(
                      color: muted,
                      fontSize: 11.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    _formatDate(date),
                    style: const TextStyle(
                      color: muted,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessage({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 75,
              height: 75,
              decoration: const BoxDecoration(
                color: Color(0xFFE6F1E2),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: primary,
                size: 35,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: primary,
                fontWeight: FontWeight.w900,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: muted,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
