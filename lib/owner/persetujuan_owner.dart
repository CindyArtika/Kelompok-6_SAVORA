import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:tubes_pemmob/services/stock_firestore_service.dart';

class PersetujuanOwner extends StatefulWidget {
  const PersetujuanOwner({super.key});

  @override
  State<PersetujuanOwner> createState() => _PersetujuanOwnerState();
}

class _PersetujuanOwnerState extends State<PersetujuanOwner> {
  static const Color primary = Color(0xFF143C2D);
  static const Color background = Color(0xFFF3F8F4);
  static const Color muted = Color(0xFF89958E);

  bool sedangMemproses = false;
  int _selectedRiwayatTab = 0;

  String formatNumber(dynamic value) {
    final number = value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
    return number == number.roundToDouble()
        ? number.toInt().toString()
        : number.toString();
  }

  Future<void> prosesKeputusan(
    String requestId, {
    required bool approved,
  }) async {
    final controller = TextEditingController();

    if (!approved) {
      final reason = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Tolak Pengajuan PO'),
          content: TextField(
            controller: controller,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Tuliskan alasan penolakan...',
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
        ),
      );

      if (reason == null) {
        controller.dispose();
        return;
      }
      controller.text = reason;
    }

    setState(() => sedangMemproses = true);

    try {
      await StockFirestoreService.decideOwnerRequest(
        requestId: requestId,
        approved: approved,
        note: controller.text.trim(),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            approved
                ? 'PO berhasil disetujui. Admin dan Kepala Dapur telah diberi notifikasi.'
                : 'PO berhasil ditolak. Admin dan Kepala Dapur telah diberi notifikasi.',
          ),
          backgroundColor: primary,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memproses pengajuan: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      controller.dispose();
      if (mounted) setState(() => sedangMemproses = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Stream<QuerySnapshot<Map<String, dynamic>>> requestStream =
        _selectedRiwayatTab == 0
            ? StockFirestoreService.watchOwnerPendingRequests()
            : FirebaseFirestore.instance
                .collection('pengajuan_stok_bahan')
                .where('status', isEqualTo: 'Disetujui Owner')
                .snapshots();

    return Container(
      color: background,
      child: SafeArea(
        top: false,
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: requestStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Text('Gagal memuat data PO: ${snapshot.error}'),
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: primary),
              );
            }

            final requests = snapshot.data?.docs.toList() ?? <QueryDocumentSnapshot<Map<String, dynamic>>>[];
            final isPending = _selectedRiwayatTab == 0;

            // Urutkan riwayat di perangkat agar tidak membutuhkan composite index.
            if (!isPending) {
              requests.sort((a, b) {
                final waktuA = a.data()['waktuKeputusanOwner'];
                final waktuB = b.data()['waktuKeputusanOwner'];

                final dateA = waktuA is Timestamp
                    ? waktuA.toDate()
                    : DateTime(2000);
                final dateB = waktuB is Timestamp
                    ? waktuB.toDate()
                    : DateTime(2000);

                return dateB.compareTo(dateA);
              });
            }

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
              children: [
                const Text(
                  'Persetujuan PO',
                  style: TextStyle(
                    color: primary,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Periksa pengajuan bahan dari Admin sebelum memberikan keputusan.',
                  style: TextStyle(color: muted, fontSize: 12, height: 1.5),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF2EC),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _tabButton(
                          title: 'Menunggu Persetujuan',
                          selected: isPending,
                          onTap: () => setState(() => _selectedRiwayatTab = 0),
                        ),
                      ),
                      Expanded(
                        child: _tabButton(
                          title: 'Riwayat PO Disetujui',
                          selected: !isPending,
                          onTap: () => setState(() => _selectedRiwayatTab = 1),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                if (isPending) _summaryCard(requests.length),
                if (isPending) const SizedBox(height: 20),
                if (requests.isEmpty)
                  _emptyState(isPending: isPending)
                else
                  ...requests.map((doc) {
                    final data = doc.data();
                    final name = '${data['namaBahan'] ?? '-'}';
                    final unit = '${data['satuan'] ?? 'Pcs'}';
                    final qty = formatNumber(data['jumlahRevisiAdmin'] ??
                        data['jumlahDiajukan'] ?? 0);
                    final stock = formatNumber(data['stokSaatPengajuan'] ?? 0);

                    if (isPending) {
                      return _requestCard(
                        id: doc.id,
                        name: name,
                        unit: unit,
                        quantity: qty,
                        stock: stock,
                        requester: '${data['requesterName'] ?? 'Kepala Dapur'}',
                        admin: '${data['adminName'] ?? 'Admin'}',
                        adminNote: '${data['catatanAdmin'] ?? '-'}',
                        category: '${data['kategori'] ?? '-'}',
                      );
                    }
                    return _approvedCard(
                      name: name,
                      unit: unit,
                      quantity: qty,
                      stock: stock,
                      requester: '${data['requesterName'] ?? 'Kepala Dapur'}',
                      admin: '${data['adminName'] ?? 'Admin'}',
                      approvedAt: data['waktuKeputusanOwner'],
                      category: '${data['kategori'] ?? '-'}',
                    );
                  }),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _tabButton({
    required String title,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: selected ? primary : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: selected ? Colors.white : muted,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }


  // Mengambil gambar dan warna dari dokumen stok agar sama dengan
  // tampilan pada halaman Stok Bahan Dapur.
  Widget _stockThumbnail(String name, {double size = 48}) {
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: FirebaseFirestore.instance
          .collection(StockFirestoreService.collectionName)
          .doc(StockFirestoreService.documentId(name))
          .get(),
      builder: (context, snapshot) {
        final item = snapshot.data?.data() ?? <String, dynamic>{};
        final imagePath = (item['image'] ?? '').toString();
        final rawColor = item['color'];
        final colorValue = rawColor is num ? rawColor.toInt() : 0xFFEAF3ED;

        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: Color(colorValue),
            borderRadius: BorderRadius.circular(13),
          ),
          clipBehavior: Clip.antiAlias,
          child: imagePath.isNotEmpty
              ? Image.asset(
                  imagePath,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) =>
                      const Icon(Icons.inventory_2_outlined, color: muted),
                )
              : const Icon(Icons.inventory_2_outlined, color: muted),
        );
      },
    );
  }

  Widget _approvedCard({
    required String name,
    required String unit,
    required String quantity,
    required String stock,
    required String requester,
    required String admin,
    required dynamic approvedAt,
    required String category,
  }) {
    String dateLabel = '-';
    if (approvedAt is Timestamp) {
      final date = approvedAt.toDate();
      dateLabel = '${date.day.toString().padLeft(2, '0')}/'
          '${date.month.toString().padLeft(2, '0')}/${date.year}';
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5ECE7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _stockThumbnail(name, size: 48),
              const SizedBox(width: 10),
              Expanded(
                child: Text(name, style: const TextStyle(
                  color: primary, fontSize: 15, fontWeight: FontWeight.w800,
                )),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFE5F5E2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text('Disetujui',
                  style: TextStyle(color: Color(0xFF27833D), fontSize: 10,
                    fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _infoRow('Kategori', category),
          _infoRow('Jumlah pembelian', '$quantity $unit'),
          _infoRow('Stok saat pengajuan', '$stock $unit'),
          _infoRow('Diajukan oleh', requester),
          _infoRow('Diperiksa Admin', admin),
          _infoRow('Tanggal disetujui', dateLabel),
        ],
      ),
    );
  }

  Widget _summaryCard(int count) {
    return Container(
      padding: const EdgeInsets.all(17),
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
              color: const Color(0xFFD9F3D4),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(Icons.fact_check_outlined, color: primary),
          ),
          const SizedBox(width: 13),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('PO Menunggu Keputusan',
                    style: TextStyle(color: muted, fontSize: 11)),
                SizedBox(height: 4),
                Text('Perlu ditinjau Owner',
                    style: TextStyle(color: primary, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          Text(
            '$count',
            style: const TextStyle(
              color: primary,
              fontSize: 25,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _requestCard({
    required String id,
    required String name,
    required String unit,
    required String quantity,
    required String stock,
    required String requester,
    required String admin,
    required String adminNote,
    required String category,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5ECE7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _stockThumbnail(name, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: const TextStyle(
                          color: primary,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        )),
                    const SizedBox(height: 3),
                    Text(category,
                        style: const TextStyle(color: muted, fontSize: 11)),
                  ],
                ),
              ),
              const Icon(Icons.hourglass_top_rounded,
                  color: Color(0xFFD47A08)),
            ],
          ),
          const SizedBox(height: 15),
          _infoRow('Jumlah pembelian', '$quantity $unit'),
          _infoRow('Stok saat pengajuan', '$stock $unit'),
          _infoRow('Diajukan oleh', requester),
          _infoRow('Diperiksa Admin', admin),
          const SizedBox(height: 12),
          const Text('Catatan Admin',
              style: TextStyle(
                color: primary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              )),
          const SizedBox(height: 5),
          Text(adminNote,
              style: const TextStyle(
                color: muted,
                fontSize: 12,
                height: 1.5,
              )),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: sedangMemproses
                      ? null
                      : () => prosesKeputusan(id, approved: false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                    side: BorderSide(color: Colors.red.shade200),
                  ),
                  child: const Text('Tolak'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: sedangMemproses
                      ? null
                      : () => prosesKeputusan(id, approved: true),
                  icon: const Icon(Icons.check_circle_outline, size: 17),
                  label: const Text('Setujui PO'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label,
                style: const TextStyle(color: muted, fontSize: 11)),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: primary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState({required bool isPending}) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          const Icon(Icons.inbox_outlined, color: muted, size: 42),
          SizedBox(height: 12),
          Text(
            isPending ? 'Belum ada PO yang menunggu persetujuan' : 'Belum ada PO yang disetujui',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 6),
          Text(
            isPending ? 'Pengajuan yang diteruskan Admin akan muncul di sini.' : 'PO yang disetujui Owner akan tersimpan di sini.',
            textAlign: TextAlign.center,
            style: TextStyle(color: muted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}