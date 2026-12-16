import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tubes_pemmob/services/stock_firestore_service.dart';

class PengadaanAdmin extends StatefulWidget {
  const PengadaanAdmin({super.key});

  @override
  State<PengadaanAdmin> createState() => _PengadaanAdminState();
}

class _PengadaanAdminState extends State<PengadaanAdmin> {
  static const Color primary = Color(0xFF143C2D);
  static const Color background = Color(0xFFF5FBF8);
  static const Color muted = Color(0xFF829188);

  final searchController = TextEditingController();

  String statusAktif = 'Semua';
  bool sedangMemproses = false;

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // Menyesuaikan status Firestore menjadi label untuk tampilan.
  String _statusLabel(String value) {
    if (value == 'Menunggu Konfirmasi Admin') {
      return 'Menunggu';
    }

    if (value == 'Menunggu Persetujuan Owner') {
      return 'Menunggu Owner';
    }

    if (value == 'Disetujui Admin' ||
        value == 'Disetujui Owner' ||
        value == 'Disetujui') {
      return 'Disetujui';
    }

    if (value == 'Ditolak Admin' ||
        value == 'Ditolak Owner' ||
        value == 'Ditolak') {
      return 'Ditolak';
    }

    return value;
  }

  String _formatNumber(dynamic value) {
    final n = value is num ? value : double.tryParse('$value') ?? 0;

    return n == n.roundToDouble()
        ? n.toInt().toString()
        : n.toString();
  }

