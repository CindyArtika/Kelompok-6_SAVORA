import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class LabaRugiAdmin extends StatefulWidget {
  const LabaRugiAdmin({super.key});

  @override
  State<LabaRugiAdmin> createState() => _LabaRugiAdminState();
}

class _LabaRugiAdminState extends State<LabaRugiAdmin> {
  static const Color primary = Color(0xFF143C2D);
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

  // Waste memakai createdAt dari riwayat stok, bukan field date transaksi.
  DateTime _wasteDateOf(Map<String, dynamic> data) {
    final value = data['createdAt'];
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.now();
  }

  double _wasteAmount(Map<String, dynamic> data) {
    final value = data['lossValue'];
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

  String? imagePath = initial?['gambar']?.toString();
  bool isPickingImage = false;

  Future<void> pickTransactionImage(
      StateSetter setSheetState,
      ) async {
    try {
      final picker = ImagePicker();

      final XFile? pickedFile = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1600,
      );

      if (pickedFile == null) return;

      final file = File(pickedFile.path);
      final size = await file.length();

      if (size > 5 * 1024 * 1024) {
        if (mounted) {
          _message('Ukuran foto maksimal 5 MB.');
        }
        return;
      }

      setSheetState(() {
        isPickingImage = true;
      });

      final directory = await getApplicationDocumentsDirectory();

      final imageDirectory = Directory(
        '${directory.path}/bukti_transaksi',
      );

      if (!await imageDirectory.exists()) {
        await imageDirectory.create(recursive: true);
      }

      final fileName =
          'bukti_${DateTime.now().millisecondsSinceEpoch}.jpg';

      final savedFile = await file.copy(
        '${imageDirectory.path}/$fileName',
      );

      setSheetState(() {
        imagePath = savedFile.path;
        isPickingImage = false;
      });
    } catch (e) {
      setSheetState(() {
        isPickingImage = false;
      });

      if (mounted) {
        _message('Gagal memilih foto: $e');
      }
    }
  }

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
                      initialValue: category,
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

                    const SizedBox(height: 16),

