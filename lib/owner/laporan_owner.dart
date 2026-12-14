import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:tubes_pemmob/owner/laporan_export.dart';
import 'package:tubes_pemmob/services/stock_firestore_service.dart';

// Laporan Keuangan (Owner) - hanya baca.
//
// Sumber data: koleksi `financial_transactions`
//   type ('income'/'expense'), amount, category, description, date,
//   paymentMethod / source / orderId (dari Kasir), gambar (lampiran Admin).
//
// Berbeda dengan halaman Laba & Rugi milik Admin (tempat mencatat dan
// mengedit), halaman ini untuk membaca: perbandingan dengan periode
// sebelumnya, porsi pengeluaran per kategori, sumber pendapatan, dan
// rincian transaksi tanpa tombol ubah/hapus.

// ================= HELPER =================

double _d(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse('${value ?? ''}'.replaceAll(',', '.')) ?? 0;
}

String _rupiah(num value) {
  final negative = value < 0;
  final digits = value.abs().round().toString();
  final out = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    out.write(digits[i]);
    final remaining = digits.length - i - 1;
    if (remaining > 0 && remaining % 3 == 0) out.write('.');
  }
  return '${negative ? '-' : ''}Rp ${out.toString()}';
}

const List<String> _monthShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

String _dateLabel(DateTime d) => '${d.day} ${_monthShort[d.month - 1]} ${d.year}';

String _timeLabel(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String _two(int v) => v.toString().padLeft(2, '0');

String _fmtQ(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

String _percent(double value) => value.toStringAsFixed(1).replaceAll('.', ',');

// ================= MODEL RINGAN =================

enum _Period { hariIni, mingguIni, bulanIni, tahunIni, kustom }

const Map<_Period, String> _periodLabels = {
  _Period.hariIni: 'Hari ini',
  _Period.mingguIni: 'Minggu ini',
  _Period.bulanIni: 'Bulan ini',
  _Period.tahunIni: 'Tahun ini',
  _Period.kustom: 'Pilih tanggal',
};

class _Range {
  final DateTime start; // inklusif
  final DateTime end; // eksklusif
  final DateTime prevStart; // inklusif
  // periode sebelumnya berakhir tepat di [start] (eksklusif)

  const _Range(this.start, this.end, this.prevStart);

  String get label {
    final last = DateTime(end.year, end.month, end.day - 1);
    if (last.year == start.year &&
        last.month == start.month &&
        last.day == start.day) {
      return _dateLabel(start);
    }
    return '${_dateLabel(start)} - ${_dateLabel(last)}';
  }

  String get prevLabel {
    final last = DateTime(start.year, start.month, start.day - 1);
    if (last.year == prevStart.year &&
        last.month == prevStart.month &&
        last.day == prevStart.day) {
      return _dateLabel(prevStart);
    }
    return '${_dateLabel(prevStart)} - ${_dateLabel(last)}';
  }
}

class _Txn {
  final String id;
  final bool isIncome;
  final double amount;
  final String category;
  final String description;
  final String? paymentMethod; // 'QRIS' / 'CASH' (huruf besar)
  final String? source; // 'kasir' atau kosong (dicatat Admin)
  final String? orderId;
  final String? receipt; // isi field `gambar`
  final DateTime date;

  const _Txn({
    required this.id,
    required this.isIncome,
    required this.amount,
    required this.category,
    required this.description,
    required this.paymentMethod,
    required this.source,
    required this.orderId,
    required this.receipt,
    required this.date,
  });

  static _Txn? fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data();
    final rawDate = m['date'];
    if (rawDate is! Timestamp) return null;
    final pm = m['paymentMethod'];
    final src = m['source'];
    final img = m['gambar'];
    final order = m['orderId'];
    return _Txn(
      id: doc.id,
      isIncome: m['type'] == 'income',
      amount: _d(m['amount']),
      category: (m['category'] ?? 'Lainnya').toString(),
      description: (m['description'] ?? '').toString(),
      paymentMethod:
          (pm == null || pm.toString().isEmpty) ? null : pm.toString().toUpperCase(),
      source: (src == null || src.toString().isEmpty) ? null : src.toString(),
      orderId: (order == null || order.toString().isEmpty) ? null : order.toString(),
      receipt: (img == null || img.toString().isEmpty) ? null : img.toString(),
      date: rawDate.toDate(),
    );
  }
}

class _Totals {
  double income = 0;
  double expense = 0;
  int count = 0;
  int orders = 0; // jumlah pesanan Kasir
  double orderRevenue = 0; // pendapatan dari pesanan Kasir

  double get profit => income - expense;
  double? get margin => income > 0 ? profit / income * 100 : null;
  double? get avgOrder => orders > 0 ? orderRevenue / orders : null;

  static _Totals of(Iterable<_Txn> txns) {
    final t = _Totals();
    final orderKeys = <String>{};
    for (final x in txns) {
      t.count++;
      if (x.isIncome) {
        t.income += x.amount;
        // Satu pesanan Kasir = satu catatan pendapatan ber-orderId.
        if (x.source == 'kasir') {
          orderKeys.add(x.orderId ?? x.id);
          t.orderRevenue += x.amount;
        }
      } else {
        t.expense += x.amount;
      }
    }
    t.orders = orderKeys.length;
    return t;
  }
}

class _InvItem {
  final String name;
  final String unit;
  final double stock;
  final double price;
  double get value => stock * price;
  const _InvItem(this.name, this.unit, this.stock, this.price);
}

class _Inventory {
  final double total;
  final int itemCount;
  final int missingPrice;
  final List<_InvItem> top;

  const _Inventory({
    required this.total,
    required this.itemCount,
    required this.missingPrice,
    required this.top,
  });
}

class _OrderItem {
  final String name;
  final double qty;
  final double subtotal;
  const _OrderItem(this.name, this.qty, this.subtotal);
}

// Dokumen koleksi `orders`. Hanya field yang ada di SEMUA versi dokumen yang
// dipakai: date, status, totalAmount, items[name, quantity, subtotal/price].
// `category` dan `image` pada item serta `cashierName` tidak selalu ada
// (dokumen lama), jadi tidak diandalkan.
class _Order {
  final DateTime date;
  final double total;
  final List<_OrderItem> items;

  const _Order({required this.date, required this.total, required this.items});

  static _Order? fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data();
    final status = m['status'];
    if (status != null && status.toString() != 'paid') return null;

    final raw = m['date'];
    if (raw is! Timestamp) return null;

    final items = <_OrderItem>[];
    final rawItems = m['items'];
    if (rawItems is List) {
      for (final it in rawItems) {
        if (it is! Map) continue;
        final name = (it['name'] ?? '').toString().trim();
        if (name.isEmpty) continue;
        final qty = _d(it['quantity'] ?? 1);
        final subtotal =
            it['subtotal'] != null ? _d(it['subtotal']) : _d(it['price']) * qty;
        items.add(_OrderItem(name, qty, subtotal));
      }
    }

    final total = m['totalAmount'] != null
        ? _d(m['totalAmount'])
        : items.fold<double>(0, (a, b) => a + b.subtotal);

    return _Order(date: raw.toDate(), total: total, items: items);
  }
}

