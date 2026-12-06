import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Halaman pencatatan Laba & Rugi Admin SAVORA.
/// Collection Firestore: financial_transactions
/// Dokumen: type (income/expense), amount (number), category (string),
/// description (string), date (Timestamp), createdAt (Timestamp).
class LabaRugiAdmin extends StatefulWidget {
  const LabaRugiAdmin({super.key});

  @override
  State<LabaRugiAdmin> createState() => _LabaRugiAdminState();
}

class _LabaRugiAdminState extends State<LabaRugiAdmin> {
  static const Color primary = Color(0xFF143C2D);
  static const Color background = Color(0xFFF4F8F5);
  static const Color muted = Color(0xFF758078);
  static const Color incomeColor = Color(0xFF27804B);
  static const Color expenseColor = Color(0xFFC75A48);

  final CollectionReference<Map<String, dynamic>> _transactions =
      FirebaseFirestore.instance.collection('financial_transactions');

  String _period = 'Bulan ini';
  DateTime? _customStart;
  DateTime? _customEnd;
  String _typeFilter = 'Semua';

  DateTime _startOfDay(DateTime date) => DateTime(date.year, date.month, date.day);

  DateTime? get _rangeStart {
    final now = DateTime.now();
    switch (_period) {
      case 'Hari ini':
        return _startOfDay(now);
      case 'Minggu ini':
        return _startOfDay(now.subtract(Duration(days: now.weekday - 1)));
      case 'Bulan ini':
        return DateTime(now.year, now.month);
      case 'Pilih tanggal':
        return _customStart;
      default:
        return null;
    }
  }

  DateTime? get _rangeEnd {
    final now = DateTime.now();
    switch (_period) {
      case 'Hari ini':
        return _startOfDay(now).add(const Duration(days: 1));
      case 'Minggu ini':
        return _startOfDay(now.subtract(Duration(days: now.weekday - 1)))
            .add(const Duration(days: 7));
      case 'Bulan ini':
        return DateTime(now.year, now.month + 1);
      case 'Pilih tanggal':
        return _customEnd == null ? null : _startOfDay(_customEnd!).add(const Duration(days: 1));
      default:
        return null;
    }
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> get _stream => _transactions
      .orderBy('date', descending: true)
      .snapshots();

  String _rupiah(num value) {
    final digits = value.round().toString();
    final out = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      out.write(digits[i]);
      final remaining = digits.length - i - 1;
      if (remaining > 0 && remaining % 3 == 0) out.write('.');
    }
    return 'Rp ${out.toString()}';
  }

