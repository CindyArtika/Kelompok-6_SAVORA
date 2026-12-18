import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:tubes_pemmob/services/stock_firestore_service.dart';
import 'package:tubes_pemmob/widgets/savora_loading.dart';
import 'package:tubes_pemmob/admin/notification_admin.dart';
import 'package:tubes_pemmob/admin/profile_admin.dart';
import 'package:tubes_pemmob/admin/bahan_admin.dart';
import 'package:tubes_pemmob/admin/laba_rugi_admin.dart';
import 'package:tubes_pemmob/admin/resep_admin.dart';
import 'package:tubes_pemmob/admin/stock_adjustment_admin.dart';
import 'package:tubes_pemmob/admin/waste_monitoring_admin.dart';
import 'pengadaan_admin.dart';

class AdminHome extends StatefulWidget {
  // Membuat halaman utama Admin.
  const AdminHome({super.key});

  @override
  // Membuat state untuk mengelola halaman utama Admin.
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  static const Color primary = Color(0xFF143C2D);
  static const Color background = Color(0xFFF4F8F5);
  static const Color textColor = Color(0xFF17212D);
  static const Color muted = Color(0xFF758078);
  static const Color lightGreen = Color(0xFFE1F0DE);

  int _selectedIndex = 0;
  bool _isLoading = true;

  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stocksStream =
      StockFirestoreService.watchStocks();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _ordersStream =
      FirebaseFirestore.instance.collection('orders').snapshots();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _expensesStream =
      FirebaseFirestore.instance
          .collection('financial_transactions')
          .where('type', isEqualTo: 'expense')
          .snapshots();

  final List<String> _menuNames = [
    'Beranda',
    'Bahan',
    'Resep',
    'Pengadaan',
    'Laba & Rugi',
  ];

  // Ikon menggunakan gaya rounded agar konsisten dengan navigasi
  // Kepala Dapur dan Kasir. Urutan tetap mengikuti lima halaman Admin.
  final List<IconData> _menuIcons = [
    Icons.home_rounded,
    Icons.inventory_2_rounded,
    Icons.menu_book_rounded,
    Icons.shopping_bag_rounded,
    Icons.trending_up_rounded,
  ];



  @override
  // Menjalankan inisialisasi dashboard saat halaman pertama kali dibuat.
  void initState() {
    super.initState();
    _initializeDashboard();
  }



  // Menyelesaikan proses loading awal dashboard.
  Future<void> _initializeDashboard() async {
    await Future.delayed(const Duration(milliseconds: 3000));

    if (!mounted) return;

    setState(() {
      _isLoading = false;
    });
  }



