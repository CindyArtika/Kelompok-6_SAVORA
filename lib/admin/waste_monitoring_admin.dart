import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tubes_pemmob/services/stock_firestore_service.dart';

class WasteMonitoringAdmin extends StatefulWidget {
  const WasteMonitoringAdmin({super.key});

  @override
  State<WasteMonitoringAdmin> createState() => _WasteMonitoringAdminState();
}

class _WasteMonitoringAdminState extends State<WasteMonitoringAdmin> {
  static const Color primary = Color(0xFF143C2D);
  static const Color background = Color(0xFFF4F8F5);
  static const Color textColor = Color(0xFF17212D);
  static const Color muted = Color(0xFF758078);

  final TextEditingController _searchController = TextEditingController();
  String _period = 'Semua waktu';
  String _reason = 'Semua alasan';
  String _status = 'Semua status';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  DateTime? _startDate() {
    final now = DateTime.now();
    switch (_period) {
      case 'Hari ini':
        return DateTime(now.year, now.month, now.day);
      case '7 hari':
        return now.subtract(const Duration(days: 7));
      case '30 hari':
        return now.subtract(const Duration(days: 30));
      default:
        return null;
    }
  }

  String _qty(dynamic value) {
    final n = value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
    return n == n.roundToDouble() ? n.toInt().toString() : n.toStringAsFixed(2);
  }