  DateTime _dateOf(Map<String, dynamic> data) {
    final value = data['date'];
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.now();
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _filtered(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    return docs.where((doc) {
      final data = doc.data();
      final date = _dateOf(data);
      final start = _rangeStart;
      final end = _rangeEnd;
      final inDate = (start == null || !date.isBefore(start)) &&
          (end == null || date.isBefore(end));
      final type = (data['type'] ?? '').toString();
      final inType = _typeFilter == 'Semua' ||
          (_typeFilter == 'Pendapatan' && type == 'income') ||
          (_typeFilter == 'Pengeluaran' && type == 'expense');
      return inDate && inType;
    }).toList();
  }

  double _amount(Map<String, dynamic> data) {
    final value = data['amount'];
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }


Future<void> _showTransactionForm({
  String? id,
  Map<String, dynamic>? initial,
}) async {
  final formKey = GlobalKey<FormState>();

  String type = (initial?['type'] ?? 'income').toString();
  String category = (initial?['category'] ?? 'Penjualan').toString();

  DateTime date =
      initial == null ? DateTime.now() : _dateOf(initial);

  final amountController = TextEditingController(
    text: initial == null
        ? ''
        : _amount(initial).toStringAsFixed(0),
  );

  final descriptionController = TextEditingController(
    text: (initial?['description'] ?? '').toString(),
  );

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheetState) {
          final categories = type == 'income'
              ? ['Penjualan', 'Pendapatan lainnya']
              : [
                  'Bahan baku',
                  'Operasional',
                  'Gaji',
                  'Sewa',
                  'Listrik & Air',
                  'Transportasi',
                  'Lainnya',
                ];

          if (!categories.contains(category)) {
            category = categories.first;
          }

          return Container(
            padding: EdgeInsets.fromLTRB(
              20,
              22,
              20,
              MediaQuery.of(context).viewInsets.bottom + 22,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(26),
              ),
            ),
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.black12,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    Text(
                      id == null
                          ? 'Tambah Transaksi'
                          : 'Ubah Transaksi',
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: primary,
                      ),
                    ),

                    const SizedBox(height: 16),

                    const Text(
                      'Jenis transaksi',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),

                    Row(
                      children: [
                        Expanded(
                          child: _typeChoice(
                            'income',
                            'Pendapatan',
                            type,
                            (v) {
                              setSheetState(() {
                                type = v;
                                category = v == 'income'
                                    ? 'Penjualan'
                                    : 'Bahan baku';
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _typeChoice(
                            'expense',
                            'Pengeluaran',
                            type,
                            (v) {
                              setSheetState(() {
                                type = v;
                                category = 'Bahan baku';
                              });
                            },
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    _fieldLabel('Nominal (Rp)'),
                    TextFormField(
                      controller: amountController,
                      keyboardType:
                          const TextInputType.numberWithOptions(
                        decimal: false,
                      ),
                      decoration: _inputDecoration(
                        'Contoh: 150000',
                      ),
                      validator: (v) {
                        final n = double.tryParse(
                          (v ?? '')
                              .replaceAll('.', '')
                              .replaceAll(',', ''),
                        );

                        if (n == null || n <= 0) {
                          return 'Masukkan nominal lebih dari 0';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 14),

                    _fieldLabel('Kategori'),
                    DropdownButtonFormField<String>(
                      value: category,
                      decoration: _inputDecoration('Pilih kategori'),
                      items: categories.map((e) {
                        return DropdownMenuItem(
                          value: e,
                          child: Text(e),
                        );
                      }).toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setSheetState(() {
                            category = v;
                          });
                        }
                      },
                    ),

                    const SizedBox(height: 14),

                    _fieldLabel('Tanggal transaksi'),

                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: date,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                        );

                        if (picked != null) {
                          setSheetState(() {
                            date = picked;
                          });
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 15,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: const Color(0xFFE1E8E2),
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.calendar_today_outlined,
                              size: 18,
                              color: primary,
                            ),
                            const SizedBox(width: 10),
                            Text(_formatDate(date)),
                            const Spacer(),
                            const Icon(
                              Icons.keyboard_arrow_down,
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    _fieldLabel('Keterangan (opsional)'),
                    TextFormField(
                      controller: descriptionController,
                      maxLines: 3,
                      decoration: _inputDecoration(
                        'Masukkan keterangan transaksi',
                      ),
                    ),

                    const SizedBox(height: 22),

                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) {
                            return;
                          }

                          final amount = double.parse(
                            amountController.text
                                .replaceAll('.', '')
                                .replaceAll(',', ''),
                          );

                          final transactionData =
                              <String, dynamic>{
                            'type': type,
                            'amount': amount,
                            'category': category,
                            'description':
                                descriptionController.text.trim(),
                            'date': Timestamp.fromDate(date),
                            'updatedAt':
                                FieldValue.serverTimestamp(),
                          };

                          try {
                            if (id == null) {
                              transactionData['createdAt'] =
                                  FieldValue.serverTimestamp();

                              await _transactions.add(
                                transactionData,
                              );
                            } else {
                              await _transactions
                                  .doc(id)
                                  .update(transactionData);
                            }

                            if (!mounted) return;

                            Navigator.pop(sheetContext);

                            _message(
                              id == null
                                  ? 'Transaksi berhasil ditambahkan.'
                                  : 'Transaksi berhasil diperbarui.',
                            );
                          } catch (e) {
                            if (!mounted) return;

                            _message(
                              'Gagal menyimpan transaksi: $e',
                            );
                          }
                        },
                        child: Text(
                          id == null
                              ? 'Simpan Transaksi'
                              : 'Simpan Perubahan',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );

  amountController.dispose();
  descriptionController.dispose();
}


  Widget _typeChoice(String value, String label, String selected, ValueChanged<String> onTap) {
    final active = value == selected;
    final color = value == 'income' ? incomeColor : expenseColor;
    return InkWell(onTap: () => onTap(value), borderRadius: BorderRadius.circular(12), child: Container(padding: const EdgeInsets.symmetric(vertical: 13), decoration: BoxDecoration(color: active ? color.withValues(alpha: .10) : Colors.white, border: Border.all(color: active ? color : const Color(0xFFE1E8E2)), borderRadius: BorderRadius.circular(12)), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(value == 'income' ? Icons.add_circle_outline : Icons.remove_circle_outline, size: 18, color: color), const SizedBox(width: 7), Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700))])));
  }

  Widget _fieldLabel(String text) => Padding(padding: const EdgeInsets.only(bottom: 7), child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: primary)));
  InputDecoration _inputDecoration(String hint) => InputDecoration(hintText: hint, filled: true, fillColor: const Color(0xFFF8FAF8), contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE1E8E2))), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE1E8E2))), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: primary, width: 1.4)));

  Future<void> _delete(String id) async {
    final confirm = await showDialog<bool>(context: context, builder: (context) => AlertDialog(title: const Text('Hapus transaksi?'), content: const Text('Transaksi ini akan dihapus permanen.'), actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')), ElevatedButton(onPressed: () => Navigator.pop(context, true), style: ElevatedButton.styleFrom(backgroundColor: expenseColor, foregroundColor: Colors.white), child: const Text('Hapus'))]));
    if (confirm != true) return;
    try { await _transactions.doc(id).delete(); if (mounted) _message('Transaksi berhasil dihapus.'); } catch (e) { if (mounted) _message('Gagal menghapus transaksi: $e'); }
  }

  Future<void> _chooseCustomRange() async {
    final picked = await showDateRangePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime(2100), initialDateRange: _customStart != null && _customEnd != null ? DateTimeRange(start: _customStart!, end: _customEnd!) : null);
    if (picked != null) setState(() { _period = 'Pilih tanggal'; _customStart = picked.start; _customEnd = picked.end; });
  }

  void _message(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, backgroundColor: primary));

  String _formatDate(DateTime date) => '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      _pageHeader(),
      Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(stream: _stream, builder: (context, snapshot) {
        if (snapshot.hasError) return _stateMessage(Icons.cloud_off_outlined, 'Gagal memuat transaksi', 'Periksa koneksi dan izin Firestore.\n${snapshot.error}');
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: primary));
        final docs = _filtered(snapshot.data?.docs ?? []);
        final income = docs.where((d) => d.data()['type'] == 'income').fold<double>(0, (sum, d) => sum + _amount(d.data()));
        final expense = docs.where((d) => d.data()['type'] == 'expense').fold<double>(0, (sum, d) => sum + _amount(d.data()));
        final profit = income - expense;
        final margin = income == 0 ? 0.0 : profit / income * 100;
        return RefreshIndicator(color: primary, onRefresh: () async { await _transactions.get(const GetOptions(source: Source.server)); }, child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 28), children: [
          _periodSelector(),
          const SizedBox(height: 16),
          _profitCard(profit, margin),
          const SizedBox(height: 12),
          Row(children: [Expanded(child: _summaryCard('Pendapatan', income, incomeColor, Icons.trending_up_rounded)), const SizedBox(width: 10), Expanded(child: _summaryCard('Pengeluaran', expense, expenseColor, Icons.trending_down_rounded))]),
          const SizedBox(height: 20),
          _sectionTitle('Grafik Keuangan', 'Pendapatan vs Pengeluaran'),
          const SizedBox(height: 12),
          _chart(docs),
          const SizedBox(height: 20),
          _sectionTitle('Rincian Transaksi', '${docs.length} transaksi'),
          const SizedBox(height: 10),
          _transactionFilters(),
          const SizedBox(height: 10),
          if (docs.isEmpty) _stateMessage(Icons.receipt_long_outlined, 'Belum ada transaksi', 'Tambahkan pendapatan atau pengeluaran secara manual.' )
          else ...docs.map(_transactionTile),
        ]));
      }))
    ]);
  }

  Widget _pageHeader() => Container(color: Colors.white, padding: const EdgeInsets.fromLTRB(18, 17, 18, 15), child: Row(children: [Container(width: 42, height: 42, decoration: BoxDecoration(color: const Color(0xFFE1F0DE), borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.account_balance_wallet_outlined, color: primary)), const SizedBox(width: 12), const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Laba & Rugi', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: primary)), Text('Kelola laporan keuangan SAVORA', style: TextStyle(fontSize: 12, color: muted))])), IconButton(onPressed: () => _showTransactionForm(), icon: const Icon(Icons.add_circle, color: primary, size: 30), tooltip: 'Tambah transaksi') ]));

  Widget _periodSelector() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Periode laporan', style: TextStyle(fontWeight: FontWeight.w800, color: primary)), const SizedBox(height: 9), SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: ['Hari ini', 'Minggu ini', 'Bulan ini', 'Semua', 'Pilih tanggal'].map((p) => Padding(padding: const EdgeInsets.only(right: 7), child: ChoiceChip(label: Text(p), selected: _period == p, onSelected: (_) { if (p == 'Pilih tanggal') { _chooseCustomRange(); } else { setState(() => _period = p); } }, selectedColor: const Color(0xFFDCEBDD), labelStyle: TextStyle(color: _period == p ? primary : muted, fontWeight: FontWeight.w600)))).toList()))]);

  Widget _profitCard(double profit, double margin) => Container(padding: const EdgeInsets.all(19), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF143C2D), Color(0xFF286047)]), borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: primary.withValues(alpha: .15), blurRadius: 14, offset: const Offset(0, 6))]), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('LABA / RUGI BERSIH', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)), const SizedBox(height: 8), Text(_rupiah(profit), style: const TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w900)), const SizedBox(height: 12), Row(children: [Icon(profit >= 0 ? Icons.trending_up : Icons.trending_down, color: Colors.white70, size: 17), const SizedBox(width: 5), Text(profit >= 0 ? 'Usaha memperoleh laba' : 'Pengeluaran melebihi pendapatan', style: const TextStyle(color: Colors.white70, fontSize: 11)), const Spacer(), Text('Margin ${margin.toStringAsFixed(1)}%', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12))]) ]));

  Widget _summaryCard(String title, double amount, Color color, IconData icon) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFEAF0EA))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: color, size: 21), const SizedBox(height: 9), Text(title, style: const TextStyle(color: muted, fontSize: 11)), const SizedBox(height: 4), FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(_rupiah(amount), style: TextStyle(color: color, fontSize: 17, fontWeight: FontWeight.w800)))]));

  Widget _sectionTitle(String title, String trailing) => Row(children: [Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: primary))), Text(trailing, style: const TextStyle(fontSize: 11, color: muted))]);

  
    
