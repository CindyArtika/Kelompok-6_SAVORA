import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:tubes_pemmob/owner/activity_owner.dart';
import 'package:tubes_pemmob/owner/waste_ringkasan_owner.dart';
import 'package:tubes_pemmob/services/menu_firestore_service.dart';
import 'package:tubes_pemmob/services/stock_firestore_service.dart';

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
  final String id;
  final bool isIncome;
  final double amount;
  final String? source;
  final String? orderId;
  final DateTime date;

  const _Txn({
    required this.id,
    required this.isIncome,
    required this.amount,
    required this.source,
    required this.orderId,
    required this.date,
  });

  factory _Txn.fromMap(Map<String, dynamic> map, String id) {
    final rawDate = map['date'];
    final src = map['source'];
    final order = map['orderId'];
    return _Txn(
      id: id,
      isIncome: map['type'] == 'income',
      amount: _d(map['amount']),
      source: (src == null || src.toString().isEmpty) ? null : src.toString(),
      orderId: (order == null || order.toString().isEmpty) ? null : order.toString(),
      date: rawDate is Timestamp ? rawDate.toDate() : DateTime.now(),
    );
  }
}

class _Finance {
  final double todayIncome;
  final double yesterdayIncome;
  final double todayExpense;
  final double monthIncome;
  final double monthExpense;
  final int todayOrders;
  final int yesterdayOrders;
  final List<DateTime> days;
  final List<double> dailyIncome;
  final List<double> dailyExpense;

  const _Finance({
    required this.todayIncome,
    required this.yesterdayIncome,
    required this.todayExpense,
    required this.monthIncome,
    required this.monthExpense,
    required this.todayOrders,
    required this.yesterdayOrders,
    required this.days,
    required this.dailyIncome,
    required this.dailyExpense,
  });

  double get monthProfit => monthIncome - monthExpense;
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
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _menuSub;

  List<_StockItem>? _stocks;
  List<QueryDocumentSnapshot<Map<String, dynamic>>>? _requests;
  List<_Txn>? _txns;
  List<QueryDocumentSnapshot<Map<String, dynamic>>>? _txnDocs;
  List<QueryDocumentSnapshot<Map<String, dynamic>>>? _menuDocs;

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
    _menuSub?.cancel();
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
          _txnDocs = snap.docs;
          _txns = snap.docs.map((d) => _Txn.fromMap(d.data(), d.id)).toList();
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