  String _rupiah(dynamic value) {
    final amount = value is num ? value.round() : int.tryParse('$value') ?? 0;
    final digits = amount.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      buffer.write(digits[i]);
      final remaining = digits.length - i - 1;
      if (remaining > 0 && remaining % 3 == 0) buffer.write('.');
    }
    return 'Rp ${amount < 0 ? '-' : ''}${buffer.toString()}';
  }

  String _date(dynamic value) {
    if (value is! Timestamp) return 'Waktu belum tersedia';
    final d = value.toDate();
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} • ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: primary,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
      backgroundColor: background,
      body: Column(
        children: [
          _header(),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: StockFirestoreService.watchWasteHistory(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('Gagal memuat riwayat waste.\n${snapshot.error}', textAlign: TextAlign.center, style: const TextStyle(color: muted)),
                  ));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator(color: primary));
                }

                final docs = snapshot.data!.docs.toList();
                docs.sort((a, b) {
                  final at = a.data()['createdAt'];
                  final bt = b.data()['createdAt'];
                  final ad = at is Timestamp ? at.toDate() : DateTime.fromMillisecondsSinceEpoch(0);
                  final bd = bt is Timestamp ? bt.toDate() : DateTime.fromMillisecondsSinceEpoch(0);
                  return bd.compareTo(ad);
                });

                final all = docs.map((doc) => doc.data()).toList();
                final reasons = all.map((e) => (e['reason'] ?? '').toString()).where((e) => e.isNotEmpty).toSet().toList()..sort();
                final start = _startDate();
                final query = _searchController.text.trim().toLowerCase();
                final filteredDocs = docs.where((doc) {
                  final item = doc.data();
                  final status = (item['approvalStatus'] ?? 'menunggu_verifikasi_admin').toString();
                  final created = item['createdAt'];
                  final date = created is Timestamp ? created.toDate() : null;
                  if (start != null && (date == null || date.isBefore(start))) return false;
                  final itemReason = (item['reason'] ?? '').toString();
                  if (_reason != 'Semua alasan' && itemReason != _reason) return false;
                  final selectedStatus = _status == 'Menunggu verifikasi'
                      ? 'menunggu_verifikasi_admin'
                      : _status.toLowerCase();
                  if (_status != 'Semua status' && status != selectedStatus) return false;
                  final searchable = '${item['stockName'] ?? ''} ${item['recordedByName'] ?? ''} ${item['reason'] ?? ''} ${item['note'] ?? ''} ${item['adminNote'] ?? ''}'.toLowerCase();
                  return query.isEmpty || searchable.contains(query);
                }).toList();
                final filtered = filteredDocs.map((doc) => doc.data()).toList();

                final units = <String, double>{};
                for (final item in filtered) {
                  final unit = (item['unit'] ?? 'Pcs').toString();
                  final q = item['quantity'];
                  units[unit] = (units[unit] ?? 0) + (q is num ? q.toDouble() : double.tryParse('$q') ?? 0);
                }
                final bahanCount = filtered.map((e) => (e['stockName'] ?? '').toString()).where((e) => e.isNotEmpty).toSet().length;
                final totalLoss = filtered.fold<double>(
                  0,
                  (total, item) {
                    final status = (item['approvalStatus'] ?? 'menunggu_verifikasi_admin').toString();
                    if (status != 'disetujui') return total;
                    return total + (item['lossValue'] is num
                        ? (item['lossValue'] as num).toDouble()
                        : double.tryParse('${item['lossValue']}') ?? 0);
                  },
                );

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  children: [
                    Row(children: [
                      Expanded(child: _summaryCard('Total pencatatan', '${filtered.length}', Icons.receipt_long_rounded)),
                      const SizedBox(width: 10),
                      Expanded(child: _summaryCard('Jenis bahan', '$bahanCount', Icons.inventory_2_rounded)),
                    ]),
                    const SizedBox(height: 10),
                    _quantitySummary(units),
                    const SizedBox(height: 10),
                    _lossSummary(totalLoss),
                    const SizedBox(height: 22),
                    const Text('Riwayat Waste', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: textColor)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Cari bahan, pencatat, alasan...',
                        prefixIcon: const Icon(Icons.search_rounded, color: muted),
                        filled: true, fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(vertical: 13),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: _dropdown(_period, ['Semua waktu', 'Hari ini', '7 hari', '30 hari'], (v) => setState(() => _period = v))),
                      const SizedBox(width: 9),
                      Expanded(child: _dropdown(_reason, ['Semua alasan', ...reasons], (v) => setState(() => _reason = v))),
                    ]),
                    const SizedBox(height: 9),
                    _dropdown(_status, ['Semua status', 'Menunggu verifikasi', 'Disetujui', 'Ditolak'], (v) => setState(() => _status = v)),
                    const SizedBox(height: 14),
                    if (filteredDocs.isEmpty)
                      _empty()
                    else
                      ...filteredDocs.map((doc) => _historyCard(doc)),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _header() => Container(
    width: double.infinity,
    height: MediaQuery.of(context).padding.top + 56,
    padding: EdgeInsets.fromLTRB(8, MediaQuery.of(context).padding.top, 16, 0),
    color: primary,
    child: Row(
      children: [
        IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 24),
          splashRadius: 22,
        ),
        const SizedBox(width: 8),
        const Expanded(
          child: Text(
            'Laporan Waste',
            style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );

  Widget _summaryCard(String title, String value, IconData icon) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: primary, size: 21), const SizedBox(height: 10),
      Text(value, style: const TextStyle(color: primary, fontSize: 23, fontWeight: FontWeight.w900)),
      Text(title, style: const TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w600)),
    ]),
  );

  Widget _quantitySummary(Map<String, double> units) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(color: const Color(0xFFE5F0E7), borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Total bahan terbuang', style: TextStyle(color: primary, fontWeight: FontWeight.w800, fontSize: 13)),
      const SizedBox(height: 8),
      if (units.isEmpty) const Text('Belum ada data', style: TextStyle(color: muted, fontSize: 12))
      else Wrap(spacing: 14, runSpacing: 6, children: units.entries.map((e) => Text('${_qty(e.value)} ${e.key}', style: const TextStyle(color: primary, fontWeight: FontWeight.w800, fontSize: 15))).toList()),
    ]),
  );

  Widget _lossSummary(double totalLoss) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF0EA),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        const Icon(Icons.trending_down_rounded, color: Color(0xFFC66B45), size: 24),
        const SizedBox(width: 10),
        const Expanded(
          child: Text(
            'Total kerugian waste disetujui',
            style: TextStyle(color: textColor, fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
        Text(
          _rupiah(totalLoss),
          style: const TextStyle(color: Color(0xFFC66B45), fontSize: 16, fontWeight: FontWeight.w900),
        ),
      ],
    ),
  );

  Widget _dropdown(String value, List<String> options, ValueChanged<String> onChanged) => DropdownButtonFormField<String>(
    initialValue: options.contains(value) ? value : options.first,
    isExpanded: true,
    decoration: InputDecoration(filled: true, fillColor: Colors.white, contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9), border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide.none)),
    items: options.map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)))).toList(),
    onChanged: (v) { if (v != null) onChanged(v); },
  );

  String _statusLabel(String status) {
    switch (status) {
      case 'disetujui': return 'Disetujui';
      case 'ditolak': return 'Ditolak';
      default: return 'Menunggu verifikasi';
    }
  }

  Future<void> _verifyWaste(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
    bool approved,
  ) async {
    final noteController = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(approved ? 'Setujui Waste?' : 'Tolak Waste?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Tambahkan catatan verifikasi (opsional).'),
            const SizedBox(height: 10),
            TextField(
              controller: noteController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Tulis catatan Admin...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(dialogContext, noteController.text),
            child: Text(approved ? 'Setujui' : 'Tolak'),
          ),
        ],
      ),
    );
    noteController.dispose();
    if (note == null || !mounted) return;

    try {
      await StockFirestoreService.decideWaste(
        wasteRef: doc.reference,
        approved: approved,
        adminNote: note,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(approved ? 'Laporan waste disetujui.' : 'Laporan waste ditolak.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memverifikasi waste: $e')),
      );
    }
  }

  Widget _historyCard(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final item = doc.data();
    final status = (item['approvalStatus'] ?? 'menunggu_verifikasi_admin').toString();
    final isPending = status == 'menunggu_verifikasi_admin';
    final statusColor = status == 'disetujui'
        ? const Color(0xFF438653)
        : status == 'ditolak'
            ? const Color(0xFFC34F4F)
            : const Color(0xFFC18432);
    return Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE5ECE6))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xFFFFEFE8), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFC66B45))),
        const SizedBox(width: 11),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text((item['stockName'] ?? 'Bahan').toString(), style: const TextStyle(color: textColor, fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 3),
          Text('${_qty(item['quantity'])} ${(item['unit'] ?? 'Pcs').toString()} terbuang', style: const TextStyle(color: Color(0xFFC66B45), fontWeight: FontWeight.w800, fontSize: 12)),
        ])),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
         decoration: BoxDecoration(
          color: statusColor.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(20),
        ),
          child: Text(_statusLabel(status), style: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.w800)),
        ),
      ]),
      const Divider(height: 22, color: Color(0xFFE8EEE9)),
      _detail('Alasan', (item['reason'] ?? '-').toString()),
      _detail(
        'Estimasi rugi',
        item['lossValue'] == null
            ? 'Belum ada data harga'
            : _rupiah(item['lossValue']),
      ),
      _detail('Dicatat oleh', (item['recordedByName'] ?? 'Kepala Dapur').toString()),
      if ((item['note'] ?? '').toString().trim().isNotEmpty) _detail('Catatan', item['note'].toString()),
      if (!isPending && (item['verifiedByName'] ?? '').toString().isNotEmpty)
        _detail('Diverifikasi oleh', item['verifiedByName'].toString()),
      if ((item['adminNote'] ?? '').toString().trim().isNotEmpty)
        _detail('Catatan Admin', item['adminNote'].toString()),
      if (item['verifiedAt'] != null) _detail('Waktu verifikasi', _date(item['verifiedAt'])),
      const SizedBox(height: 8),
      Row(children: [const Icon(Icons.access_time_rounded, size: 14, color: muted), const SizedBox(width: 5), Text(_date(item['createdAt']), style: const TextStyle(color: muted, fontSize: 10))]),
      if (isPending) ...[
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: OutlinedButton.icon(
            onPressed: () => _verifyWaste(doc, false),
            icon: const Icon(Icons.close_rounded, size: 17),
            label: const Text('Tolak'),
            style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFC34F4F), side: const BorderSide(color: Color(0xFFE7B7B7)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))),
          )),
          const SizedBox(width: 9),
          Expanded(child: ElevatedButton.icon(
            onPressed: () => _verifyWaste(doc, true),
            icon: const Icon(Icons.check_rounded, size: 17),
            label: const Text('Setujui'),
            style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))),
          )),
        ]),
      ],
    ]),
  );
  }

  Widget _detail(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 95, child: Text(label, style: const TextStyle(color: muted, fontSize: 11))),
      Expanded(child: Text(value, style: const TextStyle(color: textColor, fontSize: 11, fontWeight: FontWeight.w600))),
    ]),
  );

  Widget _empty() => Container(
    padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 20),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
    child: const Column(children: [
      Icon(Icons.delete_sweep_outlined, size: 42, color: Color(0xFFB7C5BA)),
      SizedBox(height: 10),
      Text('Belum ada riwayat waste', style: TextStyle(color: textColor, fontWeight: FontWeight.w800)),
      SizedBox(height: 4),
      Text('Pencatatan waste dari Kepala Dapur akan muncul di sini.', textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 11)),
    ]),
  );
}
