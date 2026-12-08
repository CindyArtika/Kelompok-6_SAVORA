import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class TransaksiKasirPage extends StatefulWidget {
  final Widget header;
  final String? selectedOrderId;
  final Map<String, dynamic>? selectedOrderData;
  final int detailRequestToken;

  const TransaksiKasirPage({
    super.key,
    required this.header,
    this.selectedOrderId,
    this.selectedOrderData,
    this.detailRequestToken = 0,
  });

  @override
  State<TransaksiKasirPage> createState() => _TransaksiKasirPageState();
}

class _TransaksiKasirPageState extends State<TransaksiKasirPage> {
  static const Color primary = Color(0xFF143C2D);
  static const Color green = Color(0xFF27804B);
  static const Color background = Color(0xFFF2F6F2);
  static const Color textColor = Color(0xFF17212D);
  static const Color muted = Color(0xFF758078);
  static const Color softGreen = Color(0xFFEAF4EA);

  late final Future<String> _cashierNameFuture;
  late final Future<Stream<QuerySnapshot<Map<String, dynamic>>>>
      _cashierOrdersStreamFuture;

  final TextEditingController _searchController = TextEditingController();
  String _paymentFilter = 'Semua';
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    _cashierNameFuture = _loadCashierName();
    _cashierOrdersStreamFuture = _cashierNameFuture.then((cashierName) {
      return FirebaseFirestore.instance
          .collection('orders')
          .where('cashierName', isEqualTo: cashierName)
          .snapshots();
    });
  }

  Future<String> _loadCashierName() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Sesi login kasir tidak ditemukan. Silakan login kembali.');
    }

    final profile = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    final name = (profile.data()?['nama'] ?? '').toString().trim();

    if (name.isEmpty) {
      throw StateError('Nama kasir tidak ditemukan pada profil pengguna.');
    }

    return name;
  }

  @override
  void didUpdateWidget(covariant TransaksiKasirPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Membuka detail secara otomatis ketika transaksi dipilih dari dashboard.
    if (widget.detailRequestToken != oldWidget.detailRequestToken &&
        widget.selectedOrderId != null &&
        widget.selectedOrderData != null) {
      final orderId = widget.selectedOrderId!;
      final orderData = Map<String, dynamic>.from(widget.selectedOrderData!);

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _showTransactionDetail(orderId: orderId, data: orderData);
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

  DateTime _transactionDate(Map<String, dynamic> data) {
    final value = data['createdAt'] ?? data['date'];

    if (value is Timestamp) return value.toDate().toLocal();
    if (value is DateTime) return value.toLocal();
    if (value is String) {
      return DateTime.tryParse(value)?.toLocal() ?? DateTime.now();
    }

    return DateTime.now();
  }

  String _twoDigits(int value) => value.toString().padLeft(2, '0');

  String _formatDateTime(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year} • '
        '${_twoDigits(date.hour)}:${_twoDigits(date.minute)}';
  }

  String _formatDateOnly(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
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

    return _itemsFrom(data).fold<int>(
      0,
      (total, item) {
        final quantity = item['quantity'];
        return total + (quantity is num ? quantity.toInt() : 0);
      },
    );
  }

  String _paymentLabel(String method) {
    switch (method.toLowerCase()) {
      case 'qris':
        return 'QRIS';
      case 'cash':
      case 'tunai':
        return 'Tunai';
      default:
        return method.isEmpty ? 'Tidak diketahui' : method.toUpperCase();
    }
  }

  String _statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
      case 'lunas':
      case 'completed':
      case 'success':
        return 'Lunas';
      case 'pending':
        return 'Menunggu';
      case 'cancelled':
      case 'canceled':
        return 'Dibatalkan';
      default:
        return status.isEmpty ? 'Tidak diketahui' : status;
    }
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
      case 'lunas':
      case 'completed':
      case 'success':
        return green;
      case 'pending':
        return const Color(0xFFB87538);
      case 'cancelled':
      case 'canceled':
        return const Color(0xFFC66D63);
      default:
        return muted;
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
      setState(() => _selectedDate = picked);
    }
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _filterByDate(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> orders,
  ) {
    if (_selectedDate == null) return orders;

    final start = DateTime(
      _selectedDate!.year,
      _selectedDate!.month,
      _selectedDate!.day,
    );
    final end = DateTime(
      _selectedDate!.year,
      _selectedDate!.month,
      _selectedDate!.day,
      23,
      59,
      59,
      999,
    );

    return orders.where((document) {
      final date = _transactionDate(document.data());
      return !date.isBefore(start) && !date.isAfter(end);
    }).toList();
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _filterOrders(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> orders,
  ) {
    final keyword = _searchController.text.trim().toLowerCase();

    return orders.where((document) {
      final data = document.data();
      final method = (data['paymentMethod'] ?? '').toString().toLowerCase();
      final id = (data['orderId'] ?? document.id).toString().toLowerCase();
      final items = _itemsFrom(data);
      final itemNames = items
          .map((item) => (item['name'] ?? '').toString().toLowerCase())
          .join(' ');

      final matchesPayment = _paymentFilter == 'Semua' ||
          (_paymentFilter == 'QRIS' && method == 'qris') ||
          (_paymentFilter == 'Tunai' &&
              (method == 'cash' || method == 'tunai'));

      final matchesSearch = keyword.isEmpty ||
          id.contains(keyword) ||
          itemNames.contains(keyword);

      return matchesPayment && matchesSearch;
    }).toList();
  }

  Future<void> _printReceipt({
    required String orderId,
    required Map<String, dynamic> data,
  }) async {
    final items = _itemsFrom(data);
    final method = (data['paymentMethod'] ?? '').toString();
    final status = (data['status'] ?? '').toString();
    final date = _transactionDate(data);
    final total = _totalAmount(data);
    final totalItems = _totalItems(data);

    final doc = pw.Document();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.all(14),
        build: (pw.Context pdfContext) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Center(
                child: pw.Text(
                  'SAVORA',
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Center(
                child: pw.Text(
                  'Struk Pembayaran Kasir',
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Divider(thickness: 0.6),
              pw.SizedBox(height: 4),
              pw.Text(
                'No. Transaksi: $orderId',
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'Tanggal: ${_formatDateTime(date)}',
                style: const pw.TextStyle(fontSize: 8.5),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'Status: ${_statusLabel(status)}',
                style: const pw.TextStyle(fontSize: 8.5),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'Metode: ${_paymentLabel(method)}',
                style: const pw.TextStyle(fontSize: 8.5),
              ),
              pw.SizedBox(height: 6),
              pw.Divider(thickness: 0.6),
              pw.SizedBox(height: 4),
              ...items.map((item) {
                final name = (item['name'] ?? 'Menu').toString();
                final quantity = item['quantity'] is num
                    ? (item['quantity'] as num).toInt()
                    : 0;
                final price = item['price'] is num
                    ? (item['price'] as num).toInt()
                    : 0;
                final subtotal = item['subtotal'] is num
                    ? (item['subtotal'] as num).toInt()
                    : price * quantity;

                return pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 5),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        name,
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            '$quantity x ${_formatRupiah(price)}',
                            style: const pw.TextStyle(fontSize: 8.5),
                          ),
                          pw.Text(
                            _formatRupiah(subtotal),
                            style: const pw.TextStyle(fontSize: 8.5),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
              pw.Divider(thickness: 0.6),
              pw.SizedBox(height: 4),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'Total Item',
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                  pw.Text(
                    '$totalItems item',
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                ],
              ),
              pw.SizedBox(height: 4),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'TOTAL',
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    _formatRupiah(total),
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 12),
              pw.Center(
                child: pw.Text(
                  'Terima kasih atas kunjungan Anda',
                  style: const pw.TextStyle(fontSize: 8.5),
                ),
              ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      name: 'Struk-$orderId',
      onLayout: (PdfPageFormat format) async => doc.save(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Stream<QuerySnapshot<Map<String, dynamic>>>>(
      future: _cashierOrdersStreamFuture,
      builder: (context, streamSnapshot) {
        if (streamSnapshot.connectionState == ConnectionState.waiting) {
          return Container(
            color: background,
            child: Column(
              children: [
                widget.header,
                const Expanded(
                  child: Center(
                    child: CircularProgressIndicator(color: primary),
                  ),
                ),
              ],
            ),
          );
        }

        if (streamSnapshot.hasError || !streamSnapshot.hasData) {
          return Container(
            color: background,
            child: Column(
              children: [
                widget.header,
                Expanded(
                  child: _buildMessage(
                    icon: Icons.cloud_off_outlined,
                    title: 'Gagal memuat profil kasir',
                    description:
                        'Nama kasir tidak dapat diambil dari Firestore.\n${streamSnapshot.error ?? 'Profil kasir tidak tersedia.'}',
                  ),
                ),
              ],
            ),
          );
        }

        return _buildTransactionsForCashier(streamSnapshot.data!);
      },
    );
  }

  Widget _buildTransactionsForCashier(
    Stream<QuerySnapshot<Map<String, dynamic>>> cashierOrdersStream,
  ) {
    return Container(
      color: background,
      child: Column(
        children: [
          widget.header,
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: cashierOrdersStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _buildMessage(
                    icon: Icons.cloud_off_outlined,
                    title: 'Gagal memuat transaksi',
                    description:
                        'Periksa koneksi internet dan aturan akses Firestore.\n${snapshot.error}',
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: primary),
                  );
                }

                final List<QueryDocumentSnapshot<Map<String, dynamic>>> allOrders =
                    snapshot.data?.docs ??
                        <QueryDocumentSnapshot<Map<String, dynamic>>>[];
                allOrders.sort((a, b) {
                  final dateA = _transactionDate(a.data());
                  final dateB = _transactionDate(b.data());
                  return dateB.compareTo(dateA);
                });
                final dateOrders = _filterByDate(allOrders);
                final filteredOrders = _filterOrders(dateOrders);
                final totalSales = dateOrders.fold<int>(
                  0,
                  (total, order) => total + _totalAmount(order.data()),
                );

                return RefreshIndicator(
                  color: primary,
                  backgroundColor: Colors.white,
                  onRefresh: () async {
                    final cashierName = await _cashierNameFuture;
                    await FirebaseFirestore.instance
                        .collection('orders')
                        .where('cashierName', isEqualTo: cashierName)
                        .get(const GetOptions(source: Source.server));
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                    children: [
                      _buildPageTitle(),
                      const SizedBox(height: 18),
                      _buildSummary(
                        transactionCount: dateOrders.length,
                        totalSales: totalSales,
                      ),
                      const SizedBox(height: 20),
                      _buildSearchField(),
                      const SizedBox(height: 12),
                      _buildPaymentFilters(),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Daftar Transaksi',
                              style: TextStyle(
                                color: primary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: softGreen,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${filteredOrders.length} transaksi',
                              style: const TextStyle(
                                color: green,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (filteredOrders.isEmpty)
                        _buildEmptyTransactions()
                      else
                        ...filteredOrders.map(
                          (order) => _transactionCard(
                            order.id,
                            order.data(),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPageTitle() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Transaksi Penjualan',
                style: TextStyle(
                  color: primary,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _selectedDate == null
                    ? 'Pantau pesanan dan pembayaran pelanggan'
                    : 'Tanggal: ${_formatDateOnly(_selectedDate!)}',
                style: TextStyle(
                  color: _selectedDate == null ? muted : green,
                  fontSize: 12,
                  fontWeight:
                      _selectedDate == null ? FontWeight.w500 : FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        if (_selectedDate != null)
          IconButton(
            tooltip: 'Tampilkan semua tanggal',
            onPressed: () => setState(() => _selectedDate = null),
            icon: const Icon(Icons.close_rounded, color: muted, size: 20),
          ),
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _pickDate,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _selectedDate == null ? Colors.white : primary,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _selectedDate == null
                    ? const Color(0xFFE4ECE4)
                    : primary,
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
              color: _selectedDate == null ? primary : Colors.white,
              size: 21,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSummary({
    required int transactionCount,
    required int totalSales,
  }) {
    return Row(
      children: [
        Expanded(
          child: _summaryCard(
            icon: Icons.receipt_long_rounded,
            label: 'Total Transaksi',
            value: '$transactionCount',
            caption: 'Pesanan tercatat',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _summaryCard(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Total Penjualan',
            value: _formatRupiah(totalSales),
            caption: 'Akumulasi pembayaran',
            compact: true,
          ),
        ),
      ],
    );
  }

  Widget _summaryCard({
    required IconData icon,
    required String label,
    required String value,
    required String caption,
    bool compact = false,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 120),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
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
          Row(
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
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.trending_up_rounded,
                  color: green,
                  size: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            label,
            style: const TextStyle(
              color: muted,
              fontSize: 11,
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
                fontSize: compact ? 18 : 22,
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
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (_) => setState(() {}),
        textInputAction: TextInputAction.search,
        style: const TextStyle(
          color: textColor,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: 'Cari nomor transaksi atau nama menu...',
          hintStyle: const TextStyle(
            color: muted,
            fontSize: 12,
            fontWeight: FontWeight.w400,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: muted,
            size: 20,
          ),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Hapus pencarian',
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                  },
                  icon: const Icon(
                    Icons.close_rounded,
                    color: muted,
                    size: 18,
                  ),
                ),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE4ECE4)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: green, width: 1.4),
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentFilters() {
    const filters = ['Semua', 'QRIS', 'Tunai'];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((filter) {
          final selected = _paymentFilter == filter;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(filter),
              selected: selected,
              onSelected: (_) => setState(() => _paymentFilter = filter),
              selectedColor: primary,
              backgroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              side: BorderSide(
                color: selected ? primary : const Color(0xFFE2EAE2),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              labelStyle: TextStyle(
                color: selected ? Colors.white : muted,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _transactionCard(String documentId, Map<String, dynamic> data) {
    final orderId = (data['orderId'] ?? documentId).toString();
    final items = _itemsFrom(data);
    final method = (data['paymentMethod'] ?? '').toString();
    final status = (data['status'] ?? '').toString();
    final date = _transactionDate(data);
    final total = _totalAmount(data);
    final totalItems = _totalItems(data);
    final shortId = orderId.length > 12
        ? orderId.substring(0, 12).toUpperCase()
        : orderId.toUpperCase();

    final itemPreview = items.isEmpty
        ? 'Detail menu tidak tersedia'
        : items.take(2).map((item) {
            final name = (item['name'] ?? 'Menu').toString();
            final quantity = item['quantity'] is num
                ? (item['quantity'] as num).toInt()
                : 0;
            return '$name x$quantity';
          }).join(' • ');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE4ECE4)),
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
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _showTransactionDetail(
            orderId: orderId,
            data: data,
          ),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: softGreen,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        method.toLowerCase() == 'qris'
                            ? Icons.qr_code_2_rounded
                            : Icons.payments_outlined,
                        color: primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'TRX-$shortId',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: textColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _formatDateTime(date),
                            style: const TextStyle(
                              color: muted,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _statusBadge(status),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    itemPreview,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: textColor,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      '$totalItems item',
                      style: const TextStyle(
                        color: muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '•',
                        style: TextStyle(color: muted, fontSize: 11),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: softGreen,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        _paymentLabel(method),
                        style: const TextStyle(
                          color: primary,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      _formatRupiah(total),
                      style: const TextStyle(
                        color: primary,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: muted,
                      size: 18,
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

  Widget _statusBadge(String status) {
    final color = _statusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, color: color, size: 6),
          const SizedBox(width: 5),
          Text(
            _statusLabel(status),
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  void _showTransactionDetail({
    required String orderId,
    required Map<String, dynamic> data,
  }) {
    final items = _itemsFrom(data);
    final method = (data['paymentMethod'] ?? '').toString();
    final status = (data['status'] ?? '').toString();
    final cashierName = (data['cashierName'] ?? '').toString().trim();
    final date = _transactionDate(data);
    final total = _totalAmount(data);
    final totalItems = _totalItems(data);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.85,
          ),
          decoration: const BoxDecoration(
            color: background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 12),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.black12,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 16, 14, 10),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: softGreen,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.receipt_long_rounded,
                          color: primary,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Detail Transaksi',
                          style: TextStyle(
                            color: primary,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close_rounded, color: muted),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE4ECE4)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Nomor Transaksi',
                              style: TextStyle(
                                color: muted,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            SelectableText(
                              orderId,
                              style: const TextStyle(
                                color: primary,
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.2,
                              ),
                            ),
                            const SizedBox(height: 12),
                            const Divider(height: 1, color: Color(0xFFEEF2EE)),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                const Icon(
                                  Icons.calendar_today_rounded,
                                  color: muted,
                                  size: 14,
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    _formatDateTime(date),
                                    style: const TextStyle(
                                      color: textColor,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                _statusBadge(status),
                              ],
                            ),
                            const SizedBox(height: 11),
                            Row(
                              children: [
                                const Icon(
                                  Icons.person_outline_rounded,
                                  color: muted,
                                  size: 15,
                                ),
                                const SizedBox(width: 7),
                                const Text(
                                  'Kasir',
                                  style: TextStyle(
                                    color: muted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const Spacer(),
                                Flexible(
                                  child: Text(
                                    cashierName.isEmpty ? 'Belum tercatat' : cashierName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      color: primary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Rincian Pesanan',
                        style: TextStyle(
                          color: primary,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE4ECE4)),
                        ),
                        child: Column(
                          children: [
                            if (items.isEmpty)
                              const Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'Detail menu tidak tersedia.',
                                  style: TextStyle(color: muted, fontSize: 12),
                                ),
                              )
                            else
                              ...items.map((item) {
                                final name =
                                    (item['name'] ?? 'Menu').toString();
                                final quantity = item['quantity'] is num
                                    ? (item['quantity'] as num).toInt()
                                    : 0;
                                final price = item['price'] is num
                                    ? (item['price'] as num).toInt()
                                    : 0;
                                final subtotal = item['subtotal'] is num
                                    ? (item['subtotal'] as num).toInt()
                                    : price * quantity;

                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 13),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: softGreen,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          '${quantity}x',
                                          style: const TextStyle(
                                            color: green,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              name,
                                              style: const TextStyle(
                                                color: textColor,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              _formatRupiah(price),
                                              style: const TextStyle(
                                                color: muted,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        _formatRupiah(subtotal),
                                        style: const TextStyle(
                                          color: primary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            const Divider(color: Color(0xFFEEF2EE)),
                            const SizedBox(height: 6),
                            _detailRow('Jumlah item', '$totalItems item'),
                            const SizedBox(height: 8),
                            _detailRow(
                              'Metode pembayaran',
                              _paymentLabel(method),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: softGreen,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: _detailRow(
                                'Total pembayaran',
                                _formatRupiah(total),
                                isTotal: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: OutlinedButton.icon(
                                onPressed: () => _printReceipt(
                                  orderId: orderId,
                                  data: data,
                                ),
                                icon: const Icon(
                                  Icons.print_rounded,
                                  size: 18,
                                ),
                                label: const Text(
                                  'Cetak Ulang Struk',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: primary,
                                  backgroundColor: Colors.white,
                                  side: const BorderSide(
                                    color: primary,
                                    width: 1.2,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: ElevatedButton(
                                onPressed: () => Navigator.pop(sheetContext),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primary,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: const Text(
                                  'Tutup Detail',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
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
  }

  Widget _detailRow(String label, String value, {bool isTotal = false}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: isTotal ? primary : muted,
              fontSize: isTotal ? 13 : 11,
              fontWeight: isTotal ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: primary,
            fontSize: isTotal ? 16 : 12,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyTransactions() {
    final isSearching = _searchController.text.trim().isNotEmpty ||
        _paymentFilter != 'Semua' ||
        _selectedDate != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 38),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE4ECE4)),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: softGreen,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.receipt_long_outlined,
              color: primary,
              size: 30,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            isSearching ? 'Transaksi tidak ditemukan' : 'Belum ada transaksi',
            style: const TextStyle(
              color: primary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isSearching
                ? 'Coba kata kunci, filter pembayaran, atau tanggal lainnya.'
                : 'Transaksi yang berhasil dibayar akan muncul di sini.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: muted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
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
            color: Colors.white,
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