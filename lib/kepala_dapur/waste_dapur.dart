import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tubes_pemmob/services/stock_firestore_service.dart';

class WasteDapurPage extends StatefulWidget {
  const WasteDapurPage({super.key});

  @override
  State<WasteDapurPage> createState() => _WasteDapurPageState();
}

class _WasteDapurPageState extends State<WasteDapurPage> {
  static const Color primary = Color(0xFF143C2D);
  static const Color background = Color(0xFFF2F6F2);
  static const Color muted = Color(0xFF758078);
  static const List<String> _reasons = [
    'Kedaluwarsa',
    'Rusak',
    'Tumpah',
    'Sisa Produksi',
    'Kontaminasi',
    'Lainnya',
  ];

  final _quantityController = TextEditingController();
  final _noteController = TextEditingController();
  String? _selectedStockId;
  String _selectedReason = _reasons.first;
  bool _saving = false;
  bool _showHistory = false;

  @override
  void dispose() {
    _quantityController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String _formatNumber(dynamic value) {
    final number = value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
    return number == number.roundToDouble()
        ? number.toInt().toString()
        : number.toString();
  }

  Future<void> _saveWaste(Map<String, dynamic> selectedStock) async {
    final quantityText = _quantityController.text.trim().replaceAll(',', '.');
    final quantity = double.tryParse(quantityText);
    if (quantity == null || quantity <= 0) {
      _showMessage('Masukkan jumlah waste yang valid.');
      return;
    }

    final currentStock = (selectedStock['stockQty'] as num?)?.toDouble() ?? 0;
    if (quantity > currentStock) {
      _showMessage('Jumlah waste tidak boleh melebihi stok tersedia.');
      return;
    }

    setState(() => _saving = true);
    try {
      await StockFirestoreService.recordWaste(
        stockId: _selectedStockId!,
        quantity: quantity,
        reason: _selectedReason,
        note: _noteController.text,
      );
      if (!mounted) return;
      _quantityController.clear();
      _noteController.clear();
      setState(() => _selectedReason = _reasons.first);
      _showMessage('Waste berhasil dicatat. Stok diperbarui dan laporan menunggu verifikasi Admin.');
    } catch (error) {
      if (mounted) _showMessage('Gagal mencatat waste: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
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
            _buildHeader(),
            _buildTabSelector(),
            Expanded(
              child: _showHistory ? _buildHistoryPage() : _buildWasteFormPage(),
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildTabSelector() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF1EB),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(child: _tabButton('Catat Waste', false, Icons.edit_note_rounded)),
            const SizedBox(width: 5),
            Expanded(child: _tabButton('Riwayat', true, Icons.history_rounded)),
          ],
        ),
      ),
    );
  }

  Widget _tabButton(String label, bool history, IconData icon) {
    final selected = _showHistory == history;
    return InkWell(
      borderRadius: BorderRadius.circular(11),
      onTap: () => setState(() => _showHistory = history),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? primary : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          boxShadow: selected
              ? [BoxShadow(color: primary.withValues(alpha: 0.14), blurRadius: 7, offset: const Offset(0, 2))]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: selected ? Colors.white : primary),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : primary,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWasteFormPage() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: StockFirestoreService.watchStocks(),
      builder: (context, stockSnapshot) {
        if (stockSnapshot.hasError) {
          return const Center(child: Text('Gagal memuat data stok bahan.'));
        }
        if (!stockSnapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: primary));
        }
        final stocks = stockSnapshot.data!.docs;
        if (stocks.isEmpty) {
          return const Center(child: Text('Belum ada data bahan di stok.'));
        }
        if (_selectedStockId == null || !stocks.any((doc) => doc.id == _selectedStockId)) {
          _selectedStockId = stocks.first.id;
        }
        final selectedDoc = stocks.firstWhere((doc) => doc.id == _selectedStockId);
        final selectedStock = StockFirestoreService.normalize(selectedDoc.data());
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildIntro(),
              const SizedBox(height: 18),
              _buildForm(stocks, selectedStock),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHistoryPage() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
      child: _buildHistory(),
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(8, MediaQuery.of(context).padding.top + 8, 16, 15),
      color: primary,
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          const SizedBox(width: 4),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Catat Waste', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                SizedBox(height: 3),
                Text('Pencatatan bahan terbuang', style: TextStyle(color: Color(0xFFD9E9DC), fontSize: 11)),
              ],
            ),
          ),
          const Icon(Icons.delete_sweep_outlined, color: Color(0xFFACD684), size: 27),
        ],
      ),
    );
  }

  Widget _buildIntro() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4ED),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF4DDCF)),
      ),
      child: const Row(
        children: [
          Icon(Icons.info_outline_rounded, color: Color(0xFFB95C43), size: 25),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Catat bahan yang benar-benar terbuang. Stok langsung berkurang dan laporan menunggu verifikasi Admin.',
              style: TextStyle(color: Color(0xFF765447), fontSize: 12, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildForm(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> stocks,
    Map<String, dynamic> selectedStock,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE3EBE5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Form Pencatatan', style: TextStyle(color: primary, fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          _fieldLabel('Pilih bahan'),
          DropdownButtonFormField<String>(
            initialValue: _selectedStockId,
            isExpanded: true,
            decoration: _inputDecoration('Pilih bahan dari stok'),
            items: stocks.map((doc) {
              final data = doc.data();
              return DropdownMenuItem<String>(
                value: doc.id,
                child: Text((data['name'] ?? 'Bahan').toString(), overflow: TextOverflow.ellipsis),
              );
            }).toList(),
            onChanged: _saving ? null : (value) => setState(() => _selectedStockId = value),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(color: const Color(0xFFEAF3EC), borderRadius: BorderRadius.circular(13)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Stok tersedia', style: TextStyle(color: muted, fontSize: 12)),
                Text('${_formatNumber(selectedStock['stockQty'])} ${selectedStock['unit'] ?? 'Pcs'}', style: const TextStyle(color: primary, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          const SizedBox(height: 15),
          _fieldLabel('Jumlah bahan terbuang'),
          TextField(
            controller: _quantityController,
            enabled: !_saving,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: _inputDecoration('Masukkan jumlah').copyWith(suffixText: (selectedStock['unit'] ?? 'Pcs').toString()),
          ),
          const SizedBox(height: 15),
          _fieldLabel('Alasan waste'),
          DropdownButtonFormField<String>(
            initialValue: _selectedReason,
            decoration: _inputDecoration('Pilih alasan'),
            items: _reasons.map((reason) => DropdownMenuItem(value: reason, child: Text(reason))).toList(),
            onChanged: _saving ? null : (value) => setState(() => _selectedReason = value ?? _reasons.first),
          ),
          const SizedBox(height: 15),
          _fieldLabel('Catatan (opsional)'),
          TextField(
            controller: _noteController,
            enabled: !_saving,
            maxLines: 3,
            decoration: _inputDecoration('Tambahkan keterangan jika diperlukan').copyWith(alignLabelWithHint: true),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _saving ? null : () => _saveWaste(selectedStock),
              icon: _saving
                  ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.save_rounded, size: 18),
              label: Text(_saving ? 'Menyimpan...' : 'Simpan Waste'),
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                elevation: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistory() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Riwayat Waste', style: TextStyle(color: primary, fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: StockFirestoreService.watchWasteHistory(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              debugPrint('GAGAL MEMUAT RIWAYAT WASTE: ${snapshot.error}');
              return _emptyHistory(
                'Riwayat gagal dimuat. Detail error:\n${snapshot.error}',
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator(color: primary)));
            }
            final docs = snapshot.data!.docs.toList()
              ..sort((a, b) {
                final aTime = a.data()['createdAt'];
                final bTime = b.data()['createdAt'];
                final aDate = aTime is Timestamp ? aTime.toDate() : DateTime.fromMillisecondsSinceEpoch(0);
                final bDate = bTime is Timestamp ? bTime.toDate() : DateTime.fromMillisecondsSinceEpoch(0);
                return bDate.compareTo(aDate);
              });
            if (docs.isEmpty) return _emptyHistory('Belum ada waste yang dicatat.');
            return Column(
              children: docs.take(20).map((doc) {
                final data = doc.data();
                final createdAt = data['createdAt'];
                final dateLabel = createdAt is Timestamp
                    ? '${createdAt.toDate().day.toString().padLeft(2, '0')}/${createdAt.toDate().month.toString().padLeft(2, '0')}/${createdAt.toDate().year}'
                    : 'Baru saja';
                return Container(
                  margin: const EdgeInsets.only(bottom: 9),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFFE5ECE6))),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(color: const Color(0xFFFFF0E9), borderRadius: BorderRadius.circular(12)),
                        child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFB95C43)),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text((data['stockName'] ?? 'Bahan').toString(), style: const TextStyle(color: primary, fontWeight: FontWeight.w800, fontSize: 13)),
                            const SizedBox(height: 4),
                            Text('${_formatNumber(data['quantity'])} ${data['unit'] ?? ''} • ${data['reason'] ?? '-'}', style: const TextStyle(color: muted, fontSize: 11)),
                            
                            if ((data['note'] ?? '').toString().trim().isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(data['note'].toString(), style: const TextStyle(color: muted, fontSize: 11)),
                            ],
                            const SizedBox(height: 4),
                            Text('$dateLabel • ${data['recordedByName'] ?? 'Kepala Dapur'}', style: const TextStyle(color: muted, fontSize: 10)),
                          ],
                        ),
                      ),
                      _buildWasteStatus(data['approvalStatus']),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildWasteStatus(dynamic rawStatus) {
    final status = (rawStatus ?? 'menunggu_verifikasi_admin').toString();

    final bool approved = status == 'disetujui_admin';
    final bool rejected = status == 'ditolak_admin';
    final Color color = approved
        ? const Color(0xFF397A4A)
        : rejected
            ? const Color(0xFFB94B45)
            : const Color(0xFF9A6A20);
    final Color fill = approved
        ? const Color(0xFFEAF5EC)
        : rejected
            ? const Color(0xFFFFEEEE)
            : const Color(0xFFFFF5E5);
    final IconData icon = approved
        ? Icons.check_circle_rounded
        : rejected
            ? Icons.cancel_rounded
            : Icons.schedule_rounded;
    final String label = approved
        ? 'Disetujui'
        : rejected
            ? 'Ditolak'
            : 'Menunggu Admin';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 13),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 9,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyHistory(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFFE5ECE6))),
      child: Text(message, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 12)),
    );
  }

  Widget _fieldLabel(String label) => Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Text(label, style: const TextStyle(color: primary, fontSize: 12, fontWeight: FontWeight.w700)),
      );

  InputDecoration _inputDecoration(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: const Color(0xFFFAFCFA),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFDCE5DE))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFDCE5DE))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: primary, width: 1.4)),
      );
}
