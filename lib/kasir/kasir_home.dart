import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:tubes_pemmob/services/menu_firestore_service.dart';
import 'transaksi_kasir.dart';
import 'menu_kasir.dart';
import 'rekap_kasir.dart';
import 'profile_kasir.dart';
import 'notification_kasir.dart';

class KasirHome extends StatefulWidget {
  const KasirHome({super.key});

  @override
  State<KasirHome> createState() => _KasirHomeState();
}

class _KasirHomeState extends State<KasirHome> {
  static const Color primary = Color(0xFF143C2D);
  static const Color background = Color(0xFFF2F6F2);
  static const Color textColor = Color(0xFF17212D);
  static const Color muted = Color(0xFF758078);

  // [UI] Palet tambahan SAVORA (hanya untuk tampilan).
  static const Color accent = Color(0xFFACD684);
  static const Color sage = Color(0xFFE6F1E2);
  static const Color cardBorder = Color(0xFFDCE7DE);
  static const Color warmIcon = Color(0xFFB4581B);
  static const Color warmBg = Color(0xFFFFF0E2);

  static const List<String> _dayNames = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];
  static const List<String> _monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  int _selectedIndex = 0;
  late final Future<String> _cashierNameFuture;
  String? _selectedOrderId;
  Map<String, dynamic>? _selectedOrderData;
  int _detailRequestToken = 0;

  @override
  void initState() {
    super.initState();

    _cashierNameFuture = _loadCashierName();
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _cashierOrdersStreamFuture = Future.error(
        StateError('Sesi login kasir tidak ditemukan. Silakan login kembali.'),
      );
    } else {
      _cashierOrdersStreamFuture = Future.value(
        FirebaseFirestore.instance
            .collection('orders')
            .where('cashierUid', isEqualTo: user.uid)
            .snapshots(),
      );
    }
    _menusStream = FirebaseFirestore.instance
        .collection('menus')
        .snapshots();

    MenuFirestoreService.initializeMenus().catchError((error) {
      debugPrint('Gagal menyiapkan data menu: $error');
    });
  }

  // Empat tab Kasir, memakai gaya navbar custom milik Kepala Dapur.
  final List<String> _menuNames = ['Beranda', 'Menu', 'Transaksi', 'Rekap'];

  final List<IconData> _menuIcons = [
    Icons.home_rounded,
    Icons.local_cafe_rounded,
    Icons.shopping_bag_rounded,
    Icons.receipt_long_rounded,
  ];

  late final Future<Stream<QuerySnapshot<Map<String, dynamic>>>>
      _cashierOrdersStreamFuture;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _menusStream;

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

  void _changeTab(int index) {
    if (index < 0 || index >= _menuNames.length) return;
    setState(() => _selectedIndex = index);
  }

  void _openTransactionDetail(Map<String, dynamic> transaction) {
    final orderId = (transaction['orderId'] ?? transaction['_documentId'] ?? '')
        .toString();

    if (orderId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nomor transaksi tidak tersedia.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _selectedIndex = 2;
      _selectedOrderId = orderId;
      _selectedOrderData = Map<String, dynamic>.from(transaction);
      _detailRequestToken++;
    });
  }

  void _openProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ProfileKasir()),
    );
  }


  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: primary,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
      backgroundColor: background,
      body: Column(
        children: [
          // Area status bar menyatu dengan warna header SAVORA.
          Container(
            height: MediaQuery.of(context).padding.top,
            color: primary,
          ),
          Expanded(
            child: SafeArea(
              top: false,
              bottom: false,
              child: IndexedStack(
                index: _selectedIndex,
                children: [
                  _buildDashboard(),
                  MenuKasirPage(
                    header: _buildHeader(),
                  ),
                  TransaksiKasirPage(
                    header: _buildHeader(),
                    selectedOrderId: _selectedOrderId,
                    selectedOrderData: _selectedOrderData,
                    detailRequestToken: _detailRequestToken,
                  ),
                  RekapKasirPage(
                    header: _buildHeader(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomNavigation(),
      ),
    );
  }

  // ===================== HEADER (DIPAKAI BERSAMA) =====================
  // [UI] Header bersama untuk halaman Menu, Transaksi, dan Rekap.
  // Tampilannya sama seperti sebelumnya; isi barisnya dipindah ke
  // _buildHeaderRow() agar bisa dipakai ulang oleh hero dashboard.
  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 22),
      // Header halaman Menu, Transaksi, dan Rekap mengikuti Owner:
      // latar hijau rata tanpa radius di bagian bawah.
      decoration: const BoxDecoration(color: primary),
      child: _buildHeaderRow(),
    );
  }

  // Baris logo + identitas + tombol profil/logout (logo & fungsi tidak berubah).
  Widget _buildHeaderRow() {
    return Row(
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
              errorBuilder: (context, error, stackTrace) {
                return const Icon(
                  Icons.store_rounded,
                  size: 29,
                  color: primary,
                );
              },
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
                  Icon(Icons.circle, color: accent, size: 8),
                  SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Kasir  •  Pelayanan Penjualan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Color(0xFFDCE9DF),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        // Notifikasi di sebelah kiri.
        _buildNotificationButton(),
        const SizedBox(width: 8),
        // Profil di sebelah kanan. Logout tersedia di halaman Profil.
        GestureDetector(
          onTap: _openProfile,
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
    );
  }

  void _openNotification() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotificationKasir()),
    );
  }

  Widget _buildNotificationButton() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('notifikasi_kasir')
          .where('recipientRole', isEqualTo: 'kasir')
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        final hasUnread = docs.any((doc) => doc.data()['isRead'] != true);

        return Tooltip(
          message: 'Notifikasi',
          child: GestureDetector(
            onTap: _openNotification,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.notifications_none_rounded,
                    color: Colors.white,
                    size: 25,
                  ),
                ),
                if (hasUnread)
                  Positioned(
                    right: 1,
                    top: 1,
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
            ),
          ),
        );
      },
    );
  }


  // ===================== DASHBOARD (STATE & DATA) =====================

  // [UI] Untuk state loading/error, header tetap tampil di atas pesan.
  Widget _withHeader(Widget child) {
    return Column(
      children: [
        _buildHeader(),
        Expanded(child: child),
      ],
    );
  }

  Widget _buildDashboard() {
    return FutureBuilder<Stream<QuerySnapshot<Map<String, dynamic>>>>(
      future: _cashierOrdersStreamFuture,
      builder: (context, streamSnapshot) {
        if (streamSnapshot.hasError) {
          return _withHeader(
            _buildDashboardMessage(
              icon: Icons.cloud_off_outlined,
              title: 'Gagal memuat profil kasir',
              message:
                  'Nama kasir tidak dapat diambil dari Firestore.\n${streamSnapshot.error}',
            ),
          );
        }

        if (streamSnapshot.connectionState == ConnectionState.waiting ||
            !streamSnapshot.hasData) {
          return _withHeader(
            const Center(
              child: CircularProgressIndicator(color: primary),
            ),
          );
        }

        return _buildDashboardOrders(streamSnapshot.data!);
      },
    );
  }

  Widget _buildDashboardOrders(
    Stream<QuerySnapshot<Map<String, dynamic>>> cashierOrdersStream,
  ) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: cashierOrdersStream,
      builder: (context, orderSnapshot) {
        if (orderSnapshot.hasError) {
          return _withHeader(
            _buildDashboardMessage(
              icon: Icons.cloud_off_outlined,
              title: 'Gagal memuat dashboard',
              message:
                  'Periksa koneksi internet dan aturan akses Firestore.\n${orderSnapshot.error}',
            ),
          );
        }

        if (orderSnapshot.connectionState == ConnectionState.waiting) {
          return _withHeader(
            const Center(
              child: CircularProgressIndicator(color: primary),
            ),
          );
        }

        final List<QueryDocumentSnapshot<Map<String, dynamic>>> allOrders =
            orderSnapshot.data?.docs ??
                <QueryDocumentSnapshot<Map<String, dynamic>>>[];
        allOrders.sort((a, b) {
          final dateA = _orderDate(a.data());
          final dateB = _orderDate(b.data());
          if (dateA == null && dateB == null) return 0;
          if (dateA == null) return 1;
          if (dateB == null) return -1;
          return dateB.compareTo(dateA);
        });

        final now = DateTime.now();
        final todayStart = DateTime(now.year, now.month, now.day);
        final tomorrowStart = todayStart.add(const Duration(days: 1));

        final todayOrders = allOrders.where((document) {
          final date = _orderDate(document.data());
          return date != null &&
              !date.isBefore(todayStart) &&
              date.isBefore(tomorrowStart);
        }).toList();

        final paidToday = todayOrders.where((document) {
          return _isPaidStatus(
            (document.data()['status'] ?? '').toString(),
          );
        }).toList();

        final totalRevenue = paidToday.fold<int>(
          0,
          (total, document) => total + _orderAmount(document.data()),
        );
        final recentOrders = allOrders.take(3).map((document) {
          return <String, dynamic>{
            ...document.data(),
            '_documentId': document.id,
          };
        }).toList();

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _menusStream,
          builder: (context, menuSnapshot) {
            final menus = menuSnapshot.data?.docs ?? [];
            final availableMenus = menus.where((document) {
              return (document.data()['status'] ?? '')
                      .toString()
                      .toLowerCase() ==
                  'tersedia';
            }).length;
            final soldOutMenus = menus.where((document) {
              return (document.data()['status'] ?? '')
                      .toString()
                      .toLowerCase() ==
                  'habis';
            }).length;

            return _buildDashboardContent(
              totalTransactions: todayOrders.length,
              totalRevenue: totalRevenue,
              completedOrders: paidToday.length,
              availableMenus: availableMenus,
              soldOutMenus: soldOutMenus,
              recentTransactions: recentOrders,
              menuError: menuSnapshot.hasError,
              menuLoading: menuSnapshot.connectionState == ConnectionState.waiting,
            );
          },
        );
      },
    );
  }

  // [UI] Seluruh dashboard (hero + isi) berada dalam satu scroll.
  Widget _buildDashboardContent({
    required int totalTransactions,
    required int totalRevenue,
    required int completedOrders,
    required int availableMenus,
    required int soldOutMenus,
    required List<Map<String, dynamic>> recentTransactions,
    required bool menuError,
    required bool menuLoading,
  }) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildDashboardHero(totalRevenue: totalRevenue),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSummary(
                  totalTransactions: totalTransactions,
                  completedOrders: completedOrders,
                  availableMenus: availableMenus,
                  soldOutMenus: soldOutMenus,
                  menuError: menuError,
                  menuLoading: menuLoading,
                ),
                const SizedBox(height: 20),
                _buildQuickActions(),
                const SizedBox(height: 28),
                _buildRecentTransactions(recentTransactions),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboardMessage({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: sage,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: primary, size: 30),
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
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: muted,
                fontSize: 11.5,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===================== HELPER DATA (TIDAK DIUBAH) =====================

  DateTime? _orderDate(Map<String, dynamic> data) {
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

  int _orderAmount(Map<String, dynamic> data) {
    final value = data['totalAmount'];
    return value is num ? value.toInt() : int.tryParse('$value') ?? 0;
  }

  String _formatOrderTime(Map<String, dynamic> data) {
    final date = _orderDate(data);
    if (date == null) return '--:--';
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute WIB';
  }

  String _orderItemsLabel(Map<String, dynamic> data) {
    final rawItems = data['items'];
    if (rawItems is! List || rawItems.isEmpty) {
      return 'Detail menu tidak tersedia';
    }

    final items = rawItems.whereType<Map>().toList();
    if (items.isEmpty) return 'Detail menu tidak tersedia';

    final labels = items.take(2).map((item) {
      final name = (item['name'] ?? 'Menu').toString();
      final quantity = item['quantity'];
      if (quantity is num && quantity > 1) {
        return '$name x${quantity.toInt()}';
      }
      return name;
    }).toList();

    if (items.length > 2) {
      labels.add('+${items.length - 2} menu lainnya');
    }
    return labels.join(' • ');
  }

  String _todayLabel() {
    final now = DateTime.now();
    return '${_dayNames[now.weekday - 1]}, ${now.day} ${_monthNames[now.month - 1]} ${now.year}';
  }

  String _formatRupiahCompact(int value) {
    if (value >= 1000000000) {
      return 'Rp ${(value / 1000000000).toStringAsFixed(2)} M';
    }
    if (value >= 1000000) {
      return 'Rp ${(value / 1000000).toStringAsFixed(2)} jt';
    }
    if (value >= 1000) {
      return 'Rp ${(value / 1000).toStringAsFixed(0)} rb';
    }
    return 'Rp $value';
  }

  // ===================== HERO: HEADER + SAPAAN + PENDAPATAN =====================
  // Satu permukaan hijau tua yang menyatu dengan bagian atas layar.

  Widget _buildDashboardHero({required int totalRevenue}) {
    const radius = BorderRadius.vertical(bottom: Radius.circular(34));

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(color: primary, borderRadius: radius),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            Positioned(
              right: -70,
              top: -60,
              child: _decorCircle(210, 0.06),
            ),
            Positioned(
              left: -60,
              bottom: -90,
              child: _decorCircle(190, 0.05),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeaderRow(),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: _buildGreeting(),
                  ),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: _buildRevenuePanel(totalRevenue),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _decorCircle(double size, double alpha) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: alpha),
      ),
    );
  }

  // Sapaan ringkas sesuai nama akun yang sedang login.
  Widget _buildGreeting() {
    return FutureBuilder<String>(
      future: _cashierNameFuture,
      builder: (context, snapshot) {
        final cashierName = snapshot.data ?? 'Kasir';

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'SAVORA POINT OF SALE',
              style: TextStyle(
                color: accent,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Halo, $cashierName! 👋',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 25,
                height: 1.08,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                const Icon(Icons.calendar_today_rounded,
                    color: accent, size: 12),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Kasir  •  ${_todayLabel()}',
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
      },
    );
  }

  // Statistik utama: Total Pendapatan, angka paling menonjol di layar.
  Widget _buildRevenuePanel(int totalRevenue) {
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
                  color: accent,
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
                  'Total Pendapatan',
                  style: TextStyle(
                    color: Color(0xFFDCE9DF),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Hari ini',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _formatRupiahCompact(totalRevenue),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 34,
                height: 1.05,
                letterSpacing: -0.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Dari transaksi lunas',
            style: TextStyle(color: Color(0xFFCFE0D4), fontSize: 12),
          ),
          const SizedBox(height: 9),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.12)),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                width: 7,
                height: 8,
                decoration: const BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Ringkasan diperbarui otomatis dari Firestore',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Color(0xFFCFE0D4), fontSize: 11),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===================== RINGKASAN: TRANSAKSI, SELESAI, MENU =====================

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: primary,
        fontSize: 17,
        fontWeight: FontWeight.w900,
      ),
    );
  }

  Widget _buildSummary({
    required int totalTransactions,
    required int completedOrders,
    required int availableMenus,
    required int soldOutMenus,
    required bool menuError,
    required bool menuLoading,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Ringkasan Hari Ini'),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _summaryCard(
                  icon: Icons.shopping_cart_outlined,
                  title: 'Total Transaksi',
                  value: '$totalTransactions',
                  subtitle: 'Pesanan hari ini',
                  iconColor: primary,
                  cardColor: Colors.white,
                  background: sage,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _summaryCard(
                  icon: Icons.check_circle_outline_rounded,
                  title: 'Pesanan Selesai',
                  value: '$completedOrders',
                  subtitle: 'Pembayaran berhasil',
                  iconColor: primary,
                  cardColor: Colors.white,
                  background: accent.withValues(alpha: 0.45),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _buildMenuStatus(
          availableMenus: availableMenus,
          soldOutMenus: soldOutMenus,
          menuError: menuError,
          menuLoading: menuLoading,
        ),
      ],
    );
  }

  // Kartu angka besar: angka dominan, label kecil.
  Widget _summaryCard({
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
    required Color iconColor,
    required Color cardColor,
    Color background = Colors.white,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: primary,
                    fontSize: 11.5,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                color: primary,
                fontSize: 34,
                height: 1.05,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: primary.withValues(alpha: 0.7),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  // Status Menu: kartu lebar dengan bar ketersediaan (hanya visual,
  // dihitung dari angka tersedia/habis yang sudah ada).
  Widget _buildMenuStatus({
    required int availableMenus,
    required int soldOutMenus,
    required bool menuError,
    required bool menuLoading,
  }) {
    final hasSoldOut = soldOutMenus > 0;
    final total = availableMenus + soldOutMenus;
    final ratio = total == 0 ? 0.0 : availableMenus / total;
    final unavailable = menuError || menuLoading;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: hasSoldOut ? warmBg : sage,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.local_cafe_outlined,
                  color: hasSoldOut ? warmIcon : primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Status Menu',
                      style: TextStyle(
                        color: muted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        unavailable ? '—' : '$availableMenus tersedia',
                        style: const TextStyle(
                          color: primary,
                          fontSize: 24,
                          height: 1.1,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (!unavailable)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: hasSoldOut ? warmBg : sage,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$soldOutMenus menu habis',
                    style: TextStyle(
                      color: hasSoldOut ? warmIcon : primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: unavailable ? 0 : ratio,
              minHeight: 8,
              backgroundColor: hasSoldOut ? warmBg : sage,
              valueColor: const AlwaysStoppedAnimation<Color>(primary),
            ),
          ),
          if (menuError || menuLoading) ...[
            const SizedBox(height: 8),
            Text(
              menuError
                  ? 'Data menu tidak dapat dimuat'
                  : 'Memuat data menu...',
              style: const TextStyle(color: muted, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  // ===================== QUICK ACTIONS =====================

  Widget _buildQuickActions() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 11,
          child: _quickAction(
            title: 'Lihat Transaksi',
            subtitle: 'Riwayat pesanan',
            icon: Icons.point_of_sale_rounded,
            filled: true,
            onTap: () => _changeTab(2),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 9,
          child: _quickAction(
            title: 'Lihat Menu',
            subtitle: 'Daftar produk',
            icon: Icons.local_cafe_rounded,
            filled: false,
            onTap: () => _changeTab(1),
          ),
        ),
      ],
    );
  }

  Widget _quickAction({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool filled,
    required VoidCallback onTap,
  }) {
    final fg = filled ? Colors.white : primary;
    final sub = filled ? const Color(0xFFCFE0D4) : muted;

    return Material(
      color: filled ? primary : sage,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: filled ? accent : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: primary, size: 21),
                  ),
                  const Spacer(),
                  Icon(Icons.arrow_outward_rounded, color: fg, size: 20),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: sub, fontSize: 11.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===================== TRANSAKSI TERBARU =====================
  // Daftar langsung di atas latar (tanpa kartu putih besar),
  // dipisahkan garis tipis, ala daftar transaksi POS.

  Widget _buildRecentTransactions(
    List<Map<String, dynamic>> transactions,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _sectionTitle('Transaksi Terbaru')),
            Material(
              color: sage,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _changeTab(2),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Lihat Semua',
                        style: TextStyle(
                          color: primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: primary,
                        size: 17,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (transactions.isEmpty)
          _buildEmptyTransactions()
        else
          ...transactions.asMap().entries.map((entry) {
            return Column(
              children: [
                _transactionItem(entry.value),
                if (entry.key != transactions.length - 1)
                  const Divider(
                    color: Color(0xFFDDE6DF),
                    height: 1,
                    thickness: 1,
                    indent: 60,
                  ),
              ],
            );
          }),
      ],
    );
  }

  Widget _buildEmptyTransactions() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
      decoration: BoxDecoration(
        color: sage.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cardBorder, width: 1.4),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.receipt_long_outlined,
              color: primary,
              size: 26,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Belum ada transaksi.',
            style: TextStyle(
              color: primary,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Transaksi terbaru akan muncul di sini.',
            style: TextStyle(color: muted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Widget _transactionItem(Map<String, dynamic> item) {
    final documentId = (item['orderId'] ?? item['_documentId'] ?? '').toString();
    final orderLabel = documentId.isEmpty
        ? 'Transaksi'
        : documentId.length > 18
            ? '${documentId.substring(0, 18)}…'
            : documentId;

    final rawStatus = (item['status'] ?? '').toString().trim();
    final isPaid = _isPaidStatus(rawStatus);
    final statusLabel = rawStatus.isEmpty
        ? ''
        : isPaid
            ? 'Lunas'
            : rawStatus[0].toUpperCase() + rawStatus.substring(1);

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openTransactionDetail(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 2),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isPaid ? accent.withValues(alpha: 0.5) : sage,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.local_cafe_rounded,
                  color: primary,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            orderLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: textColor,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (statusLabel.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isPaid ? primary : warmBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              statusLabel,
                              style: TextStyle(
                                color: isPaid ? Colors.white : warmIcon,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _orderItemsLabel(item),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: muted, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _formatRupiahCompact(_orderAmount(item)),
                    style: const TextStyle(
                      color: primary,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        size: 11,
                        color: muted,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        _formatOrderTime(item),
                        style: const TextStyle(color: muted, fontSize: 10.5),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ================= NAVBAR PILL SOLID + ACTIVE ICON =================
  // [UI] Bagian navbar TIDAK diubah sama sekali.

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
}

// Pill lonjong dengan cekungan lembut untuk lingkaran ikon aktif.
class _NotchedNavPainter extends CustomPainter {
  final double selectedCenter;
  final Color color;

  _NotchedNavPainter({required this.selectedCenter, required this.color});

  @override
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
  bool shouldRepaint(covariant _NotchedNavPainter oldDelegate) {
    return oldDelegate.selectedCenter != selectedCenter ||
        oldDelegate.color != color;
  }
}