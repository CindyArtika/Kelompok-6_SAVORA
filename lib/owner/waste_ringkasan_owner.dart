import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:tubes_pemmob/services/stock_firestore_service.dart';

class WasteRingkasanOwnerPage extends StatelessWidget {
  const WasteRingkasanOwnerPage({super.key});

  static const Color primary = Color(0xFF143C2D);
  static const Color textColor = Color(0xFF17212D);
  static const Color muted = Color(0xFF758078);
  static const Color expense = Color(0xFFC17B19);
  static const Color danger = Color(0xFFC74638);

  double _number(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse('${value ?? ''}'.replaceAll(',', '.')) ?? 0;
  }

  String _rupiah(num value) {
    final digits = value.abs().round().toString();
    final out = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      out.write(digits[i]);
      final remaining = digits.length - i - 1;
      if (remaining > 0 && remaining % 3 == 0) out.write('.');
    }
    return '${value < 0 ? '-' : ''}Rp ${out.toString()}';
  }

  String _quantity(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8F5),
      appBar: AppBar(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Ringkasan Waste',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: StockFirestoreService.watchWasteHistory(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Data Waste gagal dimuat. Periksa izin baca Firestore untuk Owner.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: danger),
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: primary),
            );
          }

          final docs = snapshot.data!.docs.toList();
          docs.sort((a, b) {
            final aRaw = a.data()['createdAt'];
            final bRaw = b.data()['createdAt'];
            final aDate = aRaw is Timestamp ? aRaw.toDate() : DateTime(2000);
            final bDate = bRaw is Timestamp ? bRaw.toDate() : DateTime(2000);
            return bDate.compareTo(aDate);
          });

          double totalLoss = 0;
          double totalQuantity = 0;
          int approvedCount = 0;
          int pendingCount = 0;
          int rejectedCount = 0;
          final Map<String, double> lossByStock = {};

          String statusOf(Map<String, dynamic> data) {
            // Data lama yang belum memiliki status tidak otomatis dianggap disetujui.
            return (data['approvalStatus'] ?? 'menunggu_verifikasi_admin')
                .toString();
          }

          for (final doc in docs) {
            final data = doc.data();
            final status = statusOf(data);
            totalQuantity += _number(data['quantity']);

            if (status == 'disetujui') {
              approvedCount++;
              final loss = _number(data['lossValue']);
              totalLoss += loss;
              final name = (data['stockName'] ?? 'Bahan lainnya').toString();
              lossByStock[name] = (lossByStock[name] ?? 0) + loss;
            } else if (status == 'ditolak') {
              rejectedCount++;
            } else {
              pendingCount++;
            }
          }

          String highestStock = '-';
          double highestLoss = 0;
          lossByStock.forEach((name, loss) {
            if (loss > highestLoss) {
              highestStock = name;
              highestLoss = loss;
            }
          });

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF0ED),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.trending_down_rounded, color: danger),
                        SizedBox(width: 8),
                        Text(
                          'Total Kerugian Waste Disetujui Admin',
                          style: TextStyle(
                            color: danger,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _rupiah(totalLoss),
                      style: const TextStyle(
                        color: danger,
                        fontSize: 27,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Hanya menghitung laporan Waste berstatus Disetujui.',
                      style: TextStyle(color: muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _metricCard(
                      'Pencatatan Waste',
                      '${docs.length} kali',
                      Icons.receipt_long_outlined,
                      const Color(0xFF4776B8),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _metricCard(
                      'Total Kuantitas',
                      _quantity(totalQuantity),
                      Icons.inventory_2_outlined,
                      expense,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _metricCard(
                      'Disetujui',
                      '$approvedCount laporan',
                      Icons.check_circle_outline_rounded,
                      const Color(0xFF21834B),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _metricCard(
                      'Menunggu',
                      '$pendingCount laporan',
                      Icons.hourglass_top_rounded,
                      expense,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _metricCard(
                      'Ditolak',
                      '$rejectedCount laporan',
                      Icons.cancel_outlined,
                      danger,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _surface(
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: expense,
                      size: 25,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Bahan dengan Dampak Kerugian Terbesar',
                            style: TextStyle(color: muted, fontSize: 11),
                          ),
                          SizedBox(height: 5),
                          Text(
                            'Akumulasi berdasarkan bahan',
                            style: TextStyle(
                              color: textColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          highestStock,
                          style: const TextStyle(
                            color: textColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _rupiah(highestLoss),
                          style: const TextStyle(
                            color: danger,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Riwayat Waste Terbaru',
                style: TextStyle(
                  color: textColor,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              if (docs.isEmpty)
                _surface(
                  child: const Text(
                    'Belum ada pencatatan Waste.',
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                )
              else
                ...docs.map((doc) {
                  final data = doc.data();
                  final rawDate = data['createdAt'];
                  final date = rawDate is Timestamp ? rawDate.toDate() : null;
                  final dateLabel = date == null
                      ? 'Tanggal tidak tersedia'
                      : '${date.day}/${date.month}/${date.year}';
                  final name = (data['stockName'] ?? '-').toString();
                  final unit = (data['unit'] ?? '').toString();
                  final reason = (data['reason'] ?? '-').toString();
                  final status = statusOf(data);
                  final isApproved = status == 'disetujui';
                  final isRejected = status == 'ditolak';
                  final statusLabel = isApproved
                      ? 'Disetujui Admin'
                      : isRejected
                      ? 'Ditolak Admin'
                      : 'Menunggu Verifikasi';
                  final statusColor = isApproved
                      ? const Color(0xFF21834B)
                      : isRejected
                      ? danger
                      : expense;
                  final verifiedBy = (data['verifiedByName'] ?? '')
                      .toString()
                      .trim();
                  final adminNote = (data['adminNote'] ?? '').toString().trim();
                  final verifiedRaw = data['verifiedAt'];
                  final verifiedDate = verifiedRaw is Timestamp
                      ? verifiedRaw.toDate()
                      : null;
                  final verifiedDateLabel = verifiedDate == null
                      ? ''
                      : '${verifiedDate.day}/${verifiedDate.month}/${verifiedDate.year}';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _surface(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF1DE),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: expense,
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: const TextStyle(
                                        color: textColor,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      dateLabel,
                                      style: const TextStyle(
                                        color: muted,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isApproved)
                                Text(
                                  _rupiah(_number(data['lossValue'])),
                                  style: const TextStyle(
                                    color: danger,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                )
                              else
                                const Text(
                                  '—',
                                  style: TextStyle(
                                    color: muted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                statusLabel,
                                style: TextStyle(
                                  color: statusColor,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          const Divider(height: 20, color: Color(0xFFEDF0ED)),
                          Text(
                            'Jumlah: ${_quantity(_number(data['quantity']))} $unit',
                            style: const TextStyle(
                              color: textColor,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Alasan: $reason',
                            style: const TextStyle(color: muted, fontSize: 11),
                          ),
                          if ((data['note'] ?? '')
                              .toString()
                              .trim()
                              .isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Catatan Dapur: ${data['note']}',
                              style: const TextStyle(
                                color: muted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                          if (isApproved || isRejected) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Diverifikasi oleh: ${verifiedBy.isEmpty ? 'Admin' : verifiedBy}${verifiedDateLabel.isEmpty ? '' : ' • $verifiedDateLabel'}',
                              style: const TextStyle(
                                color: muted,
                                fontSize: 10,
                              ),
                            ),
                            if (adminNote.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Catatan Admin: $adminNote',
                                style: const TextStyle(
                                  color: muted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }

  Widget _metricCard(String title, String value, IconData icon, Color color) {
    return _surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 21),
          const SizedBox(height: 9),
          Text(title, style: const TextStyle(color: muted, fontSize: 10)),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: textColor,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _surface({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }
}