    // Perubahan status menu hanya dipakai untuk log aktivitas.
    _menuSub = MenuFirestoreService.watchMenus().listen(
      (snap) {
        if (!mounted) return;
        setState(() => _menuDocs = snap.docs);
      },
      onError: (Object e) {
        debugPrint('Dashboard Owner - gagal membaca menu: $e');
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
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final days = List.generate(
      7,
      (i) => DateTime(today.year, today.month, today.day - (6 - i)),
    );
    final dailyIncome = List<double>.filled(7, 0);
    final dailyExpense = List<double>.filled(7, 0);
    double todayIncome = 0, yesterdayIncome = 0, todayExpense = 0;
    double monthIncome = 0, monthExpense = 0;
    final todayOrders = <String>{};
    final yesterdayOrders = <String>{};

    bool sameDay(DateTime a, DateTime b) =>
        a.year == b.year && a.month == b.month && a.day == b.day;

    for (final t in txns) {
      final isToday = sameDay(t.date, today);
      final isYesterday = sameDay(t.date, yesterday);
      final isThisMonth = t.date.year == now.year && t.date.month == now.month;

      if (isThisMonth) {
        if (t.isIncome) {
          monthIncome += t.amount;
        } else {
          monthExpense += t.amount;
        }
      }

      if (t.isIncome) {
        if (isToday) todayIncome += t.amount;
        if (isYesterday) yesterdayIncome += t.amount;
        // Satu pesanan Kasir = satu catatan pendapatan ber-orderId.
        if (t.source == 'kasir') {
          final key = t.orderId ?? t.id;
          if (isToday) todayOrders.add(key);
          if (isYesterday) yesterdayOrders.add(key);
        }
      } else if (isToday) {
        todayExpense += t.amount;
      }

      for (int i = 0; i < 7; i++) {
        if (sameDay(t.date, days[i])) {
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
      yesterdayIncome: yesterdayIncome,
      todayExpense: todayExpense,
      monthIncome: monthIncome,
      monthExpense: monthExpense,
      todayOrders: todayOrders.length,
      yesterdayOrders: yesterdayOrders.length,
      days: days,
      dailyIncome: dailyIncome,
      dailyExpense: dailyExpense,
    );
  }

  List<OwnerActivity> _activities() {
    return mergeOwnerActivities([
      activitiesFromRequests(_requests ?? const []),
      activitiesFromTransactions(_txnDocs ?? const []),
      activitiesFromMenus(_menuDocs ?? const []),
    ]).take(4).toList();
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    final finance = _finance();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header tetap di atas dan tidak ikut bergulir.
        widget.header,
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDashboardHero(finance),
                Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSummary(finance),
                const SizedBox(height: 18),
                _buildPending(),
                const SizedBox(height: 18),
                _buildFinanceCard(finance),
                const SizedBox(height: 18),
                _buildWasteShortcut(),
                const SizedBox(height: 18),
                _buildFinanceChart(finance),
                const SizedBox(height: 18),
                _buildCriticalStock(),
                const SizedBox(height: 24),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Aktivitas Terbaru',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AktivitasOwnerPage(),
                          ),
                        );
                      },
                      child: const Text(
                        'Lihat Semua',
                        style: TextStyle(color: primary, fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ..._buildActivities(),
              ],
            ),
          ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDashboardHero(_Finance? finance) {
    const radius = BorderRadius.vertical(bottom: Radius.circular(34));

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: primary,
        borderRadius: radius,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            Positioned(
              right: -70,
              top: -60,
              child: _heroDecorCircle(210, 0.06),
            ),
            Positioned(
              left: -60,
              bottom: -90,
              child: _heroDecorCircle(190, 0.05),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 0, 0, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _buildGreeting(),
                  ),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _buildOwnerRevenuePanel(finance),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroDecorCircle(double size, double alpha) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: alpha),
      ),
    );
  }

  Widget _buildOwnerRevenuePanel(_Finance? finance) {
    final hasError = _financeError != null;
    final value = hasError
        ? 'Data tidak tersedia'
        : finance == null
            ? 'Memuat...'
            : _rupiah(finance.todayIncome);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(15, 12, 15, 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 33,
                height: 33,
                decoration: BoxDecoration(
                  color: const Color(0xFFACD684),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.payments_outlined,
                  color: primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Pendapatan Hari Ini',
                  style: TextStyle(
                    color: Color(0xFFDCE9DF),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(
                Icons.trending_up_rounded,
                color: Color(0xFFACD684),
                size: 19,
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: hasError ? const Color(0xFFFFC7BC) : Colors.white,
              fontSize: finance == null || hasError ? 18 : 25,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Total transaksi pendapatan yang tercatat hari ini',
            style: TextStyle(
              color: Color(0xFFDCE9DF),
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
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

  Widget _sectionTitle(
    String text, {
    VoidCallback? onSeeAll,
    String seeAllLabel = 'Lihat Semua',
  }) {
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
            child: Text(
              seeAllLabel,
              style: const TextStyle(color: primary, fontSize: 11),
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
    final now = DateTime.now();
    final dateLabel = '${now.day}/${now.month}/${now.year}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'SAVORA OWNER DASHBOARD',
          style: TextStyle(
            color: Color(0xFFACD684),
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.3,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Halo, Owner! 👋',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white,
            fontSize: 25,
            height: 1.08,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            const Icon(
              Icons.calendar_today_rounded,
              color: Color(0xFFACD684),
              size: 12,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Pemilik Outlet  •  $dateLabel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFFDCE9DF),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSummary(_Finance? f) {
    final stocks = _stocks;
    final critical = _criticalStocks.length;
    final pending = _pending.length;
    final financeFailed = _financeError != null;

    Widget failed() => const Text(
          'Gagal dimuat',
          style: TextStyle(color: danger, fontSize: 9.5),
        );

    return _card(
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.dashboard_outlined, color: primary, size: 23),
              SizedBox(width: 9),
              Text(
                'Ringkasan Hari Ini',
                style: TextStyle(
                  color: textColor,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _metric(
                  icon: Icons.payments_outlined,
                  title: 'Pendapatan',
                  value: financeFailed ? '!' : (f == null ? '-' : _rupiah(f.todayIncome)),
                  footer: financeFailed || f == null
                      ? (financeFailed ? failed() : _muted('Memuat...'))
                      : _deltaFooter(
                          f.todayIncome,
                          f.yesterdayIncome,
                          emptyText: 'Belum ada penjualan',
                        ),
                  color: const Color(0xFFE4F5E9),
                  iconColor: income,
                  onTap: () => widget.onChangeTab(2),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _metric(
                  icon: Icons.receipt_long_outlined,
                  title: 'Pesanan',
                  value: financeFailed ? '!' : (f == null ? '-' : '${f.todayOrders}'),
                  footer: financeFailed || f == null
                      ? (financeFailed ? failed() : _muted('Memuat...'))
                      : _deltaFooter(
                          f.todayOrders.toDouble(),
                          f.yesterdayOrders.toDouble(),
                          emptyText: 'Belum ada pesanan',
                        ),
                  color: const Color(0xFFEAEFF8),
                  iconColor: const Color(0xFF4776B8),
                  onTap: () => widget.onChangeTab(2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _metric(
                  icon: Icons.fact_check_outlined,
                  title: 'Menunggu Persetujuan',
                  value: _requestsError ? '!' : (_requests == null ? '-' : '$pending'),
                  footer: _requestsError
                      ? failed()
                      : _muted(pending > 0 ? 'Perlu keputusan Anda' : 'Tidak ada antrean'),
                  color: const Color(0xFFF0E9FA),
                  iconColor: const Color(0xFF8052B5),
                  onTap: () => widget.onChangeTab(1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _metric(
                  icon: Icons.warning_amber_rounded,
                  title: 'Stok Kritis',
                  value: _stocksError ? '!' : (stocks == null ? '-' : '$critical'),
                  footer: _stocksError
                      ? failed()
                      : _muted(critical > 0 ? 'Perlu dibeli' : 'Semua aman'),
                  color: const Color(0xFFFFF1DE),
                  iconColor: expense,
                  onTap: () => widget.onChangeTab(3),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _muted(String text) =>
      Text(text, style: const TextStyle(color: muted, fontSize: 9.5));

  // Perubahan terhadap kemarin. Semua metrik di sini "semakin besar semakin baik".
  Widget _deltaFooter(double cur, double prev, {required String emptyText}) {
    if (cur == 0 && prev == 0) return _muted(emptyText);

    String text;
    bool up;
    if (prev == 0) {
      text = 'Baru';
      up = true;
    } else {
      final pct = (cur - prev) / prev * 100;
      up = pct >= 0;
      text = '${pct.abs().toStringAsFixed(pct.abs() < 10 ? 1 : 0).replaceAll('.', ',')}%';
    }
    final color = up ? income : danger;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
          size: 12,
          color: color,
        ),
        const SizedBox(width: 2),
        Text(
          text,
          style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800),
        ),
        const SizedBox(width: 4),
        const Text('vs kemarin', style: TextStyle(color: muted, fontSize: 9.5)),
      ],
    );
  }

  Widget _metric({
    required IconData icon,
    required String title,
    required String value,
    required Widget footer,
    required Color color,
    required Color iconColor,
    VoidCallback? onTap,
  }) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 116),
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: iconColor, size: 18),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      style: const TextStyle(
                        color: textColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: const TextStyle(
                    color: textColor,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 5),
              footer,
            ],
          ),
        ),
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
          _sectionTitle(
            'Ringkasan Keuangan',
            onSeeAll: () => widget.onChangeTab(2),
            seeAllLabel: 'Lihat Laporan',
          ),
          if (_financeError != null)
            _hint(_financeError!, error: true)
          else if (f == null)
            _hint('Memuat data keuangan...')
          else ...[
            const SizedBox(height: 6),
            Row(
              children: [
                tile('Pengeluaran hari ini', _rupiah(f.todayExpense), expense),
                const SizedBox(width: 9),
                tile(
                  profit >= 0 ? 'Laba bulan ini' : 'Rugi bulan ini',
                  _rupiah(profit),
                  profit >= 0 ? income : danger,
                ),
              ],
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                tile('Pendapatan bulan ini', _rupiah(f.monthIncome), income),
                const SizedBox(width: 9),
                tile('Pengeluaran bulan ini', _rupiah(f.monthExpense), expense),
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

  // ---------- pintasan halaman ringkasan Waste ----------

  Widget _buildWasteShortcut() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const WasteRingkasanOwnerPage(),
            ),
          );
        },
        child: Ink(
          width: double.infinity,
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: primary.withValues(alpha: 0.06),
                blurRadius: 16,
                offset: const Offset(0, 5),
              ),
            ],
            border: Border.all(color: const Color(0xFFEAF0EB)),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF3EC),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.recycling_rounded,
                  color: primary,
                  size: 27,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ringkasan Waste',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Lihat total kerugian dan dampak biaya bahan yang terbuang.',
                      style: TextStyle(
                        color: muted,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F7F4),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: primary,
                  size: 14,
                ),
              ),
            ],
          ),
        ),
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
    if (_requests == null && _txns == null && _menuDocs == null) {
      if (_requestsError && _financeError != null) {
        return [_hint('Aktivitas gagal dimuat.', error: true)];
      }
      return [_hint('Memuat aktivitas...')];
    }

    final items = _activities();
    if (items.isEmpty) return [_hint('Belum ada aktivitas.')];

    final widgets = <Widget>[];
    for (int i = 0; i < items.length; i++) {
      widgets.add(OwnerActivityCard(activity: items[i]));
      if (i != items.length - 1) widgets.add(const SizedBox(height: 10));
    }
    return widgets;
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