import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:tubes_pemmob/services/firestore_services.dart';

class StockAdjustmentAdmin extends StatefulWidget {
  final String mode;

  const StockAdjustmentAdmin({super.key, required this.mode});

  @override
  State<StockAdjustmentAdmin> createState() => _StockAdjustmentAdminState();
}

class _StockAdjustmentAdminState extends State<StockAdjustmentAdmin> {
  static const Color primary = Color(0xFF143C2D);
  static const Color background = Color(0xFFF4F8F5);
  static const Color muted = Color(0xFF758078);

  final FirestoreService _service = FirestoreService();
  final TextEditingController _quantityController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  String? _selectedId;
  String _reason = 'Kedaluwarsa';
  bool _saving = false;

  bool get _isOpname => widget.mode == 'opname';

  @override
  void dispose() {
    _quantityController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  double _number(String value) =>
      double.tryParse(value.trim().replaceAll(',', '.')) ?? -1;

  void _message(String value, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(value),
        backgroundColor: error ? const Color(0xFFB94A45) : primary,
        behavior: SnackBarBehavior.floating,
      ));
  }

  Future<void> _submit(Map<String, dynamic> item) async {
    final quantity = _number(_quantityController.text);
    if (quantity < 0 || (!_isOpname && quantity == 0)) {
      _message(
        _isOpname
            ? 'Masukkan jumlah fisik yang valid.'
            : 'Jumlah waste harus lebih dari 0.',
        error: true,
      );
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    final name = user?.displayName?.trim();
    final performer = (name == null || name.isEmpty) ? 'Admin' : name;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_isOpname ? 'Konfirmasi Opname' : 'Konfirmasi Waste'),
        content: Text(_isOpname
            ? 'Stok ${item['name']} akan disesuaikan menjadi $quantity ${item['unit'] ?? ''}. Lanjutkan?'
            : 'Stok ${item['name']} akan dikurangi $quantity ${item['unit'] ?? ''}. Lanjutkan?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: primary),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Konfirmasi'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);
    try {
      if (_isOpname) {
        await _service.catatOpname(
          id: item['id'] as String,
          quantityPhysical: quantity,
          performedBy: performer,
          performedByUid: user?.uid,
          catatan: _noteController.text.trim(),
        );
      } else {
        await _service.catatWaste(
          id: item['id'] as String,
          quantity: quantity,
          reason: _reason,
          performedBy: performer,
          performedByUid: user?.uid,
          catatan: _noteController.text.trim(),
        );
      }
      if (!mounted) return;
      _message(_isOpname
          ? 'Stok berhasil diperbarui melalui opname.'
          : 'Waste berhasil dicatat dan stok diperbarui.');
      Navigator.pop(context);
    } catch (e) {
      _message('Gagal menyimpan: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _isOpname ? 'Stok Opname' : 'Catat Waste';
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _service.streamBahan(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Data bahan gagal dimuat.'));
          }
          if (!snapshot.hasData) {
            return const Center(
                child: CircularProgressIndicator(color: primary));
          }

          final items = snapshot.data!.docs
              .map((doc) => <String, dynamic>{...doc.data(), 'id': doc.id})
              .toList()
            ..sort((a, b) => (a['name'] ?? '')
                .toString()
                .compareTo((b['name'] ?? '').toString()));

          if (items.isEmpty) {
            return const Center(child: Text('Belum ada data bahan.'));
          }

          final selectedItems =
              items.where((e) => e['id'] == _selectedId).toList();
          final Map<String, dynamic>? selected =
              selectedItems.isEmpty ? null : selectedItems.first;

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isOpname
                          ? 'Sesuaikan stok fisik'
                          : 'Catat bahan terbuang',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _isOpname
                          ? 'Masukkan hasil perhitungan fisik. Sistem akan menghitung selisih dari stok saat ini.'
                          : 'Pilih bahan, masukkan jumlah yang terbuang, lalu tentukan alasannya.',
                      style: const TextStyle(color: muted, height: 1.4),
                    ),
                    const SizedBox(height: 20),
                    DropdownButtonFormField<String>(
                      initialValue: selected == null ? null : _selectedId,
                      decoration: const InputDecoration(
                        labelText: 'Pilih bahan',
                        border: OutlineInputBorder(),
                      ),
                      items: items
                          .map((item) => DropdownMenuItem<String>(
                                value: item['id'] as String,
                                child: Text(
                                  (item['name'] ?? 'Bahan').toString(),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ))
                          .toList(),
                      onChanged: _saving
                          ? null
                          : (value) => setState(() {
                                _selectedId = value;
                                _quantityController.clear();
                              }),
                    ),
                    if (selected != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF3EC),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Stok sistem saat ini',
                                style: TextStyle(color: muted)),
                            Text(
                              '${selected['stockQty'] ?? 0} ${selected['unit'] ?? ''}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _quantityController,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                          labelText: _isOpname
                              ? 'Jumlah fisik hasil hitung'
                              : 'Jumlah bahan terbuang',
                          hintText: 'Masukkan jumlah',
                          suffixText: selected['unit']?.toString(),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      if (!_isOpname) ...[
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          initialValue: _reason,
                          decoration: const InputDecoration(
                            labelText: 'Alasan waste',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            'Kedaluwarsa',
                            'Rusak',
                            'Tumpah',
                            'Sisa Produksi',
                            'Kontaminasi',
                            'Lainnya',
                          ]
                              .map((v) => DropdownMenuItem(
                                    value: v,
                                    child: Text(v),
                                  ))
                              .toList(),
                          onChanged: _saving
                              ? null
                              : (v) => setState(
                                  () => _reason = v ?? 'Kedaluwarsa'),
                        ),
                      ],
                      const SizedBox(height: 16),
                      TextField(
                        controller: _noteController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Catatan (opsional)',
                          border: OutlineInputBorder(),
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _saving ? null : () => _submit(selected),
                          style: FilledButton.styleFrom(
                            backgroundColor: primary,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                          ),
                          icon: _saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Icon(_isOpname
                                  ? Icons.fact_check_outlined
                                  : Icons.delete_sweep_outlined),
                          label: Text(_saving
                              ? 'Menyimpan...'
                              : (_isOpname
                                  ? 'Simpan Opname'
                                  : 'Simpan Waste')),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
