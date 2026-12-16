import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:tubes_pemmob/services/menu_firestore_service.dart';
import 'package:tubes_pemmob/services/stock_firestore_service.dart';

// Log aktivitas untuk Owner, dibentuk dari data yang SUDAH tersimpan:
//
// 1. pengajuan_stok_bahan.riwayatStatus -> siapa (uid/role), status, waktu
// 2. financial_transactions             -> penjualan Kasir & catatan Admin
// 3. menus (status + updatedAt)         -> menu ditandai habis / tersedia
//
// Batasan yang disengaja (data belum ada, jadi tidak ditebak):
// - perubahan stok bahan dan penambahan/penghapusan bahan oleh Admin
//   belum menyimpan siapa pelakunya;
// - perubahan status menu tidak menyimpan siapa yang mengubah.
// Bila nanti tim membuat koleksi log khusus, cukup tambahkan builder baru
// di sini tanpa mengubah tampilan.

// ================= MODEL =================

enum OwnerActivityType { pembelian, keuangan, menu }

class OwnerActivity {
  final DateTime time;
  final OwnerActivityType type;
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Color iconColor;

  const OwnerActivity({
    required this.time,
    required this.type,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.iconColor,
  });
}

// ================= HELPER =================

const Color _green = Color(0xFF21834B);
const Color _amber = Color(0xFFC17B19);
const Color _red = Color(0xFFC74638);
const Color _blue = Color(0xFF4776B8);

const Color _greenBg = Color(0xFFE4F5E9);
const Color _amberBg = Color(0xFFFFF1DE);
const Color _redBg = Color(0xFFFFE8E5);
const Color _blueBg = Color(0xFFEAEFF8);

double _num(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse('${value ?? ''}'.replaceAll(',', '.')) ?? 0;
}

String _qty(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : value.toStringAsFixed(1);

String _rp(num value) {
  final digits = value.abs().round().toString();
  final out = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    out.write(digits[i]);
    final remaining = digits.length - i - 1;
    if (remaining > 0 && remaining % 3 == 0) out.write('.');
  }
  return 'Rp ${out.toString()}';
}

const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

String ownerTimeAgo(DateTime time) {
  final now = DateTime.now();
  final diff = now.difference(time);
  if (diff.inMinutes < 1) return 'Baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} mnt lalu';
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(time.year, time.month, time.day);
  final dayDiff = today.difference(day).inDays;
  if (dayDiff == 0) return '${diff.inHours} jam lalu';
  if (dayDiff == 1) return 'Kemarin';
  return '${time.day} ${_months[time.month - 1]}';
}

String _dayLabel(DateTime time) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(time.year, time.month, time.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Hari ini';
  if (diff == 1) return 'Kemarin';
  return '${time.day} ${_months[time.month - 1]} ${time.year}';
}