  // Membuka halaman notifikasi Admin.
  Future<void> _openNotification() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NotificationAdmin(onNavigate: _changeTab),
      ),
    );

    if (!mounted) return;

    setState(() {});
  }

  // Mengubah halaman sesuai menu navigasi yang dipilih.
  void _changeTab(int index) {
    // Index 5 dipakai sebagai penanda dari notifikasi waste,
    // bukan sebagai tab navigasi utama.
    if (index == 5) {
      _openWasteMonitoring();
      return;
    }

    if (index < 0 || index >= _menuNames.length) return;
    setState(() {
      _selectedIndex = index;
    });
  }

  // Membuka halaman pemantauan laporan waste.
  void _openWasteMonitoring() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const WasteMonitoringAdmin(),
      ),
    );
  }

 

  @override
  // Menyusun tampilan utama dan menentukan halaman yang ditampilkan.
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SavoraLoading(
        title: 'Menyiapkan SAVORA Admin',
        subtitle: 'Menyiapkan dashboard operasional...',
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: primary,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: background,
        body: _selectedIndex == 0
            ? SafeArea(top: false, child: _buildDashboard())
            : (_selectedIndex == 1 || _selectedIndex == 2)
                ? SafeArea(
                    top: false,
                    child: Column(
                      children: [
                        _buildAdminPageHeader(),
                        Expanded(
                          child: _selectedIndex == 1
                              ? const BahanAdmin()
                              : const ResepAdmin(),
                        ),
                      ],
                    ),
                  )
                : SafeArea(
                    // Jangan sisakan SafeArea di atas untuk Pengadaan dan
                    // Laba & Rugi. Header masing-masing halaman harus bisa
                    // menggambar warna sampai ke belakang status bar.
                    top: false,
                    child: _selectedIndex == 3
                        ? const PengadaanAdmin()
                        : _selectedIndex == 4
                            ? const LabaRugiAdmin()
                            : _selectedIndex == 5
                                ? const WasteMonitoringAdmin()
                                : _buildOtherPage(),
                  ),
        bottomNavigationBar: _buildBottomNavigation(),
      ),
    );
  }

  // Header tetap untuk halaman Bahan dan Resep.
  // Diletakkan di luar area scroll agar tidak ikut bergeser.
  // Menampilkan header khusus untuk halaman Bahan dan Resep.
  Widget _buildAdminPageHeader() {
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'SAVORA',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.circle, color: Color(0xFFACD684), size: 8),
                    const SizedBox(width: 6),
                    Text(
                      _selectedIndex == 1 ? 'Admin Bahan' : 'Admin Resep',
                      style: const TextStyle(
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

  // Mengambil data stok, pesanan, dan pengeluaran dari Firestore untuk dashboard.
  Widget _buildDashboard() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stocksStream,
      builder: (context, stockSnapshot) {
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _ordersStream,
          builder: (context, orderSnapshot) {
            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _expensesStream,
              builder: (context, expenseSnapshot) {
                if (stockSnapshot.hasError ||
                    orderSnapshot.hasError ||
                    expenseSnapshot.hasError) {
                  return _buildDashboardError();
                }

                if (!stockSnapshot.hasData ||
                    !orderSnapshot.hasData ||
                    !expenseSnapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final stocks = stockSnapshot.data!.docs
                    .map((doc) => StockFirestoreService.normalize(doc.data()))
                    .toList();
                final todayOrders = orderSnapshot.data!.docs.where((doc) {
                  final data = doc.data();
                  return data['status'] == 'paid' &&
                      _isToday(data['date'] ?? data['createdAt']);
                }).toList();
                final todayExpenses = expenseSnapshot.data!.docs.where((doc) {
                  final data = doc.data();
                  return _isToday(data['date'] ?? data['createdAt']);
                }).toList();

                  final stockValue = stocks.fold<double>(0, (total, item) {
                    final stok = _toDouble(item['stockQty']);
                    final harga = _toDouble(item['pricePerUnit']);
                    final satuan = (item['unit'] ?? '').toString().trim().toLowerCase();
                    final nilaiStok = satuan == 'gram'
                        ? (stok / 250) * harga
                        : stok * harga;

                    return total + nilaiStok;
                  });
                final lowStocks = stocks.where((item) {
                  return _toDouble(item['stockQty']) <=
                      _toDouble(item['minimumThreshold']);
                }).toList();
                final criticalStocks = stocks.where((item) {
                  return _toDouble(item['stockQty']) <=
                      _toDouble(item['criticalThreshold']);
                }).toList();
                final salesToday = todayOrders.fold<double>(0, (total, doc) {
                  return total + _toDouble(doc.data()['totalAmount']);
                });
                final expensesToday = todayExpenses.fold<double>(0, (total, doc) {
                  return total + _toDouble(doc.data()['amount']);
                });
                final profitToday = salesToday - expensesToday;

                final lowStockCards = lowStocks.take(2).map((item) {
                  final qty = _toDouble(item['stockQty']);
                  final min = _toDouble(item['minimumThreshold']);
                  final ratio = min > 0 ? (qty / min).clamp(0.0, 1.0) : 0.0;
                  final critical = qty <= _toDouble(item['criticalThreshold']);
                  return <String, dynamic>{
                    'nama': item['name'] ?? 'Bahan',
                    'sisa': '${_formatQty(qty)} ${item['unit'] ?? 'Pcs'}',
                    'minimum': '${_formatQty(min)} ${item['unit'] ?? 'Pcs'}',
                    'persen': ratio.toDouble(),
                    'warna': critical ? const Color(0xFFD94747) : Colors.orange,
                    'gambar': _stockImage(item['name']?.toString() ?? ''),
                  };
                }).toList();

                return _buildDashboardContent(
                  stockValue: stockValue,
                  lowStockCount: lowStocks.length,
                  criticalStocks: criticalStocks,
                  lowStockCards: lowStockCards,
                  expensesToday: expensesToday,
                  profitToday: profitToday,
                );
              },
            );
          },
        );
      },
    );
  }

  // Menyusun seluruh konten dashboard setelah data berhasil dimuat.
  Widget _buildDashboardContent({
    required double stockValue,
    required int lowStockCount,
    required List<Map<String, dynamic>> criticalStocks,
    required List<Map<String, dynamic>> lowStockCards,
    required double expensesToday,
    required double profitToday,
  }) {
    return Column(
      children: [
        _buildHeader(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildGreeting(),
                const SizedBox(height: 12),
                _buildSummary(
                  stockValue: stockValue,
                  lowStockCount: lowStockCount,
                  expensesToday: expensesToday,
                ),
                const SizedBox(height: 22),
                _buildCriticalStock(criticalStocks),
                const SizedBox(height: 24),
                _buildSectionTitle(
                  'Bahan Menipis',
                  'Lihat Semua',
                  onTap: () => _changeTab(1),
                ),
                const SizedBox(height: 14),
                if (lowStockCards.isEmpty)
                  _buildEmptyStockState()
                else
                  ...lowStockCards.map(_buildStockCard),
                const SizedBox(height: 12),
                _buildProfitCard(profitToday),
                const SizedBox(height: 22),
                const Text(
                  'Aksi Cepat',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 12),
                _buildQuickActions(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Menampilkan pesan ketika data dashboard gagal dimuat.
  Widget _buildDashboardError() {
    return Column(
      children: [
        _buildHeader(),
        const Expanded(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Data dashboard belum dapat dimuat. Periksa koneksi dan izin akses Firestore.',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // Memeriksa apakah tanggal data sama dengan tanggal hari ini.
  bool _isToday(dynamic value) {
    DateTime? date;
    if (value is Timestamp) date = value.toDate();
    if (value is DateTime) date = value;
    if (date == null) return false;
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  // Mengubah nilai menjadi double agar dapat digunakan dalam perhitungan.
  double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  // Mengubah jumlah stok menjadi teks tanpa angka desimal yang tidak diperlukan.
  String _formatQty(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : value.toStringAsFixed(1);

  // Memformat angka menjadi tampilan mata uang Rupiah.
  String _formatRupiah(num value) {
    final number = value.round().abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < number.length; i++) {
      buffer.write(number[i]);
      final remaining = number.length - i - 1;
      if (remaining > 0 && remaining % 3 == 0) buffer.write('.');
    }
    return '${value < 0 ? '- ' : ''}Rp ${buffer.toString()}';
  }

  // Menentukan lokasi gambar aset berdasarkan nama bahan.
  String? _stockImage(String name) {
    final value = name.toLowerCase();
   
    if (value.contains('air mineral')) {
  return 'assets/images/Bahan_Minuman/air_mineral.png';
    }

    if (value.contains('alas kertas pastry')) {
      return 'assets/images/Pastry/alas_kertas_pastry.png';
    }
    if (value.contains('aluminium foil')) {
      return 'assets/images/Perlengkapan_Operasional_Dapur/aluminium_foil.png';
    }
    if (value.contains('box pastry sedang')) {
      return 'assets/images/Pastry/box_pastry_sedang.png';
    }
    if (value.contains('red velvet')) {
      return 'assets/images/Bahan_Minuman/09_bubuk_red_velvet.png';
    }
    if (value.contains('fresh milk')) {
      return 'assets/images/Bahan_Minuman/02_susu_fresh_milk.png';
    }
    if (value.contains('biji kopi')) {
      return 'assets/images/Bahan_Minuman/06_biji_kopi.png';
    }
    if (value.contains('gula aren')) {
      return 'assets/images/Bahan_Minuman/gula_aren.png';
    }
    if (value.contains('gula pasir')) {
      return 'assets/images/Bahan_Minuman/gula_pasIr.png';
    }

    return null;
  }

  // Menampilkan informasi ketika tidak ada stok yang perlu direstok.
  Widget _buildEmptyStockState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Text(
        'Semua stok berada di atas batas minimum.',
        style: TextStyle(color: muted),
      ),
    );
  }


  // Menampilkan header dashboard Admin beserta tombol notifikasi dan profil.
  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        14,
        MediaQuery.of(context).padding.top + 10,
        14,
        12,
      ),
      decoration: BoxDecoration(
        color: primary,
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.16),
            blurRadius: 14,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: Image.asset(
                'assets/images/Logo_savora.png',
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(Icons.store_rounded, size: 30, color: primary);
                },
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'SAVORA Admin',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: const Color(0xFFACD684),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      'Outlet Buka',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Tombol Notifikasi Admin
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: StockFirestoreService.watchAdminNotifications(),
            builder: (context, snapshot) {
              final docs = snapshot.data?.docs ?? [];
              final hasUnread = docs.any((doc) => doc.data()['isRead'] != true);
              return GestureDetector(
                onTap: _openNotification,
                child: _headerIcon(
                  Icons.notifications_none,
                  showDot: hasUnread,
                ),
              );
            },
          ),

          const SizedBox(width: 8),
          // Tombol Profil Admin
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ProfileAdmin()),
              );
            },
            child: const CircleAvatar(
              radius: 22,
              backgroundColor: Color(0xFFACD684),
              child: CircleAvatar(
                radius: 19,
                backgroundColor: Color(0xFFE1F0DE),
                child: Icon(Icons.person, color: primary, size: 25),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Membuat ikon header dan indikator notifikasi jika ada pesan belum dibaca.
  Widget _headerIcon(IconData icon, {bool showDot = false}) {
    return Stack(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: Colors.white, size: 25),
        ),
        if (showDot)
          Positioned(
            right: 2,
            top: 2,
            child: Container(
              width: 11,
              height: 11,
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    );
  }

  

  // Menampilkan sapaan Admin pada bagian atas dashboard.
  Widget _buildGreeting() {
    return SizedBox(
      height: 220,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -20,
            top: 0,
            width: 220,
            height: 220,
            child: Container(
              decoration: const BoxDecoration(
                color: Color(0xFFDDEEDD),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(110),
                  bottomLeft: Radius.circular(110),
                  topRight: Radius.circular(80),
                  bottomRight: Radius.circular(80),
                ),
              ),
            ),
          ),
          Positioned(
            right: -20,
            top: 8,
            width: 245,
            height: 215,
            child: Image.asset(
              'assets/images/coffee_header.png',
              fit: BoxFit.contain,
              alignment: Alignment.centerRight,
              errorBuilder: (context, error, stackTrace) {
                return const Icon(Icons.coffee, size: 120, color: primary);
              },
            ),
          ),
          Positioned(
            left: 0,
            top: 32,
            right: 110,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Selamat siang,',
                  style: TextStyle(
                    color: Color(0xFF506D5F),
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Halo, Budi',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 29,
                    fontWeight: FontWeight.w800,
                    color: primary,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Yuk, mulai aktivitas hari ini!',
                  style: TextStyle(fontSize: 13, color: muted, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }


  // Menyusun ringkasan valuasi stok, kebutuhan restok, dan pengeluaran.
  Widget _buildSummary({
    required double stockValue,
    required int lowStockCount,
    required double expensesToday,
  }) {
    return SizedBox(
      height: 128,
      child: Row(
        children: [
          Expanded(
            child: _summaryCard(
              icon: Icons.account_balance_wallet_rounded,
              iconColor: primary,
              iconBackground: const Color(0xFFBFE4C8),
              title: 'Valuasi Stok',
              value: _formatRupiah(stockValue),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _summaryCard(
              icon: Icons.warning_amber_rounded,
              iconColor: const Color(0xFFD94747),
              iconBackground: const Color(0xFFFFDADA),
              title: 'Perlu Restock',
              value: '$lowStockCount Bahan',
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _summaryCard(
              icon: Icons.payments_outlined,
              iconColor: const Color(0xFF596477),
              iconBackground: const Color(0xFFE3E7EB),
              title: 'Pengeluaran',
              value: _formatRupiah(expensesToday),
            ),
          ),
        ],
      ),
    );
  }

  // Membuat satu kartu ringkasan dengan ikon, judul, dan nilai.
  Widget _summaryCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBackground,
    required String title,
    required String value,
  }) {
    return Container(
      height: 128,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBackground,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(height: 7),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
          const SizedBox(height: 3),
          Expanded(
            child: Align(
              alignment: Alignment.topLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: title == 'Perlu Restock'
                        ? const Color(0xFFD94747)
                        : textColor,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }


  // Menampilkan daftar singkat bahan yang berada pada kondisi stok kritis.
  Widget _buildCriticalStock(List<Map<String, dynamic>> criticalStocks) {
    final names = criticalStocks
        .take(3)
        .map((item) => (item['name'] ?? 'Bahan').toString())
        .join(', ');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: primary,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.15),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${criticalStocks.length} Bahan Kritis',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  names.isEmpty ? 'Tidak ada stok kritis' : names,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFFD9E4DD), fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () => _changeTab(1),
            style: ElevatedButton.styleFrom(
              foregroundColor: primary,
              backgroundColor: const Color(0xFFE4F4DF),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              elevation: 0,
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(width: 4),
                Text('Lihat Bahan', style: TextStyle(fontWeight: FontWeight.w800)),
                SizedBox(width: 4),
                Icon(Icons.arrow_forward, size: 17),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Membuat judul bagian beserta tombol aksi di sisi kanan.
  Widget _buildSectionTitle(
    String title,
    String action, {
    required VoidCallback onTap,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
        ),
        GestureDetector(
          onTap: onTap,
          child: Row(
            children: [
              Text(
                action,
                style: const TextStyle(
                  color: primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const Icon(Icons.chevron_right, color: primary),
            ],
          ),
        ),
      ],
    );
  }


  // Menampilkan informasi stok bahan, batas minimum, dan indikator persentase.
  Widget _buildStockCard(Map<String, dynamic> bahan) {
    final double persen = bahan['persen'] as double;

    final Color warnaPersen = persen <= 0.25
        ? Colors.orange
        : const Color(0xFFD94747);

    final Color backgroundPersen = persen <= 0.25
        ? const Color(0xFFFFE8CF)
        : const Color(0xFFFFDCDC);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 70,
            height: 74,
            decoration: BoxDecoration(
              color: const Color(0xFFF2F4F0),
              borderRadius: BorderRadius.circular(18),
            ),
            child: bahan['gambar'] != null
                ? Padding(
                    padding: const EdgeInsets.all(8),
                    child: Image.asset(
                      bahan['gambar'] as String,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(
                          Icons.inventory_2,
                          color: Color(0xFF718477),
                          size: 36,
                        );
                      },
                    ),
                  )
                : const Icon(
                    Icons.inventory_2,
                    color: Color(0xFF718477),
                    size: 36,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bahan['nama'] as String,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Sisa ${bahan['sisa']} / Min. ${bahan['minimum']}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFB94A45),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                    value: persen,
                    minHeight: 7,
                    backgroundColor: const Color(0xFFF3E8E8),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      bahan['warna'] as Color,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: backgroundPersen,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Text(
              '${(persen * 100).round()}%',
              style: TextStyle(
                color: warnaPersen,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }



  // Menampilkan selisih pemasukan dan pengeluaran hari ini.
  Widget _buildProfitCard(double profitToday) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFE5F3DE),
        border: Border.all(color: const Color(0xFFD0E7C8)),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Selisih Pemasukan & Pengeluaran Hari Ini',
                  style: TextStyle(
                    color: primary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _formatRupiah(profitToday),
                    style: TextStyle(
                      color: primary,
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  'Penjualan dibayar dikurangi seluruh pengeluaran',
                  style: TextStyle(
                    color: Color(0xFF57966B),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: () => _changeTab(4),
            borderRadius: BorderRadius.circular(30),
            child: Container(
              width: 46,
              height: 46,
              decoration: const BoxDecoration(
                color: primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.chevron_right,
                color: Colors.white,
                size: 28,
              ),
            ),
          ),
        ],
      ),
    );
  }



  // Menyusun tombol pintasan ke fitur opname, resep, pengadaan, dan waste.
  Widget _buildQuickActions() {
    return Row(
      children: [
        Expanded(
          child: _quickAction(
            icon: Icons.qr_code_scanner,
            label: 'Opname',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      const StockAdjustmentAdmin(mode: 'opname'),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _quickAction(
            icon: Icons.menu_book_rounded,
            label: 'Resep',
            onTap: () => _changeTab(2),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _quickAction(
            icon: Icons.shopping_bag_rounded,
            label: 'Pengadaan',
            onTap: () => _changeTab(3),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _quickAction(
            icon: Icons.delete_sweep_rounded,
            label: 'Laporan Waste',
            onTap: _openWasteMonitoring,
          ),
        ),
      ],
    );
  }

  // Membuat satu tombol pintasan dengan ikon dan label.
  Widget _quickAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: primary.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: primary, size: 32),
            const SizedBox(height: 10),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }


  // Menyusun navigasi bawah dan mengatur perpindahan tab dengan gestur geser.
  Widget _buildBottomNavigation() {
    return SafeArea(
      top: false,
      child: SizedBox(
        height: 100,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final itemWidth = width / _menuNames.length;

            return GestureDetector(
              onHorizontalDragEnd: (details) {
                final velocity = details.primaryVelocity ?? 0;

                if (velocity < -200 && _selectedIndex < _menuNames.length - 1) {
                  _changeTab(_selectedIndex + 1);
                } else if (velocity > 200 && _selectedIndex > 0) {
                  _changeTab(_selectedIndex - 1);
                }
              },
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _NotchedNavPainter(
                        selectedCenter: itemWidth * (_selectedIndex + 0.5),
                        color: primary,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 29,
                    bottom: 0,
                    child: Row(
                      children: List.generate(
                        _menuNames.length,
                        (index) => Expanded(child: _buildNavItem(index)),
                      ),
                    ),
                  ),
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeOutBack,
                    left: itemWidth * (_selectedIndex + 0.5) - 35,
                    top: 0,
                    child: Container(
                      width: 70,
                      height: 70,
                      decoration: const BoxDecoration(
                        color: Color(0xFFACD684),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(
                          _menuIcons[_selectedIndex],
                          color: primary,
                          size: 27,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // Membuat satu item menu pada navigasi bawah.
  Widget _buildNavItem(int index) {
    final bool isSelected = _selectedIndex == index;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _changeTab(index),
      child: SizedBox(
        height: 70,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (!isSelected)
              Icon(_menuIcons[index], color: Colors.white, size: 23)
            else
              const SizedBox(height: 23),
            const SizedBox(height: 5),
            if (isSelected)
              AnimatedOpacity(
                duration: const Duration(milliseconds: 250),
                opacity: 1,
                child: Text(
                  _menuNames[index],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }


  // Menampilkan halaman alternatif untuk menu yang belum memiliki tampilan khusus.
  Widget _buildOtherPage() {
  return Column(
    children: [
      // Header hanya tampil selain halaman Resep
      if (_selectedIndex != 2) _buildHeader(),

      Expanded(
        child: _selectedIndex == 2
            ? const ResepAdmin()
            : Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        color: lightGreen,
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: Icon(
                        _menuIcons[_selectedIndex],
                        size: 45,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      _menuNames[_selectedIndex],
                      style: const TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Halaman ini akan segera tersedia.',
                      style: TextStyle(
                        fontSize: 14,
                        color: muted,
                      ),
                    ),
                  ],
                ),
              ),
      ),
    ],
  );
}

  

}

// NAVIGATION PAINTER
class _NotchedNavPainter extends CustomPainter {
  final double selectedCenter;
  final Color color;

  _NotchedNavPainter({required this.selectedCenter, required this.color});

  @override
  // Menggambar latar navigasi bawah beserta lekukan untuk ikon menu aktif.
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path();

    const double top = 30;
    const double notchWidth = 70;
    const double notchDepth = 38;

    path.moveTo(0, top);
    path.lineTo(selectedCenter - notchWidth, top);

    path.cubicTo(
      selectedCenter - 35,
      top,
      selectedCenter - 35,
      top + notchDepth,
      selectedCenter,
      top + notchDepth,
    );

    path.cubicTo(
      selectedCenter + 35,
      top + notchDepth,
      selectedCenter + 35,
      top,
      selectedCenter + notchWidth,
      top,
    );

    path.lineTo(size.width, top);
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();

    canvas.drawShadow(path, Colors.black.withValues(alpha: 0.22), 10, true);

    canvas.drawPath(path, paint);
  }

  @override
  // Memeriksa apakah CustomPainter perlu menggambar ulang setelah posisi atau warna berubah.
  bool shouldRepaint(covariant _NotchedNavPainter oldDelegate) {
    return oldDelegate.selectedCenter != selectedCenter ||
        oldDelegate.color != color;
  }
}