class _MenuStat {
  final String name;
  double qty = 0;
  double revenue = 0;
  _MenuStat(this.name);
}

class _Bucket {
  final String label;
  double income = 0;
  double expense = 0;
  _Bucket(this.label);
}

// ================= HALAMAN =================

class LaporanOwner extends StatefulWidget {
  const LaporanOwner({super.key});

  @override
  State<LaporanOwner> createState() => _LaporanOwnerState();
}

class _LaporanOwnerState extends State<LaporanOwner> {
  static const Color primary = Color(0xFF143C2D);
  static const Color textColor = Color(0xFF17212D);
  static const Color muted = Color(0xFF758078);
  static const Color income = Color(0xFF21834B);
  static const Color expense = Color(0xFFC17B19);
  static const Color danger = Color(0xFFC74638);
  static const Color soft = Color(0xFFF4F8F5);

  _Period _period = _Period.bulanIni;
  DateTimeRange? _custom;
  String _typeFilter = 'Semua';
  int _visibleCount = 20;

  ReportData? _exportData; // data laporan yang sedang tampil (untuk ekspor)
  bool _exporting = false;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _stockSub;
  _Inventory? _inventory;
  bool _inventoryError = false;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _orderSub;
  List<_Order>? _orders;
  bool _ordersError = false;
  bool _showAllMenus = false;

  late _Range _range;
  late Stream<QuerySnapshot<Map<String, dynamic>>> _stream;

  @override
  void initState() {
    super.initState();
    _apply();
    _listenInventory();
  }

  @override
  void dispose() {
    _stockSub?.cancel();
    _orderSub?.cancel();
    super.dispose();
  }

