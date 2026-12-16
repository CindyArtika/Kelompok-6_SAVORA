import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel_plus/excel_plus.dart' hide Border;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

enum _RekapPeriod {
  today,
  yesterday,
  last7Days,
  thisMonth,
  lastMonth,
  custom,
}

class RekapKasirPage extends StatefulWidget {
  final Widget header;

  const RekapKasirPage({
    super.key,
    required this.header,
  });

  @override
  State<RekapKasirPage> createState() => _RekapKasirPageState();
}

class _RekapKasirPageState extends State<RekapKasirPage> {
  static const Color primary = Color(0xFF143C2D);
  static const Color green = Color(0xFF27804B);
  static const Color background = Color(0xFFF2F6F2);
  static const Color cardColor = Colors.white;
  static const Color textColor = Color(0xFF17212D);
  static const Color muted = Color(0xFF758078);
  static const Color softGreen = Color(0xFFEAF4EA);

  late final Future<String> _cashierNameFuture;
  bool _isExporting = false;

  _RekapPeriod _selectedPeriod = _RekapPeriod.today;
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    _cashierNameFuture = _loadCashierName();
  }

  Future<String> _loadCashierName() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      throw StateError('Akun kasir belum login. Silakan login kembali.');
    }

    final userSnapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(currentUser.uid)
        .get();

    final profileName = userSnapshot.data()?['nama'];
    final displayName = currentUser.displayName?.trim() ?? '';
    final name = profileName is String && profileName.trim().isNotEmpty
        ? profileName.trim()
        : displayName;

    if (name.isEmpty) {
      throw StateError('Nama kasir tidak ditemukan pada profil pengguna.');
    }
    return name;
  }

  String _formatRupiah(num value) {
    final digits = value.round().toString();
    final result = StringBuffer();

    for (int i = 0; i < digits.length; i++) {
      result.write(digits[i]);
      final remaining = digits.length - i - 1;
      if (remaining > 0 && remaining % 3 == 0) {
        result.write('.');
      }
    }

    return 'Rp${result.toString()}';
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  DateTime? _transactionDate(Map<String, dynamic> data) {
    final value = data['createdAt'] ?? data['date'];

    if (value is Timestamp) return value.toDate().toLocal();
    if (value is DateTime) return value.toLocal();
    if (value is String) return DateTime.tryParse(value)?.toLocal();

    return null;
  }

  bool _isPaidStatus(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
      case 'lunas':
      case 'completed':
      case 'success':
        return true;
      default:
        return false;
    }
  }

  List<Map<String, dynamic>> _itemsFrom(Map<String, dynamic> data) {
    final rawItems = data['items'];
    if (rawItems is! List) return [];

    return rawItems
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  int _totalAmount(Map<String, dynamic> data) {
    final value = data['totalAmount'];
    return value is num ? value.toInt() : int.tryParse('$value') ?? 0;
  }

  int _totalItems(Map<String, dynamic> data) {
    final value = data['totalItems'];
    if (value is num) return value.toInt();

    return _itemsFrom(data).fold<int>(0, (total, item) {
      final quantity = item['quantity'];
      return total + (quantity is num ? quantity.toInt() : 0);
    });
  }

  DateTimeRange _activeRange() {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);

    switch (_selectedPeriod) {
      case _RekapPeriod.today:
        return DateTimeRange(start: todayStart, end: todayEnd);

      case _RekapPeriod.yesterday:
        final yesterday = todayStart.subtract(const Duration(days: 1));
        return DateTimeRange(
          start: yesterday,
          end: DateTime(
            yesterday.year,
            yesterday.month,
            yesterday.day,
            23,
            59,
            59,
            999,
          ),
        );

      case _RekapPeriod.last7Days:
        return DateTimeRange(
          start: todayStart.subtract(const Duration(days: 6)),
          end: todayEnd,
        );

      case _RekapPeriod.thisMonth:
        return DateTimeRange(
          start: DateTime(now.year, now.month, 1),
          end: todayEnd,
        );

      case _RekapPeriod.lastMonth:
        final firstDayThisMonth = DateTime(now.year, now.month, 1);
        final lastDayLastMonth =
            firstDayThisMonth.subtract(const Duration(days: 1));
        return DateTimeRange(
          start: DateTime(
            lastDayLastMonth.year,
            lastDayLastMonth.month,
            1,
          ),
          end: DateTime(
            lastDayLastMonth.year,
            lastDayLastMonth.month,
            lastDayLastMonth.day,
            23,
            59,
            59,
            999,
          ),
        );

      case _RekapPeriod.custom:
        final date = _selectedDate ?? now;
        return DateTimeRange(
          start: DateTime(date.year, date.month, date.day),
          end: DateTime(date.year, date.month, date.day, 23, 59, 59, 999),
        );
    }
  }

  String _activePeriodLabel() {
    final range = _activeRange();

    switch (_selectedPeriod) {
      case _RekapPeriod.today:
        return 'Hari Ini • ${_formatDate(range.start)}';
      case _RekapPeriod.yesterday:
        return 'Kemarin • ${_formatDate(range.start)}';
      case _RekapPeriod.last7Days:
        return '7 Hari Terakhir • ${_formatDate(range.start)} - ${_formatDate(range.end)}';
      case _RekapPeriod.thisMonth:
        return 'Bulan Ini • ${_formatDate(range.start)} - ${_formatDate(range.end)}';
      case _RekapPeriod.lastMonth:
        return 'Bulan Lalu • ${_formatDate(range.start)} - ${_formatDate(range.end)}';
      case _RekapPeriod.custom:
        return 'Tanggal • ${_formatDate(range.start)}';
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? now,
      firstDate: DateTime(2023, 1, 1),
      lastDate: now,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: primary,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: textColor,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && mounted) {
      setState(() {
        _selectedDate = picked;
        _selectedPeriod = _RekapPeriod.custom;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: background,
      child: Column(
        children: [
          widget.header,
          Expanded(
            child: FutureBuilder<String>(
              future: _cashierNameFuture,
              builder: (context, cashierSnapshot) {
                if (cashierSnapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: primary),
                  );
                }

                if (cashierSnapshot.hasError || !cashierSnapshot.hasData) {
                  return _buildMessage(
                    icon: Icons.person_off_outlined,
                    title: 'Data kasir tidak ditemukan',
                    description: cashierSnapshot.error?.toString() ??
                        'Silakan login kembali menggunakan akun kasir.',
                  );
                }

                final cashierName = cashierSnapshot.data!;
                final currentUser = FirebaseAuth.instance.currentUser;
                if (currentUser == null) {
                  return _buildMessage(
                    icon: Icons.person_off_outlined,
                    title: 'Sesi login tidak ditemukan',
                    description: 'Silakan login kembali menggunakan akun kasir.',
                  );
                }
                return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance
                      .collection('orders')
                      .where('cashierUid', isEqualTo: currentUser.uid)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return _buildMessage(
                        icon: Icons.cloud_off_outlined,
                        title: 'Gagal memuat rekap penjualan',
                        description:
                            'Periksa koneksi internet dan aturan akses Firestore.\n${snapshot.error}',
                      );
                    }

                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(color: primary),
                      );
                    }

                    final range = _activeRange();
                    final allOrders = (snapshot.data?.docs ?? []).toList()
                      ..sort((a, b) {
                        final dateA = _transactionDate(a.data()) ?? DateTime(1970);
                        final dateB = _transactionDate(b.data()) ?? DateTime(1970);
                        return dateB.compareTo(dateA);
                      });

                    final paidOrders = allOrders.where((doc) {
                      final data = doc.data();
                      if (!_isPaidStatus((data['status'] ?? '').toString())) {
                        return false;
                      }

                      final date = _transactionDate(data);
                      if (date == null) return false;

                      return !date.isBefore(range.start) &&
                          !date.isAfter(range.end);
                    }).toList();

                    final totalRevenue = paidOrders.fold<int>(
                      0,
                      (total, doc) => total + _totalAmount(doc.data()),
                    );

                    final totalTransactions = paidOrders.length;

                    final totalDrinksSold = paidOrders.fold<int>(
                      0,
                      (total, doc) => total + _totalItems(doc.data()),
                    );

                    final averageTransaction = totalTransactions == 0
                        ? 0
                        : (totalRevenue / totalTransactions).round();

                    int qrisCount = 0;
                    int qrisRevenue = 0;
                    int cashCount = 0;
                    int cashRevenue = 0;

                    for (final doc in paidOrders) {
                      final data = doc.data();
                      final amount = _totalAmount(data);
                      final method = (data['paymentMethod'] ?? '')
                          .toString()
                          .toLowerCase();

                      if (method == 'qris') {
                        qrisCount++;
                        qrisRevenue += amount;
                      } else if (method == 'cash' || method == 'tunai') {
                        cashCount++;
                        cashRevenue += amount;
                      }
                    }

                    return RefreshIndicator(
                      color: primary,
                      backgroundColor: cardColor,
                      onRefresh: () async {
                        final user = FirebaseAuth.instance.currentUser;
                        if (user == null) return;
                        await FirebaseFirestore.instance
                            .collection('orders')
                            .where('cashierUid', isEqualTo: user.uid)
                            .get(const GetOptions(source: Source.server));
                      },
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                        children: [
                          _buildPageTitle(),
                          const SizedBox(height: 15),
                          _buildPeriodFilters(),
                          const SizedBox(height: 10),
                          _buildActivePeriodBanner(),
                          const SizedBox(height: 12),
                          _buildCashierInfo(cashierName),
                          const SizedBox(height: 16),
                          _buildSummaryGrid(
                            totalRevenue: totalRevenue,
                            totalTransactions: totalTransactions,
                            totalDrinksSold: totalDrinksSold,
                            averageTransaction: averageTransaction,
                          ),
                          const SizedBox(height: 20),
                          _buildPaymentMethodSection(
                            totalRevenue: totalRevenue,
                            qrisCount: qrisCount,
                            qrisRevenue: qrisRevenue,
                            cashCount: cashCount,
                            cashRevenue: cashRevenue,
                          ),
                          const SizedBox(height: 18),
                          _buildExportButton(
                            cashierName: cashierName,
                            paidOrders: paidOrders,
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCashierInfo(String cashierName) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE4ECE4)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: softGreen,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(Icons.person_rounded, color: primary, size: 20),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Kasir yang bertugas',
              style: TextStyle(
                color: muted,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Flexible(
            child: Text(
              cashierName,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: primary,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExportButton({
    required String cashierName,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> paidOrders,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton.icon(
        onPressed: paidOrders.isEmpty || _isExporting
            ? null
            : () => _exportExcel(
                  cashierName: cashierName,
                  paidOrders: paidOrders,
                ),
        icon: _isExporting
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.file_download_outlined, size: 20),
        label: Text(
          _isExporting ? 'Menyiapkan Excel...' : 'Ekspor Rekap ke Excel',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFB8C7BD),
          disabledForegroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
    );
  }

  Future<void> _exportExcel({
    required String cashierName,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> paidOrders,
  }) async {
    if (_isExporting || paidOrders.isEmpty) return;
    setState(() => _isExporting = true);

    try {
      final range = _activeRange();
      final totalRevenue = paidOrders.fold<int>(
        0,
        (total, doc) => total + _totalAmount(doc.data()),
      );
      final totalItems = paidOrders.fold<int>(
        0,
        (total, doc) => total + _totalItems(doc.data()),
      );

      var qrisCount = 0;
      var qrisRevenue = 0;
      var cashCount = 0;
      var cashRevenue = 0;
      for (final doc in paidOrders) {
        final data = doc.data();
        final amount = _totalAmount(data);
        final method = (data['paymentMethod'] ?? '').toString().toLowerCase();
        if (method == 'qris') {
          qrisCount++;
          qrisRevenue += amount;
        } else if (method == 'cash' || method == 'tunai') {
          cashCount++;
          cashRevenue += amount;
        }
      }

      final workbook = Excel.createExcel();
      workbook.rename('Sheet1', 'Ringkasan');
      final summary = workbook['Ringkasan'];
      final detail = workbook['Detail Transaksi'];

      final titleStyle = CellStyle(
        bold: true,
        fontSize: 15,
        fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
        backgroundColorHex: ExcelColor.fromHexString('#143C2D'),
        horizontalAlign: HorizontalAlign.Center,
      );
      final headerStyle = CellStyle(
        bold: true,
        fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
        backgroundColorHex: ExcelColor.fromHexString('#27804B'),
        horizontalAlign: HorizontalAlign.Center,
      );

      summary.appendRow([TextCellValue('REKAP PENJUALAN SAVORA')]);
      summary.cell(CellIndex.indexByString('A1')).cellStyle = titleStyle;
      summary.appendRow([TextCellValue('Nama Kasir'), TextCellValue(cashierName)]);
      summary.appendRow([TextCellValue('Periode'), TextCellValue(_activePeriodLabel())]);
      summary.appendRow([TextCellValue('Tanggal Mulai'), TextCellValue(_formatDate(range.start))]);
      summary.appendRow([TextCellValue('Tanggal Akhir'), TextCellValue(_formatDate(range.end))]);
      summary.appendRow([TextCellValue('Jumlah Transaksi'), IntCellValue(paidOrders.length)]);
      summary.appendRow([TextCellValue('Total Minuman Terjual'), IntCellValue(totalItems)]);
      summary.appendRow([TextCellValue('Total Pendapatan (Rp)'), IntCellValue(totalRevenue)]);
      summary.appendRow([TextCellValue('Transaksi QRIS'), IntCellValue(qrisCount)]);
      summary.appendRow([TextCellValue('Pendapatan QRIS (Rp)'), IntCellValue(qrisRevenue)]);
      summary.appendRow([TextCellValue('Transaksi Tunai'), IntCellValue(cashCount)]);
      summary.appendRow([TextCellValue('Pendapatan Tunai (Rp)'), IntCellValue(cashRevenue)]);

      detail.appendRow([
        TextCellValue('Tanggal'),
        TextCellValue('ID Transaksi'),
        TextCellValue('Kasir'),
        TextCellValue('Metode Pembayaran'),
        TextCellValue('Rincian Item'),
        TextCellValue('Jumlah Item'),
        TextCellValue('Total (Rp)'),
      ]);
      for (var column = 0; column < 7; column++) {
        detail
            .cell(CellIndex.indexByColumnRow(columnIndex: column, rowIndex: 0))
            .cellStyle = headerStyle;
      }

      for (final doc in paidOrders) {
        final data = doc.data();
        final date = _transactionDate(data);
        final method = (data['paymentMethod'] ?? '').toString().toLowerCase();
        final methodLabel = method == 'qris'
            ? 'QRIS'
            : (method == 'cash' || method == 'tunai' ? 'Tunai' : method.toUpperCase());
        final itemDescription = _itemsFrom(data).map((item) {
          final name = (item['name'] ?? item['menuName'] ?? 'Item').toString();
          final quantity = item['quantity'] is num
              ? (item['quantity'] as num).toInt()
              : int.tryParse('${item['quantity']}') ?? 0;
          return '$name x$quantity';
        }).join(', ');

        detail.appendRow([
          TextCellValue(date == null ? '-' : _formatDate(date)),
          TextCellValue((data['orderId'] ?? doc.id).toString()),
          TextCellValue((data['cashierName'] ?? cashierName).toString()),
          TextCellValue(methodLabel),
          TextCellValue(itemDescription),
          IntCellValue(_totalItems(data)),
          IntCellValue(_totalAmount(data)),
        ]);
      }

      // Lebarkan kolom agar laporan lebih mudah dibaca saat dibuka di Excel.
      summary.setColumnWidth(0, 28);
      summary.setColumnWidth(1, 32);
      detail.setColumnWidth(0, 18);
      detail.setColumnWidth(1, 28);
      detail.setColumnWidth(2, 20);
      detail.setColumnWidth(3, 22);
      detail.setColumnWidth(4, 48);
      detail.setColumnWidth(5, 16);
      detail.setColumnWidth(6, 20);

      final bytes = workbook.save();
      if (bytes == null || bytes.isEmpty) {
        throw StateError('Gagal membuat file Excel.');
      }

      final directory = await getTemporaryDirectory();
      final safeCashierName = cashierName
          .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
          .replaceAll(RegExp(r'_+'), '_');
      final fileName =
          'Rekap_SAVORA_${safeCashierName}_${DateTime.now().millisecondsSinceEpoch}.xlsx';
      final file = File('${directory.path}/$fileName');
      await file.writeAsBytes(bytes, flush: true);

      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          title: 'Rekap Penjualan SAVORA',
          text: 'Rekap penjualan kasir $cashierName - ${_activePeriodLabel()}',
          files: [XFile(file.path)],
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengekspor Excel: $error'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Widget _buildPageTitle() {
    return Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Rekap Penjualan',
                style: TextStyle(
                  color: primary,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.4,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Ringkasan hasil penjualan SAVORA',
                style: TextStyle(
                  color: muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE4ECE4)),
            boxShadow: [
              BoxShadow(
                color: primary.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: const Icon(
            Icons.analytics_rounded,
            color: primary,
            size: 22,
          ),
        ),
      ],
    );
  }

  Widget _buildPeriodFilters() {
    final options = <(_RekapPeriod, String)>[
      (_RekapPeriod.today, 'Hari Ini'),
      (_RekapPeriod.yesterday, 'Kemarin'),
      (_RekapPeriod.last7Days, '7 Hari'),
      (_RekapPeriod.thisMonth, 'Bulan Ini'),
      (_RekapPeriod.lastMonth, 'Bulan Lalu'),
    ];

    final hasSelectedDate = _selectedPeriod == _RekapPeriod.custom;

    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: options.map((entry) {
                final option = entry.$1;
                final label = entry.$2;
                final selected = _selectedPeriod == option;

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: selected,
                    onSelected: (_) {
                      setState(() {
                        _selectedPeriod = option;
                        _selectedDate = null;
                      });
                    },
                    selectedColor: primary,
                    backgroundColor: cardColor,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    side: BorderSide(
                      color: selected ? primary : const Color(0xFFE2EAE2),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : muted,
                      fontSize: 11,
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        if (hasSelectedDate)
          IconButton(
            tooltip: 'Tampilkan semua tanggal',
            onPressed: () {
              setState(() {
                _selectedDate = null;
                _selectedPeriod = _RekapPeriod.today;
              });
            },
            icon: const Icon(Icons.close_rounded, color: muted, size: 20),
          ),
        Tooltip(
          message: 'Pilih tanggal',
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _pickDate,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: hasSelectedDate ? primary : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: hasSelectedDate
                        ? primary
                        : const Color(0xFFE4ECE4),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: primary.withValues(alpha: 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.calendar_month_rounded,
                  color: hasSelectedDate ? Colors.white : primary,
                  size: 21,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActivePeriodBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: softGreen,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD6E8D6)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.calendar_today_rounded,
            color: green,
            size: 15,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _activePeriodLabel(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: primary,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryGrid({
    required int totalRevenue,
    required int totalTransactions,
    required int totalDrinksSold,
    required int averageTransaction,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Ringkasan Penjualan',
          style: TextStyle(
            color: primary,
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 11),
        Row(
          children: [
            Expanded(
              child: _statCard(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Total Pendapatan',
                value: _formatRupiah(totalRevenue),
                caption: 'Transaksi lunas',
                compact: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _statCard(
                icon: Icons.receipt_long_rounded,
                label: 'Total Transaksi',
                value: '$totalTransactions',
                caption: 'Pembayaran berhasil',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _statCard(
                icon: Icons.local_cafe_outlined,
                label: 'Minuman Terjual',
                value: '$totalDrinksSold cup',
                caption: 'Total kuantitas item',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _statCard(
                icon: Icons.trending_up_rounded,
                label: 'Rata-rata Transaksi',
                value: _formatRupiah(averageTransaction),
                caption: 'Per transaksi lunas',
                compact: true,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _statCard({
    required IconData icon,
    required String label,
    required String value,
    required String caption,
    bool compact = false,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 118),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE4ECE4)),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: softGreen,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: green, size: 18),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: muted,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: primary,
                fontSize: compact ? 17 : 20,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.3,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: muted,
              fontSize: 9.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentMethodSection({
    required int totalRevenue,
    required int qrisCount,
    required int qrisRevenue,
    required int cashCount,
    required int cashRevenue,
  }) {
    final qrisPct = totalRevenue == 0 ? 0.0 : qrisRevenue / totalRevenue;
    final cashPct = totalRevenue == 0 ? 0.0 : cashRevenue / totalRevenue;

    return _sectionCard(
      title: 'Metode Pembayaran',
      subtitle: 'Rincian pembayaran pada periode terpilih',
      child: totalRevenue == 0
          ? _emptySectionNote(
              'Belum ada transaksi lunas pada periode ini.',
            )
          : Column(
              children: [
                _paymentProgressTile(
                  icon: Icons.qr_code_2_rounded,
                  label: 'QRIS',
                  count: qrisCount,
                  revenue: qrisRevenue,
                  percentage: qrisPct,
                  barColor: primary,
                ),
                const SizedBox(height: 16),
                _paymentProgressTile(
                  icon: Icons.payments_outlined,
                  label: 'Tunai',
                  count: cashCount,
                  revenue: cashRevenue,
                  percentage: cashPct,
                  barColor: green,
                ),
              ],
            ),
    );
  }

  Widget _paymentProgressTile({
    required IconData icon,
    required String label,
    required int count,
    required int revenue,
    required double percentage,
    required Color barColor,
  }) {
    final pctText = '${(percentage * 100).toStringAsFixed(1)}%';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: softGreen,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: primary, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: textColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '$count transaksi • $pctText',
                    style: const TextStyle(
                      color: muted,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              _formatRupiah(revenue),
              style: const TextStyle(
                color: primary,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: percentage.clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: background,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
    );
  }

  Widget _sectionCard({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE4ECE4)),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: primary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: const TextStyle(
              color: muted,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _emptySectionNote(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: muted,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildMessage({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE4ECE4)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: softGreen,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: primary, size: 28),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: const TextStyle(
                  color: primary,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                description,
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
      ),
    );
  }
}