Widget _chart(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
  final daily = <String, List<double>>{};
  final now = DateTime.now();

  for (int i = 6; i >= 0; i--) {
    final d = _startOfDay(now.subtract(Duration(days: i)));
    daily['${d.day}/${d.month}'] = [0, 0];
  }

  for (final doc in docs) {
    final data = doc.data();
    final date = _dateOf(data);
    final key = '${date.day}/${date.month}';

    if (!daily.containsKey(key)) continue;

    final index = data['type'] == 'income' ? 0 : 1;
    daily[key]![index] += _amount(data);
  }

  final maxValue = daily.values.fold<double>(
    0,
    (maximum, values) {
      final localMax =
          values[0] > values[1] ? values[0] : values[1];
      return localMax > maximum ? localMax : maximum;
    },
  );

  return Container(
    padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _legend(incomeColor, 'Pendapatan'),
            const SizedBox(width: 16),
            _legend(expenseColor, 'Pengeluaran'),
          ],
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 145,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: daily.entries.map((entry) {
              final income = entry.value[0];
              final expense = entry.value[1];

              final scale =
                  maxValue == 0 ? 0.0 : 105 / maxValue;

              return Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            width: 9,
                            height: (income * scale).clamp(2, 105),
                            decoration: BoxDecoration(
                              color: incomeColor,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Container(
                            width: 9,
                            height: (expense * scale).clamp(2, 105),
                            decoration: BoxDecoration(
                              color: expenseColor,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      entry.key,
                      style: const TextStyle(
                        fontSize: 9,
                        color: muted,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    ),
  );
}


  Widget _legend(Color color, String label) => Row(children: [Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)), const SizedBox(width: 5), Text(label, style: const TextStyle(fontSize: 10, color: muted))]);

  Widget _transactionFilters() => SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: ['Semua', 'Pendapatan', 'Pengeluaran'].map((v) => Padding(padding: const EdgeInsets.only(right: 7), child: ChoiceChip(label: Text(v), selected: _typeFilter == v, onSelected: (_) => setState(() => _typeFilter = v), selectedColor: const Color(0xFFDCEBDD), labelStyle: TextStyle(color: _typeFilter == v ? primary : muted, fontSize: 11)))).toList()));

  Widget _transactionTile(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data(); final income = data['type'] == 'income'; final color = income ? incomeColor : expenseColor;
    return Container(margin: const EdgeInsets.only(bottom: 9), padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15)), child: Row(children: [Container(width: 40, height: 40, decoration: BoxDecoration(color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(12)), child: Icon(income ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded, color: color)), const SizedBox(width: 11), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text((data['category'] ?? 'Tanpa kategori').toString(), style: const TextStyle(fontWeight: FontWeight.w800, color: primary, fontSize: 13)), const SizedBox(height: 3), Text((data['description'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 11)), const SizedBox(height: 3), Text(_formatDate(_dateOf(data)), style: const TextStyle(color: muted, fontSize: 10))])), const SizedBox(width: 5), Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('${income ? '+' : '-'}${_rupiah(_amount(data))}', style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12)), PopupMenuButton<String>(padding: EdgeInsets.zero, onSelected: (v) { if (v == 'edit') _showTransactionForm(id: doc.id, initial: data); if (v == 'delete') _delete(doc.id); }, itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('Ubah')), PopupMenuItem(value: 'delete', child: Text('Hapus'))], child: const Icon(Icons.more_horiz, color: muted, size: 21))]) ]));
  }

  Widget _stateMessage(IconData icon, String title, String subtitle) => Container(margin: const EdgeInsets.symmetric(vertical: 20), padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)), child: Column(children: [Icon(icon, size: 38, color: muted), const SizedBox(height: 10), Text(title, style: const TextStyle(color: primary, fontWeight: FontWeight.w800)), const SizedBox(height: 5), Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 12))]));
}
