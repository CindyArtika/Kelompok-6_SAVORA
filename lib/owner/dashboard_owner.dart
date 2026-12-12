import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:tubes_pemmob/services/stock_firestore_service.dart';

// Isi Beranda Owner. Seluruh angka dibaca dari Firestore:
// - stok_bahan             -> total bahan, stok kritis
// - pengajuan_stok_bahan   -> pengajuan yang menunggu persetujuan Owner
// - financial_transactions -> ringkasan keuangan dan grafik 7 hari
//
// Header (ikon notifikasi/profil) tetap dibuat oleh OwnerHome dan dikirim
// lewat parameter [header]. Tiap sumber data punya status error sendiri,
// sehingga satu koleksi gagal dibaca tidak merusak bagian lain.

// Status yang menandai pengajuan menunggu keputusan Owner. Nilai ini
// mengikuti rules Firestore dan harus sama dengan yang ditulis halaman Admin.
const String _statusMenungguOwner = 'Menunggu Persetujuan Owner';

// ================= HELPER =================

double _d(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse('${value ?? ''}'.replaceAll(',', '.')) ?? 0;
}

String _fmtQty(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : value.toStringAsFixed(1);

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

String _timeAgo(DateTime time) {
  final now = DateTime.now();
  final diff = now.difference(time);
  if (diff.inMinutes < 1) return 'Baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} mnt lalu';
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(time.year, time.month, time.day);
  final dayDiff = today.difference(day).inDays;
  if (dayDiff == 0) return '${diff.inHours} jam lalu';
  if (dayDiff == 1) return 'Kemarin';
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
  return '${time.day} ${months[time.month - 1]}';
}

bool _isPermissionDenied(Object error) =>
    error is FirebaseException && error.code == 'permission-denied';

// ================= MODEL RINGAN =================

class _StockItem {
  final String name;
  final String unit;
  final double stock;
  final double critical;

  const _StockItem({
    required this.name,
    required this.unit,
    required this.stock,
    required this.critical,
  });

  // Rumus sama dengan halaman Bahan Owner: memakai criticalThreshold bila
  // ada, jika tidak 50% dari minimumThreshold.
  factory _StockItem.fromMap(Map<String, dynamic> map) {
    final minimum = _d(map['minimumThreshold']);
    final stored = map['criticalThreshold'];
    final critical =
        (stored is num && stored > 0) ? stored.toDouble() : minimum * 0.5;
    return _StockItem(
      name: (map['name'] ?? '-').toString(),
      unit: (map['unit'] ?? '').toString(),
      stock: _d(map['stockQty']),
      critical: critical,
    );
  }

  bool get isCritical => stock <= critical;
  String get stockLabel => '${_fmtQty(stock)} $unit'.trim();
}

class _Txn {
  final bool isIncome;
  final double amount;
  final String category;
  final String? paymentMethod;
  final DateTime date;

  const _Txn({
    required this.isIncome,
    required this.amount,
    required this.category,
    required this.paymentMethod,
    required this.date,
  });

  factory _Txn.fromMap(Map<String, dynamic> map) {
    final rawDate = map['date'];
    final pm = map['paymentMethod'];
    return _Txn(
      isIncome: map['type'] == 'income',
      amount: _d(map['amount']),
      category: (map['category'] ?? '-').toString(),
      paymentMethod: pm?.toString().toUpperCase(),
      date: rawDate is Timestamp ? rawDate.toDate() : DateTime.now(),
    );
  }
}

class _Finance {
  final double todayIncome;
  final double todayExpense;
  final double monthIncome;
  final double monthExpense;
  final List<DateTime> days;
  final List<double> dailyIncome;
  final List<double> dailyExpense;

  const _Finance({
    required this.todayIncome,
    required this.todayExpense,
    required this.monthIncome,
    required this.monthExpense,
    required this.days,
    required this.dailyIncome,
    required this.dailyExpense,
  });

  double get monthProfit => monthIncome - monthExpense;
}

class _Activity {
  final DateTime time;
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Color iconColor;

  const _Activity({
    required this.time,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.iconColor,
  });
}

// ================= WIDGET =================

class OwnerDashboardContent extends StatefulWidget {
  final Widget header;
  final ValueChanged<int> onChangeTab;

  const OwnerDashboardContent({
    super.key,
    required this.header,
    required this.onChangeTab,
  });

  @override
  State<OwnerDashboardContent> createState() => _OwnerDashboardContentState();
}

class _OwnerDashboardContentState extends State<OwnerDashboardContent> {
  static const Color primary = Color(0xFF143C2D);
  static const Color textColor = Color(0xFF17212D);
  static const Color muted = Color(0xFF758078);
  static const Color income = Color(0xFF21834B);
  static const Color expense = Color(0xFFC17B19);
  static const Color danger = Color(0xFFC74638);

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _stockSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _requestSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _financeSub;

  List<_StockItem>? _stocks;
  List<QueryDocumentSnapshot<Map<String, dynamic>>>? _requests;
  List<_Txn>? _txns;

  bool _stocksError = false;
  bool _requestsError = false;
  String? _financeError;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void dispose() {
    _stockSub?.cancel();
    _requestSub?.cancel();
    _financeSub?.cancel();
    super.dispose();
  }

  void _listen() {
    _stockSub = StockFirestoreService.watchStocks().listen(
      (snap) {
        if (!mounted) return;
        setState(() {
          _stocks = snap.docs.map((d) => _StockItem.fromMap(d.data())).toList();
          _stocksError = false;
        });
      },
      onError: (Object e) {
        debugPrint('Dashboard Owner - gagal membaca stok: $e');
        if (!mounted) return;
        setState(() => _stocksError = true);
      },
    );

    _requestSub = StockFirestoreService.watchAllStockRequests().listen(
      (snap) {
        if (!mounted) return;
        setState(() {
          _requests = snap.docs;
          _requestsError = false;
        });
      },
      onError: (Object e) {
        debugPrint('Dashboard Owner - gagal membaca pengajuan: $e');
        if (!mounted) return;
        setState(() => _requestsError = true);
      },
    );

    // Rentang data keuangan: mencakup awal bulan ini dan 7 hari terakhir.
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monthStart = DateTime(now.year, now.month, 1);
    final weekStart = today.subtract(const Duration(days: 6));
    final rangeStart = monthStart.isBefore(weekStart) ? monthStart : weekStart;

    _financeSub = FirebaseFirestore.instance
        .collection('financial_transactions')
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(rangeStart))
        .orderBy('date', descending: true)
        .snapshots()
        .listen(
      (snap) {
        if (!mounted) return;
        setState(() {
          _txns = snap.docs.map((d) => _Txn.fromMap(d.data())).toList();
          _financeError = null;
        });
      },
      onError: (Object e) {
        debugPrint('Dashboard Owner - gagal membaca keuangan: $e');
        if (!mounted) return;
        setState(() {
          _financeError = _isPermissionDenied(e)
              ? 'Owner belum punya izin membaca data keuangan. '
                  'Rules Firestore perlu ditambah.'
              : 'Data keuangan gagal dimuat.';
        });
      },
    );
  }

  // ---------- turunan data ----------

  List<_StockItem> get _criticalStocks {
    final list = (_stocks ?? []).where((s) => s.isCritical).toList();
    list.sort((a, b) {
      final ra = a.critical <= 0 ? 0.0 : a.stock / a.critical;
      final rb = b.critical <= 0 ? 0.0 : b.stock / b.critical;
      return ra.compareTo(rb);
    });
    return list;
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> get _pending =>
      (_requests ?? [])
          .where((d) => d.data()['status'] == _statusMenungguOwner)
          .toList();

  _Finance? _finance() {
    final txns = _txns;
    if (txns == null) return null;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = List.generate(
      7,
      (i) => today.subtract(Duration(days: 6 - i)),
    );
    final dailyIncome = List<double>.filled(7, 0);
    final dailyExpense = List<double>.filled(7, 0);
    double todayIncome = 0, todayExpense = 0, monthIncome = 0, monthExpense = 0;

    for (final t in txns) {
      final isToday = t.date.year == now.year &&
          t.date.month == now.month &&
          t.date.day == now.day;
      final isThisMonth = t.date.year == now.year && t.date.month == now.month;

      if (isThisMonth) {
        if (t.isIncome) {
          monthIncome += t.amount;
        } else {
          monthExpense += t.amount;
        }
      }
      if (isToday) {
        if (t.isIncome) {
          todayIncome += t.amount;
        } else {
          todayExpense += t.amount;
        }
      }
      for (int i = 0; i < 7; i++) {
        final d = days[i];
        if (t.date.year == d.year &&
            t.date.month == d.month &&
            t.date.day == d.day) {
          if (t.isIncome) {
            dailyIncome[i] += t.amount;
          } else {
            dailyExpense[i] += t.amount;
          }
          break;
        }
      }
    }

    return _Finance(
      todayIncome: todayIncome,
      todayExpense: todayExpense,
      monthIncome: monthIncome,
      monthExpense: monthExpense,
      days: days,
      dailyIncome: dailyIncome,
      dailyExpense: dailyExpense,
    );
  }

  List<_Activity> _activities() {
    final items = <_Activity>[];

    for (final doc in (_requests ?? []).take(8)) {
      final data = doc.data();
      final status = (data['status'] ?? '').toString();
      final nama = (data['namaBahan'] ?? 'bahan').toString();
      final pengaju = (data['requesterName'] ?? 'Kepala Dapur').toString();
      final raw = data['updatedAt'] ?? data['createdAt'];
      if (raw is! Timestamp) continue;

      String title;
      String subtitle = nama;
      IconData icon = Icons.shopping_cart_outlined;
      Color color = const Color(0xFFEAEFF8);
      Color iconColor = const Color(0xFF4776B8);

      if (status == 'Menunggu Konfirmasi Admin') {
        title = 'Pengajuan bahan baru';
        subtitle = '$pengaju mengajukan $nama';
      } else if (status == _statusMenungguOwner) {
        title = 'Menunggu persetujuan Anda';
        icon = Icons.fact_check_outlined;
        color = const Color(0xFFFFF1DE);
        iconColor = expense;
      } else if (status == 'Disetujui Owner') {
        title = 'Pembelian disetujui';
        icon = Icons.check_circle_outline;
        color = const Color(0xFFE4F5E9);
        iconColor = income;
      } else if (status == 'Barang Diterima') {
        title = 'Barang diterima';
        icon = Icons.inventory_2_outlined;
        color = const Color(0xFFE4F5E9);
        iconColor = income;
      } else if (status.startsWith('Ditolak') ||
          status.startsWith('Dibatalkan')) {
        title = 'Pengajuan ditolak';
        icon = Icons.cancel_outlined;
        color = const Color(0xFFFFE8E5);
        iconColor = danger;
      } else {
        title = status.isEmpty ? 'Pengajuan diperbarui' : status;
      }

      items.add(_Activity(
        time: raw.toDate(),
        icon: icon,
        title: title,
        subtitle: subtitle,
        color: color,
        iconColor: iconColor,
      ));
    }

    for (final t in (_txns ?? []).take(8)) {
      final parts = <String>[
        t.category,
        if (t.paymentMethod != null) t.paymentMethod!,
        _rupiah(t.amount),
      ];
      items.add(_Activity(
        time: t.date,
        icon: t.isIncome ? Icons.south_west_rounded : Icons.north_east_rounded,
        title: t.isIncome ? 'Pendapatan masuk' : 'Pengeluaran dicatat',
        subtitle: parts.join(' • '),
        color: t.isIncome ? const Color(0xFFE4F5E9) : const Color(0xFFFFF1DE),
        iconColor: t.isIncome ? income : expense,
      ));
    }

    items.sort((a, b) => b.time.compareTo(a.time));
    return items.take(4).toList();
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    final finance = _finance();

    return Column(
      children: [
        widget.header,
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildGreeting(),
                const SizedBox(height: 18),
                _buildSummary(),
                const SizedBox(height: 18),
                _buildFinanceCard(finance),
                const SizedBox(height: 18),
                _buildFinanceChart(finance),
                const SizedBox(height: 18),
                _buildCriticalStock(),
                const SizedBox(height: 18),
                _buildPending(),
                const SizedBox(height: 24),
                const Text(
                  'Aktivitas Terbaru',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 12),
                ..._buildActivities(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _card({
    required Widget child,
    double radius = 22,
    EdgeInsets padding = const EdgeInsets.all(16),
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _sectionTitle(String text, {VoidCallback? onSeeAll}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: textColor,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (onSeeAll != null)
          TextButton(
            onPressed: onSeeAll,
            child: const Text(
              'Lihat Semua',
              style: TextStyle(color: primary, fontSize: 11),
            ),
          ),
      ],
    );
  }

  Widget _hint(String text, {bool error = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Text(
        text,
        style: TextStyle(color: error ? danger : muted, fontSize: 12),
      ),
    );
  }

  // ---------- greeting ----------

  Widget _buildGreeting() {
    return SizedBox(
      height: 205,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -18,
            top: 8,
            width: 205,
            height: 190,
            child: Container(
              decoration: const BoxDecoration(
                color: Color(0xFFDDEEDD),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(100),
                  bottomLeft: Radius.circular(100),
                  topRight: Radius.circular(75),
                  bottomRight: Radius.circular(75),
                ),
              ),
            ),
          ),
          Positioned(
            right: -12,
            top: 8,
            width: 205,
            height: 190,
            child: Image.asset(
              'assets/images/coffee_header.png',
              fit: BoxFit.contain,
              alignment: Alignment.centerRight,
              errorBuilder: (context, error, stackTrace) {
                return const Icon(Icons.coffee, size: 115, color: primary);
              },
            ),
          ),
          const Positioned(
            left: 0,
            top: 35,
            right: 105,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Selamat datang,',
                  style: TextStyle(
                    color: Color(0xFF506D5F),
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 7),
                Text(
                  'Owner SAVORA',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    color: primary,
                    letterSpacing: -0.7,
                  ),
                ),
                SizedBox(height: 9),
                Text(
                  'Pantau stok dan kelola\npengadaan bahan dengan mudah.',
                  style: TextStyle(fontSize: 12, color: muted, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------- ringkasan outlet ----------

  Widget _buildSummary() {
    final stocks = _stocks;
    final critical = _criticalStocks.length;
    final pending = _pending.length;

    return _card(
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.inventory_2_outlined, color: primary, size: 23),
              SizedBox(width: 9),
              Text(
                'Ringkasan Outlet',
                style: TextStyle(
                  color: textColor,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _metric(
                  icon: Icons.inventory_2_outlined,
                  title: 'Total Bahan Baku',
                  value: _stocksError
                      ? '!'
                      : (stocks == null ? '-' : '${stocks.length}'),
                  subtitle: _stocksError ? 'Gagal dimuat' : 'Jenis bahan',
                  color: const Color(0xFFE4F5E9),
                  iconColor: income,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _metric(
                  icon: Icons.warning_amber_rounded,
                  title: 'Stok Kritis',
                  value: _stocksError
                      ? '!'
                      : (stocks == null ? '-' : '$critical'),
                  subtitle: _stocksError ? 'Gagal dimuat' : 'Perlu diperhatikan',
                  color: const Color(0xFFFFF1DE),
                  iconColor: expense,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _metric(
                  icon: Icons.assignment_outlined,
                  title: 'Menunggu Persetujuan',
                  value: _requestsError
                      ? '!'
                      : (_requests == null ? '-' : '$pending'),
                  subtitle: _requestsError ? 'Gagal dimuat' : 'Belum diputuskan',
                  color: const Color(0xFFF0E9FA),
                  iconColor: const Color(0xFF8052B5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metric({
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
    required Color color,
    required Color iconColor,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 145),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 21),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            maxLines: 2,
            style: const TextStyle(
              color: textColor,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              color: textColor,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 2,
            style: const TextStyle(color: muted, fontSize: 9),
          ),
        ],
      ),
    );
  }

  // ---------- keuangan ----------

  Widget _buildFinanceCard(_Finance? f) {
    final profit = f?.monthProfit ?? 0;

    Widget tile(String label, String value, Color valueColor) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF4F8F5),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: muted, fontSize: 10)),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: TextStyle(
                    color: valueColor,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return _card(
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Ringkasan Keuangan', onSeeAll: () => widget.onChangeTab(2)),
          if (_financeError != null)
            _hint(_financeError!, error: true)
          else if (f == null)
            _hint('Memuat data keuangan...')
          else ...[
            const SizedBox(height: 6),
            Row(
              children: [
                tile('Pendapatan hari ini', _rupiah(f.todayIncome), income),
                const SizedBox(width: 9),
                tile('Pengeluaran hari ini', _rupiah(f.todayExpense), expense),
              ],
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                tile(
                  profit >= 0 ? 'Laba bulan ini' : 'Rugi bulan ini',
                  _rupiah(profit),
                  profit >= 0 ? income : danger,
                ),
                const SizedBox(width: 9),
                tile('Pendapatan bulan ini', _rupiah(f.monthIncome), textColor),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFinanceChart(_Finance? f) {
    const dayNames = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    const maxBar = 110.0;

    double maxValue = 0;
    if (f != null) {
      for (int i = 0; i < 7; i++) {
        maxValue = [maxValue, f.dailyIncome[i], f.dailyExpense[i]]
            .reduce((a, b) => a > b ? a : b);
      }
    }

    Widget bar(double value, Color color) {
      final height = (maxValue <= 0 || value <= 0)
          ? 0.0
          : (value / maxValue * maxBar).clamp(3.0, maxBar);
      return Container(
        width: 9,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4),
        ),
      );
    }

    Widget legend(String label, Color color) {
      return Row(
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
    }

    Widget body;
    if (_financeError != null) {
      body = _hint(_financeError!, error: true);
    } else if (f == null) {
      body = _hint('Memuat grafik...');
    } else if (maxValue <= 0) {
      body = _hint('Belum ada transaksi dalam 7 hari terakhir.');
    } else {
      body = Column(
        children: [
          SizedBox(
            height: maxBar + 26,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(7, (i) {
                return Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        bar(f.dailyIncome[i], income),
                        const SizedBox(width: 3),
                        bar(f.dailyExpense[i], expense),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      dayNames[f.days[i].weekday - 1],
                      style: const TextStyle(
                        color: muted,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                );
              }),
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
          const SizedBox(height: 8),
          Text(
            'Nilai harian tertinggi: ${_rupiah(maxValue)}',
            style: const TextStyle(color: muted, fontSize: 10),
          ),
        ],
      );
    }

    return _card(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.query_stats_rounded, color: primary, size: 23),
              SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Pendapatan vs Pengeluaran',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '7 hari',
                style: TextStyle(
                  color: primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          body,
        ],
      ),
    );
  }

  // ---------- stok kritis ----------

  Widget _buildCriticalStock() {
    final all = _criticalStocks;
    final shown = all.take(3).toList();

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            'Daftar Stok Kritis',
            onSeeAll: all.length > shown.length
                ? () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AllCriticalStockPage(
                          stocks: all
                              .map((s) => {'name': s.name, 'stock': s.stockLabel})
                              .toList(),
                        ),
                      ),
                    );
                  }
                : null,
          ),
          const SizedBox(height: 4),
          if (_stocksError)
            _hint('Data stok gagal dimuat.', error: true)
          else if (_stocks == null)
            _hint('Memuat data stok...')
          else if (shown.isEmpty)
            _hint('Semua stok dalam kondisi aman.')
          else
            ...shown.asMap().entries.map((entry) {
              return Column(
                children: [
                  _stockItem(entry.value),
                  if (entry.key != shown.length - 1)
                    const Divider(color: Color(0xFFEDF0ED)),
                ],
              );
            }),
        ],
      ),
    );
  }

  Widget _stockItem(_StockItem item) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1DE),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.inventory_2_outlined,
              color: expense,
              size: 21,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Sisa stok: ${item.stockLabel}',
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFFFE8E5),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'Kritis',
              style: TextStyle(
                color: danger,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- menunggu persetujuan ----------

  Widget _buildPending() {
    final pending = _pending;
    final shown = pending.take(2).toList();

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Menunggu Persetujuan', onSeeAll: () => widget.onChangeTab(1)),
          const SizedBox(height: 4),
          if (_requestsError)
            _hint('Data pengajuan gagal dimuat.', error: true)
          else if (_requests == null)
            _hint('Memuat pengajuan...')
          else if (shown.isEmpty)
            _hint('Tidak ada pengajuan yang menunggu persetujuan.')
          else
            ...shown.asMap().entries.map((entry) {
              return Column(
                children: [
                  _pendingItem(entry.value),
                  if (entry.key != shown.length - 1)
                    const Divider(color: Color(0xFFEDF0ED)),
                ],
              );
            }),
        ],
      ),
    );
  }

  Widget _pendingItem(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final nama = (data['namaBahan'] ?? '-').toString();
    final satuan = (data['satuan'] ?? '').toString();
    final qty = _d(data['jumlahRevisiAdmin'] ?? data['jumlahDiajukan']);
    final byRaw = (data['adminName'] ?? data['requesterName'] ?? '').toString();
    final by = byRaw.isEmpty ? 'Admin' : byRaw;
    final code = doc.id.length >= 5 ? doc.id.substring(0, 5).toUpperCase() : doc.id;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFEAEFF8),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.shopping_cart_outlined,
              color: Color(0xFF4776B8),
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '#$code',
                  style: const TextStyle(
                    color: primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pembelian $nama • ${_fmtQty(qty)} $satuan',
                  style: const TextStyle(
                    color: textColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Diteruskan oleh $by',
                  style: const TextStyle(color: muted, fontSize: 10),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1DE),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'Menunggu',
              style: TextStyle(
                color: expense,
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- aktivitas ----------

  List<Widget> _buildActivities() {
    if (_requests == null && _txns == null) {
      if (_requestsError && _financeError != null) {
        return [_hint('Aktivitas gagal dimuat.', error: true)];
      }
      return [_hint('Memuat aktivitas...')];
    }

    final items = _activities();
    if (items.isEmpty) return [_hint('Belum ada aktivitas.')];

    final widgets = <Widget>[];
    for (int i = 0; i < items.length; i++) {
      final a = items[i];
      widgets.add(_activityCard(a));
      if (i != items.length - 1) widgets.add(const SizedBox(height: 10));
    }
    return widgets;
  }

  Widget _activityCard(_Activity a) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: a.color,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(a.icon, color: a.iconColor, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.title,
                  style: const TextStyle(
                    color: textColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  a.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(_timeAgo(a.time), style: const TextStyle(color: muted, fontSize: 10)),
        ],
      ),
    );
  }
}

// ================= HALAMAN SEMUA STOK KRITIS =================

class AllCriticalStockPage extends StatelessWidget {
  final List<Map<String, String>> stocks;

  const AllCriticalStockPage({super.key, required this.stocks});

  static const Color primary = Color(0xFF143C2D);
  static const Color textColor = Color(0xFF17212D);
  static const Color muted = Color(0xFF758078);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8F5),
      appBar: AppBar(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Daftar Stok Kritis',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            '${stocks.length} bahan membutuhkan perhatian',
            style: const TextStyle(color: muted, fontSize: 13),
          ),
          const SizedBox(height: 16),
          ...stocks.map((item) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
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
                      color: const Color(0xFFFFF1DE),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.inventory_2_outlined,
                      color: Color(0xFFC17B19),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['name'] ?? '-',
                          style: const TextStyle(
                            color: textColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Sisa stok: ${item['stock'] ?? '-'}',
                          style: const TextStyle(color: muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFE8E5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Kritis',
                      style: TextStyle(
                        color: Color(0xFFC74638),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}