                    _fieldLabel('Bukti Transaksi (opsional)'),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAF8),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: const Color(0xFFE1E8E2),
                        ),
                      ),
                      child: Column(
                        children: [
                          if (imagePath != null && File(imagePath!).existsSync())
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.file(
                                File(imagePath!),
                                height: 170,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            )
                          else
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 18),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.receipt_long_outlined,
                                    size: 42,
                                    color: Color(0xFF27804B),
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    'Belum ada foto bukti transaksi',
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          const SizedBox(height: 12),

                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: isPickingImage
                                  ? null
                                  : () => pickTransactionImage(setSheetState),
                              icon: isPickingImage
                                  ? const SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                                  : const Icon(Icons.add_photo_alternate_outlined),
                              label: Text(
                                imagePath == null
                                    ? 'Tambah Foto Bukti'
                                    : 'Ganti Foto Bukti',
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: primary,
                                side: const BorderSide(color: primary),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),

                          if (imagePath != null)
                            TextButton.icon(
                              onPressed: () {
                                setSheetState(() {
                                  imagePath = null;
                                });
                              },
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Hapus Foto'),
                              style: TextButton.styleFrom(
                                foregroundColor: expenseColor,
                              ),
                            ),
                        ],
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
                            'gambar': imagePath,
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
                            if (!mounted || !sheetContext.mounted) return;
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

  // Tunggu animasi bottom sheet selesai sebelum menghapus controller.
  await Future<void>.delayed(
    const Duration(milliseconds: 400),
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

  Future<void> _chooseCustomRange() async {
    final picked = await showDateRangePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime(2100), initialDateRange: _customStart != null && _customEnd != null ? DateTimeRange(start: _customStart!, end: _customEnd!) : null);
    if (picked != null) setState(() { _period = 'Pilih tanggal'; _customStart = picked.start; _customEnd = picked.end; });
  }

  void _message(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, backgroundColor: primary));

  String _formatDate(DateTime date) => '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: primary,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    return Column(children: [
      _adminHeader(),
      _pageHeader(),
      Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(stream: _stream, builder: (context, snapshot) {
        if (snapshot.hasError) return _stateMessage(Icons.cloud_off_outlined, 'Gagal memuat transaksi', 'Periksa koneksi dan izin Firestore.\n${snapshot.error}');
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: primary));
        final docs = _filtered(snapshot.data?.docs ?? []);
        final income = docs
            .where((d) => d.data()['type'] == 'income')
            .fold<double>(0, (total, d) => total + _amount(d.data()));

        final expense = docs
            .where((d) => d.data()['type'] == 'expense')
            .fold<double>(0, (total, d) => total + _amount(d.data()));
        final profit = income - expense;
        final margin = income == 0 ? 0.0 : profit / income * 100;
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          // Riwayat waste dibaca terpisah dan tidak dimasukkan ke total pengeluaran,
          // karena biaya pembelian bahan baku sudah dicatat pada transaksi keuangan.
          stream: FirebaseFirestore.instance
              .collectionGroup('riwayat_stok')
              .where('type', isEqualTo: 'waste')
              .snapshots(),
          builder: (context, wasteSnapshot) {
            // Jangan menganggap data kosong ketika pembacaan Waste gagal.
            // Perhitungan hanya dilakukan setelah stream berhasil dimuat.
            final approvedWaste = wasteSnapshot.hasError
                ? <QueryDocumentSnapshot<Map<String, dynamic>>>[]
                : (wasteSnapshot.data?.docs ?? []).where((doc) {
                    final data = doc.data();
                    if ((data['approvalStatus'] ?? '').toString() !=
                        'disetujui') {
                      return false;
                    }
                    final date = _wasteDateOf(data);
                    final start = _rangeStart;
                    final end = _rangeEnd;
                    return (start == null || !date.isBefore(start)) &&
                        (end == null || date.isBefore(end));
                  }).toList();

            final approvedWasteLoss = approvedWaste.fold<double>(
              0,
              (total, doc) => total + _wasteAmount(doc.data()),
            );

            return RefreshIndicator(
              color: primary,
              onRefresh: () async {
                await _transactions.get(const GetOptions(source: Source.server));
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                children: [
                  _periodSelector(),
                  const SizedBox(height: 16),
                  _profitCard(profit, margin),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: _summaryCard('Pendapatan', income, incomeColor, Icons.trending_up_rounded)),
                    const SizedBox(width: 10),
                    Expanded(child: _summaryCard('Pengeluaran', expense, expenseColor, Icons.trending_down_rounded)),
                  ]),
                  const SizedBox(height: 16),
                  _approvedWasteCard(
                    approvedWasteLoss,
                    approvedWaste.length,
                    isLoading:
                        wasteSnapshot.connectionState == ConnectionState.waiting,
                    errorMessage: wasteSnapshot.hasError
                        ? 'Gagal memuat data. Periksa koneksi dan izin Firestore.'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  _sectionTitle('Grafik Keuangan', 'Pendapatan vs Pengeluaran'),
                  const SizedBox(height: 12),
                  _chart(docs),
                  const SizedBox(height: 20),
                  _sectionTitle('Rincian Transaksi', '${docs.length} transaksi'),
                  const SizedBox(height: 10),
                  _transactionFilters(),
                  const SizedBox(height: 10),
                  if (docs.isEmpty)
                    _stateMessage(Icons.receipt_long_outlined, 'Belum ada transaksi', 'Tambahkan pendapatan atau pengeluaran secara manual.')
                  else
                    ...docs.map(_transactionTile),
                ],
              ),
            );
          },
        );
      }))
    ]);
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
                      'Admin Laba Rugi',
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

  Widget _pageHeader() => Container(color: Colors.white, padding: const EdgeInsets.fromLTRB(18, 17, 18, 15), child: Row(children: [Container(width: 42, height: 42, decoration: BoxDecoration(color: const Color(0xFFE1F0DE), borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.account_balance_wallet_outlined, color: primary)), const SizedBox(width: 12), const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Laba & Rugi', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: primary)), Text('Kelola laporan keuangan SAVORA', style: TextStyle(fontSize: 12, color: muted))])), IconButton(onPressed: () => _showTransactionForm(), icon: const Icon(Icons.add_circle, color: primary, size: 30), tooltip: 'Tambah transaksi') ]));

  Widget _periodSelector() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Periode laporan', style: TextStyle(fontWeight: FontWeight.w800, color: primary)), const SizedBox(height: 9), SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: ['Hari ini', 'Minggu ini', 'Bulan ini', 'Semua', 'Pilih tanggal'].map((p) => Padding(padding: const EdgeInsets.only(right: 7), child: ChoiceChip(label: Text(p), selected: _period == p, onSelected: (_) { if (p == 'Pilih tanggal') { _chooseCustomRange(); } else { setState(() => _period = p); } }, selectedColor: const Color(0xFFDCEBDD), labelStyle: TextStyle(color: _period == p ? primary : muted, fontWeight: FontWeight.w600)))).toList()))]);

  Widget _profitCard(double profit, double margin) => Container(padding: const EdgeInsets.all(19), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF143C2D), Color(0xFF286047)]), borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: primary.withValues(alpha: .15), blurRadius: 14, offset: const Offset(0, 6))]), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('LABA / RUGI BERSIH', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)), const SizedBox(height: 8), Text(_rupiah(profit), style: const TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w900)), const SizedBox(height: 12), Row(children: [Icon(profit >= 0 ? Icons.trending_up : Icons.trending_down, color: Colors.white70, size: 17), const SizedBox(width: 5), Text(profit >= 0 ? 'Usaha memperoleh laba' : 'Pengeluaran melebihi pendapatan', style: const TextStyle(color: Colors.white70, fontSize: 11)), const Spacer(), Text('Margin ${margin.toStringAsFixed(1)}%', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12))]) ]));

  Widget _summaryCard(String title, double amount, Color color, IconData icon) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFEAF0EA))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: color, size: 21), const SizedBox(height: 9), Text(title, style: const TextStyle(color: muted, fontSize: 11)), const SizedBox(height: 4), FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(_rupiah(amount), style: TextStyle(color: color, fontSize: 17, fontWeight: FontWeight.w800)))]));

  Widget _sectionTitle(String title, String trailing) => Row(children: [Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: primary))), Text(trailing, style: const TextStyle(fontSize: 11, color: muted))]);


  Widget _approvedWasteCard(
    double totalLoss,
    int recordCount, {
    required bool isLoading,
    String? errorMessage,
  }) => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF8F0),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF2E3D1)),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFFFFE9D2),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(
                Icons.delete_outline_rounded,
                color: Color(0xFFB66A2C),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Waste Disetujui Admin',
                    style: TextStyle(
                      color: primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    errorMessage != null
                        ? 'Data Waste belum dapat ditampilkan.'
                        : isLoading
                            ? 'Memuat data waste...'
                            : '$recordCount laporan disetujui',
                    style: TextStyle(
                      color: errorMessage != null ? expenseColor : muted,
                      fontSize: 11,
                    ),
                  ),
                  if (errorMessage != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      errorMessage,
                      style: const TextStyle(
                        color: expenseColor,
                        fontSize: 10,
                      ),
                    ),
                  ],
                  const SizedBox(height: 3),
                  const Text(
                    'Informasi saja — tidak ditambahkan ke pengeluaran agar tidak terhitung dua kali.',
                    style: TextStyle(
                      color: Color(0xFF9A704E),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              errorMessage != null || isLoading ? '—' : _rupiah(totalLoss),
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: Color(0xFFB66A2C),
                fontSize: 14,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      );

  
    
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


  void _showTransactionDetail(Map<String, dynamic> data) {
    final income = data['type'] == 'income';
    final imagePath = data['gambar']?.toString();

    final hasImage = imagePath != null &&
        imagePath.isNotEmpty &&
        File(imagePath).existsSync();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          initialChildSize: 0.82,
          minChildSize: 0.55,
          maxChildSize: 0.95,
          builder: (context, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: Color(0xFFF7FAF7),
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(30),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    // HEADER
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 13, 20, 10),
                      child: Column(
                        children: [
                          Container(
                            width: 42,
                            height: 5,
                            decoration: BoxDecoration(
                              color: const Color(0xFFD6DED8),
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          const SizedBox(height: 17),
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Detail Transaksi',
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w900,
                                    color: primary,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () =>
                                    Navigator.pop(sheetContext),
                                icon: const Icon(Icons.close_rounded),
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: primary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // KONTEN
                    Expanded(
                      child: ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(
                          20, 5, 20, 25,
                        ),
                        children: [
                          // KARTU NOMINAL
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: primary,
                              borderRadius: BorderRadius.circular(23),
                              boxShadow: [
                                BoxShadow(
                                  color: primary.withValues(alpha: 0.13),
                                  blurRadius: 18,
                                  offset: const Offset(0, 7),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 45,
                                      height: 45,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.13,
                                        ),
                                        borderRadius:
                                        BorderRadius.circular(14),
                                      ),
                                      child: Icon(
                                        income
                                            ? Icons.south_west_rounded
                                            : Icons.north_east_rounded,
                                        color: Colors.white,
                                        size: 24,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Column(
                                      crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          income
                                              ? 'PENDAPATAN'
                                              : 'PENGELUARAN',
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 1.2,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          (data['category'] ??
                                              'Tanpa kategori')
                                              .toString(),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 23),
                                const Text(
                                  'Total transaksi',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '${income ? '+' : '-'}${_rupiah(_amount(data))}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 29,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 22),

                          const Text(
                            'Informasi Transaksi',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: primary,
                            ),
                          ),

                          const SizedBox(height: 11),

                          // INFORMASI
                          Container(
                            padding: const EdgeInsets.all(15),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(19),
                            ),
                            child: Column(
                              children: [
                                _detailInfoTile(
                                  Icons.swap_horiz_rounded,
                                  'Jenis transaksi',
                                  income ? 'Pendapatan' : 'Pengeluaran',
                                ),
                                const Divider(
                                  height: 22,
                                  color: Color(0xFFEEF2EE),
                                ),
                                _detailInfoTile(
                                  Icons.calendar_month_rounded,
                                  'Tanggal',
                                  _formatDate(_dateOf(data)),
                                ),
                                const Divider(
                                  height: 22,
                                  color: Color(0xFFEEF2EE),
                                ),
                                _detailInfoTile(
                                  Icons.notes_rounded,
                                  'Keterangan',
                                  (data['description'] ?? '-').toString()
                                      .trim()
                                      .isEmpty
                                      ? '-'
                                      : data['description'].toString(),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 22),

                          // BUKTI TRANSAKSI
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Bukti Transaksi',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: primary,
                                  ),
                                ),
                              ),
                              if (hasImage)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE4F3E6),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Text(
                                    'Tersedia',
                                    style: TextStyle(
                                      color: Color(0xFF27804B),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                            ],
                          ),

                          const SizedBox(height: 11),

                          if (hasImage)
                            InkWell(
                              onTap: () => _openReceiptImage(imagePath),
                              borderRadius: BorderRadius.circular(19),
                              child: Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(19),
                                ),
                                child: Column(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(13),
                                      child: Image.file(
                                        File(imagePath),
                                        width: double.infinity,
                                        height: 230,
                                        fit: BoxFit.cover,
                                        errorBuilder: (
                                            context,
                                            error,
                                            stackTrace,
                                            ) {
                                          return const SizedBox(
                                            height: 180,
                                            child: Center(
                                              child: Text(
                                                'Foto tidak dapat ditampilkan',
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    const Row(
                                      mainAxisAlignment:
                                      MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.zoom_in_rounded,
                                          color: primary,
                                          size: 18,
                                        ),
                                        SizedBox(width: 6),
                                        Text(
                                          'Ketuk foto untuk memperbesar',
                                          style: TextStyle(
                                            color: primary,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                  ],
                                ),
                              ),
                            )
                          else
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                vertical: 30,
                                horizontal: 15,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(19),
                                border: Border.all(
                                  color: const Color(0xFFE8EEE9),
                                ),
                              ),
                              child: const Column(
                                children: [
                                  Icon(
                                    Icons.receipt_long_outlined,
                                    size: 43,
                                    color: Color(0xFF9AA89D),
                                  ),
                                  SizedBox(height: 10),
                                  Text(
                                    'Belum ada bukti transaksi',
                                    style: TextStyle(
                                      color: primary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'Transaksi ini tidak memiliki foto bukti.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          const SizedBox(height: 20),

                          SizedBox(
                            height: 50,
                            child: ElevatedButton.icon(
                              onPressed: () =>
                                  Navigator.pop(sheetContext),
                              icon: const Icon(Icons.check_circle_outline),
                              label: const Text('Selesai'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _detailInfoTile(
      IconData icon,
      String title,
      String value,
      ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFFEAF3EA),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(
            icon,
            color: primary,
            size: 18,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: muted,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  color: primary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }


  void _openReceiptImage(String imagePath) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(12),
          child: Stack(
            alignment: Alignment.topRight,
            children: [
              Center(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4,
                  child: Image.file(
                    File(imagePath),
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return const Text(
                        'Foto tidak dapat dibuka.',
                        style: TextStyle(color: Colors.white),
                      );
                    },
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(dialogContext),
                icon: const Icon(
                  Icons.close_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
            ],
          ),
        );
      },
    );
  }


  Widget _transactionTile(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final data = doc.data();
    final income = data['type'] == 'income';
    final color = income ? incomeColor : expenseColor;

    final imagePath = data['gambar']?.toString();
    final hasImage = imagePath != null &&
        imagePath.isNotEmpty &&
        File(imagePath).existsSync();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: const Color(0xFFEDF1ED),
        ),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.035),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(19),
        child: InkWell(
          onTap: () => _showTransactionDetail(data),
          borderRadius: BorderRadius.circular(19),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(
                    income
                        ? Icons.south_west_rounded
                        : Icons.north_east_rounded,
                    color: color,
                    size: 23,
                  ),
                ),

                const SizedBox(width: 13),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (data['category'] ?? 'Tanpa kategori').toString(),
                        style: const TextStyle(
                          color: primary,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        (data['description'] ?? '-').toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: muted,
                          fontSize: 11,
                        ),
                      ),

                      const SizedBox(height: 7),

                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 12,
                            color: muted,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _formatDate(_dateOf(data)),
                            style: const TextStyle(
                              color: muted,
                              fontSize: 10,
                            ),
                          ),

                          if (hasImage) ...[
                            const SizedBox(width: 10),
                            const Icon(
                              Icons.image_outlined,
                              size: 13,
                              color: incomeColor,
                            ),
                            const SizedBox(width: 3),
                            const Text(
                              'Bukti foto',
                              style: TextStyle(
                                color: incomeColor,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${income ? '+' : '-'}${_rupiah(_amount(data))}',
                        style: TextStyle(
                          color: color,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(height: 9),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 13,
                      color: Color(0xFF9AA89D),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stateMessage(IconData icon, String title, String subtitle) => Container(margin: const EdgeInsets.symmetric(vertical: 20), padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)), child: Column(children: [Icon(icon, size: 38, color: muted), const SizedBox(height: 10), Text(title, style: const TextStyle(color: primary, fontWeight: FontWeight.w800)), const SizedBox(height: 5), Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 12))]));
}