  // Pesanan Kasir pada periode terpilih (untuk menu terlaris dan jam ramai).
  void _listenOrders() {
    _orderSub?.cancel();
    _orders = null;
    _ordersError = false;
    _showAllMenus = false;

    _orderSub = FirebaseFirestore.instance
        .collection('orders')
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(_range.start))
        .where('date', isLessThan: Timestamp.fromDate(_range.end))
        .snapshots()
        .listen(
      (snap) {
        final list = <_Order>[];
        for (final doc in snap.docs) {
          final o = _Order.fromDoc(doc);
          if (o != null) list.add(o);
        }
        if (!mounted) return;
        setState(() {
          _orders = list;
          _ordersError = false;
        });
      },
      onError: (Object e) {
        if (mounted) setState(() => _ordersError = true);
      },
    );
  }

  // Nilai persediaan = stok x harga satuan (rumus sama dengan halaman Bahan).
  void _listenInventory() {
    _stockSub = StockFirestoreService.watchStocks().listen(
      (snap) {
        double total = 0;
        int missing = 0;
        final values = <_InvItem>[];

        for (final doc in snap.docs) {
          final m = doc.data();
          final stock = _d(m['stockQty']);
          final price = _d(m['pricePerUnit'] ?? m['price'] ?? m['harga']);
          if (price <= 0) {
            missing++;
            continue;
          }
          final value = stock * price;
          total += value;
          if (value > 0) {
            values.add(_InvItem(
              (m['name'] ?? '-').toString(),
              (m['unit'] ?? '').toString(),
              stock,
              price,
            ));
          }
        }
        values.sort((a, b) => b.value.compareTo(a.value));

        if (!mounted) return;
        setState(() {
          _inventory = _Inventory(
            total: total,
            itemCount: snap.docs.length,
            missingPrice: missing,
            top: values.take(5).toList(),
          );
          _inventoryError = false;
        });
      },
      onError: (Object e) {
        if (mounted) setState(() => _inventoryError = true);
      },
    );
  }

  // Menghitung ulang rentang dan membuat stream baru. Dipanggil di initState
  // atau di dalam setState saat periode berubah.
  void _apply() {
    _range = _computeRange();
    _stream = FirebaseFirestore.instance
        .collection('financial_transactions')
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(_range.prevStart))
        .where('date', isLessThan: Timestamp.fromDate(_range.end))
        .orderBy('date', descending: true)
        .snapshots();
    _visibleCount = 20;
    _listenOrders();
  }

  _Range _computeRange() {
    final now = DateTime.now();
    final y = now.year, m = now.month, d = now.day;

    switch (_period) {
      case _Period.hariIni:
        return _Range(DateTime(y, m, d), DateTime(y, m, d + 1), DateTime(y, m, d - 1));
      case _Period.mingguIni:
        final monday = DateTime(y, m, d - (now.weekday - 1));
        return _Range(
          monday,
          DateTime(monday.year, monday.month, monday.day + 7),
          DateTime(monday.year, monday.month, monday.day - 7),
        );
      case _Period.bulanIni:
        return _Range(DateTime(y, m, 1), DateTime(y, m + 1, 1), DateTime(y, m - 1, 1));
      case _Period.tahunIni:
        return _Range(DateTime(y, 1, 1), DateTime(y + 1, 1, 1), DateTime(y - 1, 1, 1));
      case _Period.kustom:
        final c = _custom;
        if (c == null) {
          return _Range(DateTime(y, m, 1), DateTime(y, m + 1, 1), DateTime(y, m - 1, 1));
        }
        final s = DateTime(c.start.year, c.start.month, c.start.day);
        final e = DateTime(c.end.year, c.end.month, c.end.day + 1);
        final days = e.difference(s).inDays < 1 ? 1 : e.difference(s).inDays;
        return _Range(s, e, DateTime(s.year, s.month, s.day - days));
    }
  }

  Future<void> _selectPeriod(_Period p) async {
    if (p == _Period.kustom) {
      final now = DateTime.now();
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2024),
        lastDate: DateTime(now.year + 1, 12, 31),
        initialDateRange: _custom,
        helpText: 'Pilih rentang tanggal',
        saveText: 'Terapkan',
      );
      if (picked == null || !mounted) return;
      setState(() {
        _period = p;
        _custom = picked;
        _apply();
      });
      return;
    }
    setState(() {
      _period = p;
      _apply();
    });
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snapshot) {
        _exportData = null;
        final body = <Widget>[];

        if (snapshot.hasError) {
          body.add(_message(
            Icons.lock_outline_rounded,
            'Data keuangan tidak bisa dibaca',
            snapshot.error is FirebaseException &&
                    (snapshot.error as FirebaseException).code == 'permission-denied'
                ? 'Owner belum punya izin membaca financial_transactions. '
                    'Tambahkan aturan baca untuk role owner di Firestore Rules.'
                : 'Terjadi kesalahan saat memuat data. Coba lagi nanti.',
          ));
        } else if (!snapshot.hasData) {
          body.add(const Padding(
            padding: EdgeInsets.symmetric(vertical: 50),
            child: Center(child: CircularProgressIndicator(color: primary)),
          ));
        } else {
          body.addAll(_buildReport(snapshot.data!.docs));
        }

        final children = <Widget>[
          _buildTitle(),
          const SizedBox(height: 14),
          _buildPeriodChips(),
          const SizedBox(height: 8),
          Text(
            _range.label,
            style: const TextStyle(color: muted, fontSize: 12),
          ),
          const SizedBox(height: 14),
          ...body,
        ];

        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          children: children,
        );
      },
    );
  }

  List<Widget> _buildReport(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final all = <_Txn>[];
    for (final doc in docs) {
      final t = _Txn.fromDoc(doc);
      if (t != null) all.add(t);
    }

    final cur = all
        .where((t) => !t.date.isBefore(_range.start) && t.date.isBefore(_range.end))
        .toList();
    final prev = all
        .where((t) => !t.date.isBefore(_range.prevStart) && t.date.isBefore(_range.start))
        .toList();

    final curTotals = _Totals.of(cur);
    final prevTotals = _Totals.of(prev);

    _exportData = cur.isEmpty ? null : _makeExportData(cur, curTotals, prevTotals);

    if (cur.isEmpty) {
      return [
        _message(
          Icons.receipt_long_outlined,
          'Belum ada transaksi',
          'Tidak ada pendapatan maupun pengeluaran pada periode ini.',
        ),
        const SizedBox(height: 20),
        ..._buildSalesInsights(0),
        _buildInventory(),
      ];
    }

    return [
      _buildProfitCard(curTotals, prevTotals),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: _buildMiniCard(
              'Pendapatan',
              curTotals.income,
              prevTotals.income,
              income,
              Icons.trending_up_rounded,
              higherIsBetter: true,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _buildMiniCard(
              'Pengeluaran',
              curTotals.expense,
              prevTotals.expense,
              expense,
              Icons.trending_down_rounded,
              higherIsBetter: false,
            ),
          ),
        ],
      ),
      if (curTotals.orders > 0 || prevTotals.orders > 0) ...[
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _buildMiniCard(
                'Jumlah Pesanan',
                curTotals.orders.toDouble(),
                prevTotals.orders.toDouble(),
                const Color(0xFF4776B8),
                Icons.receipt_long_outlined,
                higherIsBetter: true,
                isCount: true,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildMiniCard(
                'Rata-rata / Pesanan',
                curTotals.avgOrder ?? 0,
                prevTotals.avgOrder ?? 0,
                const Color(0xFF8052B5),
                Icons.local_offer_outlined,
                higherIsBetter: true,
              ),
            ),
          ],
        ),
      ],
      const SizedBox(height: 8),
      Text(
        'Perubahan dibandingkan periode sebelumnya (${_range.prevLabel}).',
        style: const TextStyle(color: muted, fontSize: 10.5),
      ),
      const SizedBox(height: 20),
      _buildTrendChart(cur),
      const SizedBox(height: 20),
      _buildExpenseByCategory(cur, curTotals.expense),
      const SizedBox(height: 20),
      _buildIncomeSources(cur, curTotals.income),
      const SizedBox(height: 20),
      ..._buildSalesInsights(curTotals.orderRevenue),
      _buildInventory(),
      const SizedBox(height: 20),
      ..._buildTransactionList(cur),
    ];
  }

  // ---------- judul & filter ----------

  Widget _buildTitle() {
    final canExport = _exportData != null && !_exporting;

    return Row(
      children: [
        const Icon(Icons.bar_chart_rounded, color: primary, size: 28),
        const SizedBox(width: 10),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Laporan Keuangan',
                style: TextStyle(
                  color: primary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Pantau pendapatan, pengeluaran, dan laba outlet',
                style: TextStyle(color: muted, fontSize: 11.5),
              ),
            ],
          ),
        ),
        if (_exporting)
          const Padding(
            padding: EdgeInsets.all(12),
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: primary),
            ),
          )
        else
          PopupMenuButton<String>(
            enabled: canExport,
            tooltip: 'Ekspor laporan',
            onSelected: _export,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            icon: Icon(
              Icons.ios_share_rounded,
              color: canExport ? primary : muted.withValues(alpha: 0.5),
            ),
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'pdf',
                child: Row(
                  children: [
                    Icon(Icons.picture_as_pdf_outlined, size: 20, color: primary),
                    SizedBox(width: 10),
                    Text('Ekspor PDF'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'xlsx',
                child: Row(
                  children: [
                    Icon(Icons.table_chart_outlined, size: 20, color: primary),
                    SizedBox(width: 10),
                    Text('Ekspor Excel'),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }

  // ---------- ekspor ----------

  ReportData _makeExportData(List<_Txn> cur, _Totals curTotals, _Totals prevTotals) {
    final byCategory = <String, double>{};
    double qris = 0, tunai = 0, kasirLain = 0, manual = 0;

    for (final t in cur) {
      if (!t.isIncome) {
        byCategory[t.category] = (byCategory[t.category] ?? 0) + t.amount;
      } else if (t.paymentMethod == 'QRIS') {
        qris += t.amount;
      } else if (t.paymentMethod == 'CASH') {
        tunai += t.amount;
      } else if (t.source == 'kasir' || t.paymentMethod != null) {
        kasirLain += t.amount;
      } else {
        manual += t.amount;
      }
    }
    final categories = byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    String two(int v) => v.toString().padLeft(2, '0');
    String tag(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';
    final last = DateTime(_range.end.year, _range.end.month, _range.end.day - 1);
    final fileTag = tag(_range.start) == tag(last)
        ? tag(_range.start)
        : '${tag(_range.start)}_sd_${tag(last)}';

    return ReportData(
      periodLabel: _range.label,
      prevLabel: _range.prevLabel,
      fileTag: fileTag,
      income: curTotals.income,
      expense: curTotals.expense,
      prevIncome: prevTotals.income,
      prevExpense: prevTotals.expense,
      count: curTotals.count,
      expenseByCategory: categories,
      orders: curTotals.orders,
      prevOrders: prevTotals.orders,
      avgOrder: curTotals.avgOrder,
      prevAvgOrder: prevTotals.avgOrder,
      inventoryValue: _inventory?.total,
      inventoryMissing: _inventory?.missingPrice ?? 0,
      qris: qris,
      tunai: tunai,
      kasirLainnya: kasirLain,
      manual: manual,
      menus: _menuStats(_orders ?? const <_Order>[])
          .map((m) => ReportMenu(name: m.name, qty: m.qty, revenue: m.revenue))
          .toList(),
      busiestHour: _peakHourLabel(_orders ?? const <_Order>[]),
      generatedAt: DateTime.now(),
      transactions: cur
          .map((t) => ReportTxn(
                isIncome: t.isIncome,
                amount: t.amount,
                category: t.category,
                description: t.description,
                paymentMethod: t.paymentMethod,
                sourceLabel: t.source == 'kasir' ? 'Kasir' : 'Dicatat Admin',
                date: t.date,
              ))
          .toList(),
    );
  }

  Future<void> _export(String kind) async {
    final data = _exportData;
    if (data == null || _exporting) return;

    setState(() => _exporting = true);
    try {
      if (kind == 'pdf') {
        await shareReportPdf(data);
      } else {
        await shareReportExcel(data);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Gagal membuat file: $e'),
            backgroundColor: danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Widget _buildPeriodChips() {
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        children: _Period.values.map((p) {
          final active = p == _period;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(_periodLabels[p]!),
              avatar: p == _Period.kustom
                  ? Icon(
                      Icons.date_range_rounded,
                      size: 16,
                      color: active ? Colors.white : primary,
                    )
                  : null,
              selected: active,
              onSelected: (_) => _selectPeriod(p),
              showCheckmark: false,
              selectedColor: primary,
              backgroundColor: Colors.white,
              side: BorderSide(color: primary.withValues(alpha: 0.12)),
              labelStyle: TextStyle(
                color: active ? Colors.white : primary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ---------- kartu ringkasan ----------

  Widget _delta(
    double cur,
    double prev, {
    required bool higherIsBetter,
    bool onDark = false,
  }) {
    if (prev == 0 && cur == 0) return const SizedBox.shrink();

    String text;
    bool up;
    if (prev == 0) {
      text = 'Baru';
      up = cur > 0;
    } else {
      final pct = (cur - prev) / prev.abs() * 100;
      up = pct >= 0;
      text = '${pct.abs().toStringAsFixed(pct.abs() < 10 ? 1 : 0).replaceAll('.', ',')}%';
    }

    final good = up == higherIsBetter;
    final color = onDark ? Colors.white : (good ? income : danger);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
          size: 13,
          color: color,
        ),
        const SizedBox(width: 2),
        Text(
          text,
          style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }

  Widget _buildProfitCard(_Totals cur, _Totals prev) {
    final isProfit = cur.profit >= 0;
    final margin = cur.margin;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isProfit ? primary : const Color(0xFF8E2F25),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isProfit ? 'Laba Bersih' : 'Rugi Bersih',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _rupiah(cur.profit),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                margin == null ? 'Margin -' : 'Margin ${_percent(margin)}%',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const Spacer(),
              _delta(cur.profit, prev.profit, higherIsBetter: true, onDark: true),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${cur.count} transaksi pada periode ini',
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniCard(
    String title,
    double cur,
    double prev,
    Color color,
    IconData icon, {
    required bool higherIsBetter,
    bool isCount = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: primary.withValues(alpha: 0.07)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 6),
              Text(title, style: const TextStyle(color: muted, fontSize: 11.5)),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              isCount ? '${cur.round()}' : _rupiah(cur),
              style: TextStyle(color: color, fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 6),
          _delta(cur, prev, higherIsBetter: higherIsBetter),
        ],
      ),
    );
  }

  // ---------- grafik tren ----------

  List<_Bucket> _buckets(List<_Txn> cur) {
    final totalDays =
        ((_range.end.millisecondsSinceEpoch - _range.start.millisecondsSinceEpoch) /
                86400000)
            .round();

    late final int count;
    late final String Function(int) labelOf;
    late final int Function(DateTime) indexOf;

    if (totalDays <= 1) {
      count = 24;
      labelOf = (i) => i.toString().padLeft(2, '0');
      indexOf = (d) => d.hour;
    } else if (totalDays <= 31) {
      count = totalDays;
      labelOf = (i) {
        final day = DateTime(_range.start.year, _range.start.month, _range.start.day + i);
        return '${day.day}';
      };
      indexOf = (d) => DateTime(d.year, d.month, d.day)
          .difference(_range.start)
          .inDays;
    } else {
      final last = DateTime(_range.end.year, _range.end.month, _range.end.day - 1);
      count = (last.year - _range.start.year) * 12 + last.month - _range.start.month + 1;
      labelOf = (i) {
        final month = DateTime(_range.start.year, _range.start.month + i, 1);
        return _monthShort[month.month - 1];
      };
      indexOf = (d) => (d.year - _range.start.year) * 12 + d.month - _range.start.month;
    }

    final buckets = List.generate(count, (i) => _Bucket(labelOf(i)));
    for (final t in cur) {
      final i = indexOf(t.date);
      if (i < 0 || i >= count) continue;
      if (t.isIncome) {
        buckets[i].income += t.amount;
      } else {
        buckets[i].expense += t.amount;
      }
    }
    return buckets;
  }

  Widget _sectionCard({required String title, String? trailing, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.05),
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
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: textColor,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (trailing != null)
                Text(trailing, style: const TextStyle(color: muted, fontSize: 11)),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _buildTrendChart(List<_Txn> cur) {
    final buckets = _buckets(cur);
    double maxValue = 0;
    for (final b in buckets) {
      if (b.income > maxValue) maxValue = b.income;
      if (b.expense > maxValue) maxValue = b.expense;
    }
    const maxBar = 110.0;
    final step = buckets.length <= 7 ? 1 : (buckets.length / 6).ceil();

    Widget legend(String label, Color color) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(label, style: const TextStyle(color: muted, fontSize: 10)),
          ],
        );

    return _sectionCard(
      title: 'Tren Pendapatan & Pengeluaran',
      child: maxValue <= 0
          ? const Text(
              'Belum ada nilai untuk digambarkan.',
              style: TextStyle(color: muted, fontSize: 12),
            )
          : Column(
              children: [
                SizedBox(
                  height: maxBar + 26,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final slot = constraints.maxWidth / buckets.length;
                      final barW = ((slot - 4) / 2).clamp(2.0, 9.0).toDouble();
                      double h(double v) => (v <= 0)
                          ? 0.0
                          : (v / maxValue * maxBar).clamp(3.0, maxBar).toDouble();

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: List.generate(buckets.length, (i) {
                          final b = buckets[i];
                          return SizedBox(
                            width: slot,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Container(
                                      width: barW,
                                      height: h(b.income),
                                      decoration: BoxDecoration(
                                        color: income,
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                    SizedBox(width: barW > 3 ? 2 : 1),
                                    Container(
                                      width: barW,
                                      height: h(b.expense),
                                      decoration: BoxDecoration(
                                        color: expense,
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                SizedBox(
                                  height: 14,
                                  child: i % step == 0
                                      ? FittedBox(
                                          child: Text(
                                            b.label,
                                            style: const TextStyle(
                                              color: muted,
                                              fontSize: 10,
                                            ),
                                          ),
                                        )
                                      : null,
                                ),
                              ],
                            ),
                          );
                        }),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    legend('Pendapatan', income),
                    const SizedBox(width: 16),
                    legend('Pengeluaran', expense),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Nilai tertinggi: ${_rupiah(maxValue)}',
                  style: const TextStyle(color: muted, fontSize: 10),
                ),
              ],
            ),
    );
  }

  // ---------- porsi per kategori ----------

  Widget _shareRow(String label, double value, double total, Color color, {String? note}) {
    final share = total <= 0 ? 0.0 : (value / total).clamp(0.0, 1.0).toDouble();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: textColor,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${_rupiah(value)}  •  ${_percent(share * 100)}%',
                style: const TextStyle(color: muted, fontSize: 11.5),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: share,
            minHeight: 7,
            color: color,
            backgroundColor: soft,
            borderRadius: BorderRadius.circular(6),
          ),
          if (note != null) ...[
            const SizedBox(height: 4),
            Text(note, style: const TextStyle(color: muted, fontSize: 10)),
          ],
        ],
      ),
    );
  }

  Widget _buildExpenseByCategory(List<_Txn> cur, double totalExpense) {
    final byCategory = <String, double>{};
    for (final t in cur.where((t) => !t.isIncome)) {
      byCategory[t.category] = (byCategory[t.category] ?? 0) + t.amount;
    }
    final entries = byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return _sectionCard(
      title: 'Pengeluaran per Kategori',
      trailing: _rupiah(totalExpense),
      child: entries.isEmpty
          ? const Text(
              'Tidak ada pengeluaran pada periode ini.',
              style: TextStyle(color: muted, fontSize: 12),
            )
          : Column(
              children: entries
                  .map((e) => _shareRow(e.key, e.value, totalExpense, expense))
                  .toList(),
            ),
    );
  }

  // ---------- sumber pendapatan ----------

  Widget _buildIncomeSources(List<_Txn> cur, double totalIncome) {
    double qris = 0, tunai = 0, kasirLain = 0, lain = 0;
    for (final t in cur.where((t) => t.isIncome)) {
      if (t.paymentMethod == 'QRIS') {
        qris += t.amount;
      } else if (t.paymentMethod == 'CASH') {
        tunai += t.amount;
      } else if (t.source == 'kasir' || t.paymentMethod != null) {
        // Penjualan Kasir dengan metode selain QRIS/tunai (mis. data lama).
        kasirLain += t.amount;
      } else {
        lain += t.amount;
      }
    }

    return _sectionCard(
      title: 'Sumber Pendapatan',
      trailing: _rupiah(totalIncome),
      child: totalIncome <= 0
          ? const Text(
              'Tidak ada pendapatan pada periode ini.',
              style: TextStyle(color: muted, fontSize: 12),
            )
          : Column(
              children: [
                if (qris > 0)
                  _shareRow('Penjualan Kasir - QRIS', qris, totalIncome, income),
                if (tunai > 0)
                  _shareRow('Penjualan Kasir - Tunai', tunai, totalIncome, income),
                if (kasirLain > 0)
                  _shareRow(
                    'Penjualan Kasir - Metode lain',
                    kasirLain,
                    totalIncome,
                    income,
                  ),
                if (lain > 0)
                  _shareRow(
                    'Dicatat manual oleh Admin',
                    lain,
                    totalIncome,
                    const Color(0xFF4776B8),
                  ),
              ],
            ),
    );
  }

  // ---------- menu terlaris & jam ramai ----------

  List<_MenuStat> _menuStats(List<_Order> orders) {
    final map = <String, _MenuStat>{};
    for (final o in orders) {
      for (final i in o.items) {
        final key = i.name.toLowerCase();
        final stat = map.putIfAbsent(key, () => _MenuStat(i.name));
        stat.qty += i.qty;
        stat.revenue += i.subtotal;
      }
    }
    final list = map.values.toList()
      ..sort((a, b) {
        final c = b.qty.compareTo(a.qty);
        return c != 0 ? c : b.revenue.compareTo(a.revenue);
      });
    return list;
  }

  List<int> _hourCounts(List<_Order> orders) {
    final counts = List<int>.filled(24, 0);
    for (final o in orders) {
      counts[o.date.hour]++;
    }
    return counts;
  }

  String? _peakHourLabel(List<_Order> orders) {
    if (orders.isEmpty) return null;
    final counts = _hourCounts(orders);
    final maxC = counts.reduce((a, b) => a > b ? a : b);
    if (maxC == 0) return null;
    final peak = counts.indexOf(maxC);
    return '${_two(peak)}.00 - ${_two(peak)}.59 ($maxC pesanan)';
  }

  List<Widget> _buildSalesInsights(double kasirRevenue) {
    return [
      _buildMenuRanking(kasirRevenue),
      const SizedBox(height: 20),
      _buildBusyHours(),
      const SizedBox(height: 20),
    ];
  }

  Widget _ordersHint(String text, {bool error = false}) => Text(
        text,
        style: TextStyle(color: error ? danger : muted, fontSize: 12),
      );

  Widget _buildMenuRanking(double kasirRevenue) {
    final orders = _orders;
    String? trailing;
    Widget body;

    if (_ordersError) {
      body = _ordersHint(
        'Data pesanan tidak bisa dibaca. Owner perlu izin baca pada koleksi '
        'orders di Firestore Rules.',
        error: true,
      );
    } else if (orders == null) {
      body = _ordersHint('Memuat data pesanan...');
    } else if (orders.isEmpty) {
      body = _ordersHint('Belum ada pesanan pada periode ini.');
    } else {
      trailing = '${orders.length} pesanan';
      final stats = _menuStats(orders);
      final shown = _showAllMenus ? stats : stats.take(5).toList();
      final maxQty = stats.isEmpty ? 0.0 : stats.first.qty;
      final ordersTotal = orders.fold<double>(0, (a, o) => a + o.total);
      final gap = (ordersTotal - kasirRevenue).abs();

      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (stats.isEmpty)
            _ordersHint('Pesanan pada periode ini tidak memuat rincian menu.')
          else
            ...List.generate(shown.length, (i) => _menuRow(i + 1, shown[i], maxQty)),
          if (stats.length > 5)
            Center(
              child: TextButton(
                onPressed: () => setState(() => _showAllMenus = !_showAllMenus),
                child: Text(
                  _showAllMenus ? 'Tampilkan lebih sedikit' : 'Tampilkan semua (${stats.length} menu)',
                  style: const TextStyle(color: primary, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          if (gap >= 1)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1DE),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Total pesanan ${_rupiah(ordersTotal)}, sedangkan pendapatan Kasir '
                'di keuangan ${_rupiah(kasirRevenue)}. Selisih ini bisa berasal dari '
                'pesanan yang belum tercatat ke keuangan.',
                style: const TextStyle(color: Color(0xFF8A5A10), fontSize: 11, height: 1.4),
              ),
            ),
        ],
      );
    }

    return _sectionCard(title: 'Menu Terlaris', trailing: trailing, child: body);
  }

  Widget _menuRow(int rank, _MenuStat stat, double maxQty) {
    final share =
        maxQty <= 0 ? 0.0 : (stat.qty / maxQty).clamp(0.0, 1.0).toDouble();
    final top = rank <= 3;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: top ? primary : soft,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    '$rank',
                    style: TextStyle(
                      color: top ? Colors.white : muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  stat.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: textColor,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${_fmtQ(stat.qty)} terjual',
                style: const TextStyle(
                  color: muted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: share,
            minHeight: 6,
            color: top ? income : const Color(0xFF9DB5A5),
            backgroundColor: soft,
            borderRadius: BorderRadius.circular(6),
          ),
          const SizedBox(height: 3),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              _rupiah(stat.revenue),
              style: const TextStyle(color: muted, fontSize: 10.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBusyHours() {
    final orders = _orders;
    Widget body;

    if (_ordersError) {
      body = _ordersHint('Data pesanan tidak bisa dibaca.', error: true);
    } else if (orders == null) {
      body = _ordersHint('Memuat data pesanan...');
    } else if (orders.isEmpty) {
      body = _ordersHint('Belum ada pesanan pada periode ini.');
    } else {
      final counts = _hourCounts(orders);
      final maxC = counts.reduce((a, b) => a > b ? a : b);
      final peak = counts.indexOf(maxC);
      const maxBar = 90.0;

      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: maxBar + 22,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(24, (h) {
                final raw = maxC == 0 ? 0.0 : counts[h] / maxC * maxBar;
                final height = counts[h] == 0 ? 0.0 : (raw < 3.0 ? 3.0 : raw);
                return Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        height: height,
                        decoration: BoxDecoration(
                          color: h == peak ? income : const Color(0xFF9DB5A5),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        height: 14,
                        child: h % 6 == 0
                            ? FittedBox(
                                child: Text(
                                  _two(h),
                                  style: const TextStyle(color: muted, fontSize: 10),
                                ),
                              )
                            : null,
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Jam tersibuk: ${_peakHourLabel(orders)}',
            style: const TextStyle(
              color: textColor,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          const Text(
            'Berdasarkan jumlah pesanan per jam, menurut waktu pesanan dibuat.',
            style: TextStyle(color: muted, fontSize: 10.5),
          ),
        ],
      );
    }

    return _sectionCard(title: 'Jam Ramai', child: body);
  }

  // ---------- nilai persediaan ----------

  Widget _buildInventory() {
    final inv = _inventory;

    Widget body;
    if (_inventoryError) {
      body = const Text(
        'Data stok gagal dimuat.',
        style: TextStyle(color: danger, fontSize: 12),
      );
    } else if (inv == null) {
      body = const Text(
        'Memuat data stok...',
        style: TextStyle(color: muted, fontSize: 12),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Stok saat ini dikali harga satuan tiap bahan, dan tidak bergantung '
            'pada periode yang dipilih. Harga harus sesuai satuan stok (stok dalam '
            'Gram berarti harga per Gram). Rincian perhitungan ada di bawah tiap bahan.',
            style: TextStyle(color: muted, fontSize: 11, height: 1.4),
          ),
          const SizedBox(height: 12),
          if (inv.top.isEmpty)
            const Text(
              'Belum ada bahan dengan harga satuan dan stok.',
              style: TextStyle(color: muted, fontSize: 12),
            )
          else ...[
            const Text(
              'Nilai terbesar',
              style: TextStyle(
                color: textColor,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            ...inv.top.map(
              (e) => _shareRow(
                e.name,
                e.value,
                inv.total,
                const Color(0xFF4776B8),
                note: '${_fmtQ(e.stock)} ${e.unit} x ${_rupiah(e.price)} per ${e.unit}',
              ),
            ),
          ],
          if (inv.missingPrice > 0)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1DE),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${inv.missingPrice} dari ${inv.itemCount} bahan belum punya harga '
                'satuan, sehingga belum masuk hitungan.',
                style: const TextStyle(color: Color(0xFF8A5A10), fontSize: 11),
              ),
            ),
        ],
      );
    }

    return _sectionCard(
      title: 'Nilai Persediaan Saat Ini',
      trailing: inv == null ? null : _rupiah(inv.total),
      child: body,
    );
  }

  // ---------- daftar transaksi ----------

  List<Widget> _buildTransactionList(List<_Txn> cur) {
    final filtered = cur.where((t) {
      if (_typeFilter == 'Pendapatan') return t.isIncome;
      if (_typeFilter == 'Pengeluaran') return !t.isIncome;
      return true;
    }).toList();
    final shown = filtered.take(_visibleCount).toList();

    return [
      Row(
        children: [
          const Expanded(
            child: Text(
              'Rincian Transaksi',
              style: TextStyle(
                color: textColor,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            '${filtered.length} transaksi',
            style: const TextStyle(color: muted, fontSize: 11.5),
          ),
        ],
      ),
      const SizedBox(height: 10),
      SizedBox(
        height: 38,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: ['Semua', 'Pendapatan', 'Pengeluaran'].map((f) {
            final active = f == _typeFilter;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(f),
                selected: active,
                onSelected: (_) => setState(() {
                  _typeFilter = f;
                  _visibleCount = 20;
                }),
                showCheckmark: false,
                selectedColor: primary,
                backgroundColor: Colors.white,
                side: BorderSide(color: primary.withValues(alpha: 0.12)),
                labelStyle: TextStyle(
                  color: active ? Colors.white : primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            );
          }).toList(),
        ),
      ),
      const SizedBox(height: 10),
      if (shown.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Text(
            'Tidak ada transaksi untuk filter ini.',
            style: TextStyle(color: muted, fontSize: 12),
          ),
        )
      else
        ...shown.map(_transactionTile),
      if (filtered.length > shown.length)
        Center(
          child: TextButton(
            onPressed: () => setState(() => _visibleCount += 20),
            child: Text(
              'Tampilkan lebih banyak (${filtered.length - shown.length})',
              style: const TextStyle(color: primary, fontWeight: FontWeight.w700),
            ),
          ),
        ),
    ];
  }

  Widget _transactionTile(_Txn t) {
    final color = t.isIncome ? income : expense;
    final sourceLabel = t.source == 'kasir' ? 'Kasir' : 'Dicatat Admin';
    final pm = t.paymentMethod == 'CASH'
        ? 'Tunai'
        : (t.paymentMethod == 'QRIS'
            ? 'QRIS'
            : (t.paymentMethod != null ? 'Metode lain' : null));

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: primary.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              t.isIncome ? Icons.south_west_rounded : Icons.north_east_rounded,
              color: color,
              size: 20,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.category,
                  style: const TextStyle(
                    color: textColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (t.description.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    t.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: muted, fontSize: 11),
                  ),
                ],
                const SizedBox(height: 3),
                Text(
                  [
                    '${_dateLabel(t.date)}, ${_timeLabel(t.date)}',
                    sourceLabel,
                    ?pm,
                  ].join(' • '),
                  style: const TextStyle(color: muted, fontSize: 10),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${t.isIncome ? '+' : '-'}${_rupiah(t.amount)}',
                style: TextStyle(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (t.receipt != null)
                InkWell(
                  onTap: () => _showReceipt(t.receipt!),
                  child: const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Icon(Icons.attach_file_rounded, size: 17, color: muted),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // Lampiran Admin saat ini disimpan sebagai path file di perangkat Admin,
  // sehingga tidak bisa dibuka dari perangkat Owner. Bila nanti berupa URL
  // (mis. Firebase Storage), gambar langsung ditampilkan.
  void _showReceipt(String ref) {
    final isUrl = ref.startsWith('http://') || ref.startsWith('https://');
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Lampiran Transaksi',
          style: TextStyle(color: primary, fontWeight: FontWeight.w800),
        ),
        content: isUrl
            ? ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  ref,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) =>
                      const Text('Gambar tidak dapat dimuat.'),
                ),
              )
            : const Text(
                'Lampiran ini tersimpan di perangkat Admin dan belum bisa '
                'dibuka dari akun Owner.',
                style: TextStyle(fontSize: 13),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Widget _message(IconData icon, String title, String detail) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Icon(icon, color: muted, size: 38),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              color: primary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: const TextStyle(color: muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}