  // Proses persetujuan atau penolakan oleh Admin.
  Future<void> _proses(
    String id, {
    required bool approved,
  }) async {
    final controller = TextEditingController();

    // Admin wajib mengisi alasan jika menolak pengajuan.
    if (!approved) {
      final alasan = await showDialog<String>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Tolak Pengajuan'),
            content: TextField(
              controller: controller,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Masukkan alasan penolakan...',
                border: OutlineInputBorder(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (controller.text.trim().isEmpty) return;
                  Navigator.pop(dialogContext, controller.text.trim());
                },
                child: const Text('Tolak'),
              ),
            ],
          );
        },
      );

      if (alasan == null) {
        controller.dispose();
        return;
      }
      controller.text = alasan;
    }

    if (!mounted) {
      controller.dispose();
      return;
    }

    setState(() {
      sedangMemproses = true;
    });

    try {
      // Gunakan method yang memang tersedia di StockFirestoreService.
      // Method ini memvalidasi status dan menyimpan riwayat keputusan Admin.
      await StockFirestoreService.decideStockRequest(
        requestId: id,
        approved: approved,
        adminNote: controller.text.trim(),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              approved
                  ? 'Pengajuan berhasil disetujui Admin.'
                  : 'Pengajuan berhasil ditolak.',
            ),
            backgroundColor: primary,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memproses pengajuan: $e'),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      controller.dispose();
      if (mounted) {
        setState(() {
          sedangMemproses = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: primary,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              _adminHeader(),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: StockFirestoreService.watchAllStockRequests(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Gagal memuat pengajuan. '
                    'Periksa koneksi dan Firestore Rules.\n'
                    '${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: primary),
              );
            }

            final docs = snapshot.data?.docs ?? [];

            final all = docs.map((doc) {
              return <String, dynamic>{
                ...doc.data(),
                '_id': doc.id,
              };
            }).toList();

            // Menghitung jumlah berdasarkan status.
            final waiting = all
                .where(
                  (e) =>
                      _statusLabel('${e['status']}') == 'Menunggu',
                )
                .length;

            final approved = all
                .where(
                  (e) =>
                      _statusLabel('${e['status']}') ==
                      'Disetujui',
                )
                .length;

            final query = searchController.text.toLowerCase();

            // Filter pencarian dan status.
            final filtered = all.where((e) {
              final name =
                  '${e['namaBahan'] ?? ''}'.toLowerCase();

              final requester =
                  '${e['requesterName'] ?? ''}'.toLowerCase();

              final status =
                  _statusLabel('${e['status']}');

              return (statusAktif == 'Semua' ||
                      status == statusAktif) &&
                  (name.contains(query) ||
                      requester.contains(query));
            }).toList();

            return ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
              children: [
                // Header.
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pengadaan',
                            style: TextStyle(
                              color: primary,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Kelola pengajuan kebutuhan bahan SAVORA.',
                            style: TextStyle(
                              color: muted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 45,
                      height: 45,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE5F2E8),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Icon(
                        Icons.inventory_2_outlined,
                        color: primary,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                // Search.
                TextField(
                  controller: searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Cari nama bahan atau pengaju...',
                    prefixIcon: const Icon(
                      Icons.search,
                      color: primary,
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),

                const SizedBox(height: 17),

                // Ringkasan pengajuan.
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 15,
                    horizontal: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFFE8EFEB),
                    ),
                  ),
                  child: Row(
                    children: [
                      _summary(
                        'Total',
                        '${all.length}',
                        primary,
                      ),
                      _summary(
                        'Menunggu',
                        '$waiting',
                        const Color(0xFFD99A21),
                      ),
                      _summary(
                        'Disetujui',
                        '$approved',
                        const Color(0xFF258451),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                const Text(
                  'Daftar Pengajuan',
                  style: TextStyle(
                    color: primary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 12),

                // Filter status.
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      'Semua',
                      'Menunggu',
                      'Disetujui',
                      'Ditolak',
                    ].map((s) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(s),
                          selected: statusAktif == s,
                          selectedColor: const Color(0xFFDCEBE0),
                          onSelected: (_) {
                            setState(() {
                              statusAktif = s;
                            });
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 16),

                if (filtered.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Column(
                      children: [
                        Icon(
                          Icons.inventory_2_outlined,
                          size: 38,
                          color: muted,
                        ),
                        SizedBox(height: 10),
                        Text(
                          'Tidak ada pengajuan bahan',
                          style: TextStyle(
                            color: primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Pengajuan dari Kepala Dapur akan muncul di sini.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ...filtered.map((item) => _requestCard(item)),

                const SizedBox(height: 10),

                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF3ED),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Text(
                    'Admin dapat memeriksa kebutuhan bahan yang '
                    'diajukan Kepala Dapur, kemudian menyetujui '
                    'atau menolak pengajuan tersebut. Pengajuan '
                    'yang disetujui akan diteruskan kepada Owner '
                    'sebagai informasi untuk proses pengadaan bahan.',
                    style: TextStyle(
                      color: Color(0xFF466B56),
                      fontSize: 10,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            );
          },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _adminHeader() {
    return Container(
      width: double.infinity,
      color: primary,
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.of(context).padding.top + 10,
        16,
        14,
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(17),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                'assets/images/Logo_savora.png',
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.store_rounded,
                  size: 29,
                  color: primary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 13),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'SAVORA',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.circle, color: Color(0xFFACD684), size: 8),
                    SizedBox(width: 6),
                    Text(
                      'Admin Pengadaan',
                      style: TextStyle(
                        color: Color(0xFFDCE9DF),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Widget ringkasan.
  Widget _summary(String title, String value, Color color) {
    return Expanded(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: muted,
                    fontSize: 9,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              color: primary,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  // Kartu pengajuan bahan.
  Widget _requestCard(Map<String, dynamic> item) {
    final name =
        '${item['namaBahan'] ?? 'Bahan tidak diketahui'}';

    final category = '${item['kategori'] ?? '-'}';
    final unit = '${item['satuan'] ?? 'Pcs'}';

    final status = _statusLabel(
      '${item['status'] ?? ''}',
    );

    final imagePath = '${item['image'] ?? ''}';

    final qty = _formatNumber(item['jumlahDiajukan']);
    final stock = _formatNumber(item['stokSaatPengajuan']);

    // Tombol tindakan hanya untuk pengajuan yang menunggu Admin.
    final isWaiting = status == 'Menunggu';

    final statusColor = status == 'Disetujui'
        ? const Color(0xFF258451)
        : status == 'Ditolak'
            ? const Color(0xFFD94F49)
            : status == 'Menunggu Owner'
                ? const Color(0xFF4778A8)
                : const Color(0xFFD99A21);

    // Teks status yang ditampilkan pada kartu.
    final statusText = status == 'Menunggu'
        ? 'Menunggu Konfirmasi Admin'
        : status == 'Menunggu Owner'
            ? 'Menunggu Persetujuan Owner'
            : status == 'Disetujui'
                ? 'Pengajuan Disetujui'
                : status == 'Ditolak'
                    ? 'Pengajuan Ditolak'
                    : status;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(
          color: const Color(0xFFE8EFEB),
        ),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: .035),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 76,
                height: 76,
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF3ED),
                  borderRadius: BorderRadius.circular(17),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: FutureBuilder<
                      DocumentSnapshot<Map<String, dynamic>>>(
                    future: FirebaseFirestore.instance
                        .collection(
                          StockFirestoreService.collectionName,
                        )
                        .doc(
                          StockFirestoreService.documentId(name),
                        )
                        .get(),
                    builder: (context, stockSnapshot) {
                      final stockImage = imagePath.isNotEmpty
                          ? imagePath
                          : stockSnapshot.data
                                  ?.data()?['image']
                                  ?.toString() ??
                              '';

                      if (stockImage.isEmpty) {
                        return const Icon(
                          Icons.inventory_2_outlined,
                          color: primary,
                          size: 32,
                        );
                      }

                      return Image.asset(
                        stockImage,
                        fit: BoxFit.contain,
                       errorBuilder: (context, error, stackTrace) {
                      return const Icon(
                        Icons.inventory_2_outlined,
                        color: primary,
                        size: 32,
                          );
                        },
                      );
                    },
                  ),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        color: Color(0xFF29372F),
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      category,
                      style: const TextStyle(
                        color: muted,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Diajukan oleh: '
                      '${item['requesterName'] ?? 'Kepala Dapur'}',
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

          const SizedBox(height: 15),

          // Informasi stok dan jumlah pengajuan.
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF7FAF8),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Column(
              children: [
                _infoRow(
                  'Stok saat pengajuan',
                  '$stock $unit',
                ),
                const SizedBox(height: 9),
                _infoRow(
                  'Jumlah diajukan',
                  '$qty $unit',
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          const Text(
            'Catatan Kepala Dapur',
            style: TextStyle(
              color: primary,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            '${item['catatan'] ?? '-'}',
            style: const TextStyle(
              color: muted,
              fontSize: 11,
              height: 1.5,
            ),
          ),

          if ('${item['catatanAdmin'] ?? ''}'.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text(
              'Catatan Admin',
              style: TextStyle(
                color: primary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              '${item['catatanAdmin']}',
              style: const TextStyle(
                color: muted,
                fontSize: 11,
              ),
            ),
          ],

          const SizedBox(height: 13),

          // Label status pengajuan.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Text(
              statusText,
              style: TextStyle(
                color: statusColor,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),

          // Tombol hanya muncul jika masih menunggu Admin.
          if (isWaiting) ...[
            const SizedBox(height: 13),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: sedangMemproses
                        ? null
                        : () => _proses(
                              '${item['_id']}',
                              approved: false,
                            ),
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 16,
                    ),
                    label: const Text('Tolak'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB94A45),
                      side: const BorderSide(
                        color: Color(0xFFE8B8B4),
                        width: 1,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 9),

                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: sedangMemproses
                        ? null
                        : () => _proses(
                              '${item['_id']}',
                              approved: true,
                            ),
                    icon: const Icon(
                      Icons.check_circle_outline,
                      size: 16,
                    ),
                    label: const Text('Setujui'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // Baris informasi.
  Widget _infoRow(String title, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: muted,
            fontSize: 10,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: primary,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}