String _clock(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

// ================= BUILDER: PEMBELIAN BAHAN =================

String _actorName(Map<String, dynamic> data, String? role) {
  Object? name;
  String label;
  switch (role) {
    case 'kepala_dapur':
      name = data['requesterName'];
      label = 'Kepala Dapur';
      break;
    case 'admin':
      name = data['adminName'];
      label = 'Admin';
      break;
    case 'owner':
      name = data['ownerName'];
      label = 'Owner';
      break;
    default:
      label = 'Sistem';
  }
  final text = (name ?? '').toString().trim();
  return text.isEmpty ? label : '$text ($label)';
}

OwnerActivity _requestActivity({
  required Map<String, dynamic> data,
  required String status,
  required String? role,
  required DateTime time,
  required String? note,
}) {
  final nama = (data['namaBahan'] ?? 'bahan').toString();
  final satuan = (data['satuan'] ?? '').toString();
  final jumlah = _qty(_num(data['jumlahDiajukan']));
  final actor = _actorName(data, role);

  String title;
  String subtitle;
  IconData icon = Icons.shopping_cart_outlined;
  Color bg = _blueBg;
  Color fg = _blue;

  switch (status) {
    case 'Menunggu Konfirmasi Admin':
      title = 'Pengajuan bahan baru';
      subtitle = '$actor mengajukan $nama ($jumlah $satuan)';
      break;
    case 'Pengajuan Diperbarui':
      title = 'Pengajuan diubah';
      subtitle = '$actor mengubah pengajuan $nama';
      icon = Icons.edit_outlined;
      break;
    case 'Dibatalkan Kepala Dapur':
      title = 'Pengajuan dibatalkan';
      subtitle = '$actor membatalkan pengajuan $nama';
      icon = Icons.remove_shopping_cart_outlined;
      bg = _redBg;
      fg = _red;
      break;
    case 'Menunggu Persetujuan Owner':
      title = 'Menunggu persetujuan Owner';
      subtitle = '$actor meneruskan $nama ke Owner';
      icon = Icons.fact_check_outlined;
      bg = _amberBg;
      fg = _amber;
      break;
    case 'Ditolak Admin':
      title = 'Pengajuan ditolak Admin';
      subtitle = '$actor menolak pengajuan $nama';
      icon = Icons.cancel_outlined;
      bg = _redBg;
      fg = _red;
      break;
    case 'Disetujui Owner':
      title = 'Pembelian disetujui';
      subtitle = '$actor menyetujui pembelian $nama';
      icon = Icons.check_circle_outline;
      bg = _greenBg;
      fg = _green;
      break;
    case 'Ditolak Owner':
      title = 'Pembelian ditolak Owner';
      subtitle = '$actor menolak pembelian $nama';
      icon = Icons.cancel_outlined;
      bg = _redBg;
      fg = _red;
      break;
    case 'Menunggu Barang Datang':
      title = 'Menunggu barang datang';
      subtitle = '$actor membuat pesanan $nama';
      icon = Icons.local_shipping_outlined;
      bg = _amberBg;
      fg = _amber;
      break;
    case 'Barang Diterima':
      title = 'Barang diterima';
      subtitle = '$actor menerima $nama';
      icon = Icons.inventory_2_outlined;
      bg = _greenBg;
      fg = _green;
      break;
    default:
      title = status.isEmpty ? 'Pengajuan diperbarui' : status;
      subtitle = '$actor - $nama';
  }

  final extra = (note ?? '').trim();
  if (extra.isNotEmpty) subtitle = '$subtitle. Catatan: $extra';

  return OwnerActivity(
    time: time,
    type: OwnerActivityType.pembelian,
    icon: icon,
    title: title,
    subtitle: subtitle,
    color: bg,
    iconColor: fg,
  );
}

List<OwnerActivity> activitiesFromRequests(
  Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
) {
  final out = <OwnerActivity>[];
  for (final doc in docs) {
    final data = doc.data();
    final history = (data['riwayatStatus'] as List? ?? []).whereType<Map>().toList();

    if (history.isEmpty) {
      final raw = data['updatedAt'] ?? data['createdAt'];
      if (raw is Timestamp) {
        out.add(_requestActivity(
          data: data,
          status: (data['status'] ?? '').toString(),
          role: null,
          time: raw.toDate(),
          note: null,
        ));
      }
      continue;
    }

    for (final h in history) {
      final raw = h['waktu'];
      if (raw is! Timestamp) continue;
      out.add(_requestActivity(
        data: data,
        status: (h['status'] ?? '').toString(),
        role: h['olehRole']?.toString(),
        time: raw.toDate(),
        note: h['catatan']?.toString(),
      ));
    }
  }
  return out;
}

// ================= BUILDER: KEUANGAN =================

List<OwnerActivity> activitiesFromTransactions(
  Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
) {
  final out = <OwnerActivity>[];
  for (final doc in docs) {
    final m = doc.data();
    final raw = m['date'];
    if (raw is! Timestamp) continue;

    final isIncome = m['type'] == 'income';
    final amount = _num(m['amount']);
    final category = (m['category'] ?? 'Lainnya').toString();
    final source = (m['source'] ?? '').toString();
    final pm = (m['paymentMethod'] ?? '').toString().toUpperCase();

    String title;
    String subtitle;
    if (source == 'kasir') {
      title = 'Penjualan Kasir';
      final method = pm == 'CASH' ? 'Tunai' : (pm == 'QRIS' ? 'QRIS' : null);
      subtitle = [?method, _rp(amount)].join(' - ');
    } else if (source == 'pengadaan') {
      title = 'Pembelian bahan tercatat';
      subtitle = '$category - ${_rp(amount)}';
    } else if (isIncome) {
      title = 'Pendapatan dicatat Admin';
      subtitle = '$category - ${_rp(amount)}';
    } else {
      title = 'Pengeluaran dicatat Admin';
      subtitle = '$category - ${_rp(amount)}';
    }

    out.add(OwnerActivity(
      time: raw.toDate(),
      type: OwnerActivityType.keuangan,
      icon: isIncome ? Icons.south_west_rounded : Icons.north_east_rounded,
      title: title,
      subtitle: subtitle,
      color: isIncome ? _greenBg : _amberBg,
      iconColor: isIncome ? _green : _amber,
    ));
  }
  return out;
}

// ================= BUILDER: MENU =================

List<OwnerActivity> activitiesFromMenus(
  Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
) {
  final candidates = <OwnerActivity>[];
  final perMinute = <int, int>{};

  for (final doc in docs) {
    final m = doc.data();
    final updated = m['updatedAt'];
    if (updated is! Timestamp) continue;

    // Dokumen yang baru dibuat (seed) punya createdAt == updatedAt.
    final created = m['createdAt'];
    if (created is Timestamp &&
        !updated.toDate().isAfter(created.toDate().add(const Duration(seconds: 2)))) {
      continue;
    }

    final time = updated.toDate();
    final minuteKey = time.millisecondsSinceEpoch ~/ 60000;
    perMinute[minuteKey] = (perMinute[minuteKey] ?? 0) + 1;

    final habis = (m['status'] ?? '').toString() == 'Habis';
    final name = (m['name'] ?? 'Menu').toString();
    final category = (m['category'] ?? '').toString();

    candidates.add(OwnerActivity(
      time: time,
      type: OwnerActivityType.menu,
      icon: habis ? Icons.block_rounded : Icons.restaurant_menu_rounded,
      title: habis ? 'Menu ditandai habis' : 'Menu tersedia kembali',
      subtitle: category.isEmpty ? name : '$name - $category',
      color: habis ? _redBg : _greenBg,
      iconColor: habis ? _red : _green,
    ));
  }

  // Pembaruan massal (migrasi data) memengaruhi banyak menu di menit yang
  // sama dan bukan tindakan harian, jadi tidak ditampilkan.
  return candidates
      .where((a) => (perMinute[a.time.millisecondsSinceEpoch ~/ 60000] ?? 0) < 5)
      .toList();
}

List<OwnerActivity> mergeOwnerActivities(Iterable<List<OwnerActivity>> parts) {
  final all = parts.expand((e) => e).toList();
  all.sort((a, b) => b.time.compareTo(a.time));
  return all;
}

// ================= KARTU AKTIVITAS (dipakai Beranda & halaman Aktivitas) =================

class OwnerActivityCard extends StatelessWidget {
  final OwnerActivity activity;
  final bool showClock;

  const OwnerActivityCard({
    super.key,
    required this.activity,
    this.showClock = false,
  });

  static const Color _primary = Color(0xFF143C2D);
  static const Color _text = Color(0xFF17212D);
  static const Color _muted = Color(0xFF758078);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _primary.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: activity.color,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(activity.icon, color: activity.iconColor, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activity.title,
                  style: const TextStyle(
                    color: _text,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  activity.subtitle,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted, fontSize: 11, height: 1.35),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            showClock ? _clock(activity.time) : ownerTimeAgo(activity.time),
            style: const TextStyle(color: _muted, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

// ================= HALAMAN AKTIVITAS LENGKAP =================

class AktivitasOwnerPage extends StatefulWidget {
  const AktivitasOwnerPage({super.key});

  @override
  State<AktivitasOwnerPage> createState() => _AktivitasOwnerPageState();
}

class _AktivitasOwnerPageState extends State<AktivitasOwnerPage> {
  static const Color primary = Color(0xFF143C2D);
  static const Color background = Color(0xFFF4F8F5);
  static const Color textColor = Color(0xFF17212D);
  static const Color muted = Color(0xFF758078);

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _requestSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _txnSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _menuSub;

  List<OwnerActivity>? _requests;
  List<OwnerActivity>? _txns;
  List<OwnerActivity>? _menus;

  bool _requestErr = false;
  bool _txnErr = false;
  bool _menuErr = false;

  OwnerActivityType? _filter; // null = semua
  int _visible = 30;

  @override
  void initState() {
    super.initState();

    _requestSub = StockFirestoreService.watchAllStockRequests().listen(
      (snap) {
        if (!mounted) return;
        setState(() {
          _requests = activitiesFromRequests(snap.docs);
          _requestErr = false;
        });
      },
      onError: (Object e) {
        debugPrint('Aktivitas Owner - pengajuan: $e');
        if (mounted) setState(() => _requestErr = true);
      },
    );

    _txnSub = FirebaseFirestore.instance
        .collection('financial_transactions')
        .orderBy('date', descending: true)
        .limit(100)
        .snapshots()
        .listen(
      (snap) {
        if (!mounted) return;
        setState(() {
          _txns = activitiesFromTransactions(snap.docs);
          _txnErr = false;
        });
      },
      onError: (Object e) {
        debugPrint('Aktivitas Owner - keuangan: $e');
        if (mounted) setState(() => _txnErr = true);
      },
    );

    _menuSub = MenuFirestoreService.watchMenus().listen(
      (snap) {
        if (!mounted) return;
        setState(() {
          _menus = activitiesFromMenus(snap.docs);
          _menuErr = false;
        });
      },
      onError: (Object e) {
        debugPrint('Aktivitas Owner - menu: $e');
        if (mounted) setState(() => _menuErr = true);
      },
    );
  }

  @override
  void dispose() {
    _requestSub?.cancel();
    _txnSub?.cancel();
    _menuSub?.cancel();
    super.dispose();
  }

  bool get _loading =>
      (_requests == null && !_requestErr) ||
      (_txns == null && !_txnErr) ||
      (_menus == null && !_menuErr);

  @override
  Widget build(BuildContext context) {
    final merged = mergeOwnerActivities([
      _requests ?? const <OwnerActivity>[],
      _txns ?? const <OwnerActivity>[],
      _menus ?? const <OwnerActivity>[],
    ]);
    final filtered =
        _filter == null ? merged : merged.where((a) => a.type == _filter).toList();
    final shown = filtered.take(_visible).toList();

    final failed = <String>[
      if (_requestErr) 'pembelian bahan',
      if (_txnErr) 'keuangan',
      if (_menuErr) 'menu',
    ];

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: primary),
        title: const Text(
          'Aktivitas',
          style: TextStyle(
            color: primary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        children: [
          _buildFilters(),
          const SizedBox(height: 12),
          if (failed.isNotEmpty) _buildWarning(failed),
          if (_loading && merged.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 50),
              child: Center(child: CircularProgressIndicator(color: primary)),
            )
          else if (shown.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  'Belum ada aktivitas untuk ditampilkan.',
                  style: TextStyle(color: muted, fontSize: 13),
                ),
              ),
            )
          else
            ..._buildGrouped(shown),
          if (filtered.length > shown.length)
            Center(
              child: TextButton(
                onPressed: () => setState(() => _visible += 30),
                child: Text(
                  'Tampilkan lebih banyak (${filtered.length - shown.length})',
                  style: const TextStyle(color: primary, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          const SizedBox(height: 14),
          const Text(
            'Log dibentuk dari data yang tersimpan. Perubahan stok bahan dan '
            'pergantian status menu belum mencatat siapa pelakunya, sehingga '
            'tidak dapat ditampilkan lengkap dengan nama.',
            style: TextStyle(color: muted, fontSize: 10.5, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    final options = <(String, OwnerActivityType?)>[
      ('Semua', null),
      ('Pembelian Bahan', OwnerActivityType.pembelian),
      ('Keuangan', OwnerActivityType.keuangan),
      ('Menu', OwnerActivityType.menu),
    ];

    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: options.map((o) {
          final active = _filter == o.$2;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(o.$1),
              selected: active,
              onSelected: (_) => setState(() {
                _filter = o.$2;
                _visible = 30;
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
    );
  }

  Widget _buildWarning(List<String> failed) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1DE),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        'Sebagian data tidak dapat dimuat: ${failed.join(', ')}.',
        style: const TextStyle(color: Color(0xFF8A5A10), fontSize: 12),
      ),
    );
  }

  List<Widget> _buildGrouped(List<OwnerActivity> items) {
    final widgets = <Widget>[];
    String? lastLabel;

    for (final a in items) {
      final label = _dayLabel(a.time);
      if (label != lastLabel) {
        widgets.add(Padding(
          padding: EdgeInsets.only(top: lastLabel == null ? 4 : 14, bottom: 8),
          child: Text(
            label,
            style: const TextStyle(
              color: textColor,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ));
        lastLabel = label;
      }
      widgets.add(Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: OwnerActivityCard(activity: a, showClock: true),
      ));
    }
    return widgets;
  }
}