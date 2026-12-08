import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:tubes_pemmob/services/menu_firestore_service.dart';
import 'transaksi_kasir.dart';
import 'menu_kasir.dart';
import 'rekap_kasir.dart';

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

  int _selectedIndex = 0;
  String? _selectedOrderId;
  Map<String, dynamic>? _selectedOrderData;
  int _detailRequestToken = 0;

  @override
  void initState() {
    super.initState();

    _cashierOrdersStreamFuture = _loadCashierName().then((cashierName) {
      return FirebaseFirestore.instance
          .collection('orders')
          .where('cashierName', isEqualTo: cashierName)
          .snapshots();
    });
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

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          'Konfirmasi Logout',
          style: TextStyle(color: primary, fontWeight: FontWeight.w800),
        ),
        content: const Text('Apakah kamu yakin ingin keluar dari akun Kasir?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal', style: TextStyle(color: muted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await FirebaseAuth.instance.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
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
      bottomNavigationBar: _buildBottomNavigation(),
    );
  }

  // Header mengikuti gaya header DapurHome, tombol profil diganti logout.
  Widget _buildHeader() {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 14, 18, 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.07),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFE2F0DF),
              borderRadius: BorderRadius.circular(17),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: Image.asset(
                'assets/images/Logo_savora.png',
                fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                  return const Icon(Icons.store, size: 30, color: primary);
                },
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SAVORA Kasir',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 5),
                Row(
                  children: [
                    Icon(Icons.circle, color: Color(0xFF39A65B), size: 8),
                    SizedBox(width: 6),
                    Text(
                      'Pelayanan Penjualan',
                      style: TextStyle(
                        color: primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Logout',
            onPressed: _logout,
            icon: const Icon(Icons.logout_rounded, color: primary),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboard() {
    return Column(
      children: [
        _buildHeader(),
        Expanded(
          child: FutureBuilder<Stream<QuerySnapshot<Map<String, dynamic>>>>(
            future: _cashierOrdersStreamFuture,
            builder: (context, streamSnapshot) {
              if (streamSnapshot.hasError) {
                return _buildDashboardMessage(
                  icon: Icons.cloud_off_outlined,
                  title: 'Gagal memuat profil kasir',
                  message:
                      'Nama kasir tidak dapat diambil dari Firestore.\n${streamSnapshot.error}',
                );
              }

              if (streamSnapshot.connectionState == ConnectionState.waiting ||
                  !streamSnapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: primary),
                );
              }

              return _buildDashboardOrders(streamSnapshot.data!);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDashboardOrders(
    Stream<QuerySnapshot<Map<String, dynamic>>> cashierOrdersStream,
  ) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: cashierOrdersStream,
      builder: (context, orderSnapshot) {
        if (orderSnapshot.hasError) {
          return _buildDashboardMessage(
            icon: Icons.cloud_off_outlined,
            title: 'Gagal memuat dashboard',
            message:
                'Periksa koneksi internet dan aturan akses Firestore.\n${orderSnapshot.error}',
          );
        }

        if (orderSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: primary),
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
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildGreeting(),
          const SizedBox(height: 17),
          _buildSummary(
            totalTransactions: totalTransactions,
            totalRevenue: totalRevenue,
            completedOrders: completedOrders,
            availableMenus: availableMenus,
            soldOutMenus: soldOutMenus,
            menuError: menuError,
            menuLoading: menuLoading,
          ),
          const SizedBox(height: 16),
          _buildQuickActions(),
          const SizedBox(height: 20),
          _buildRecentTransactions(recentTransactions),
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
            Icon(icon, color: primary, size: 42),
            const SizedBox(height: 12),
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
                fontSize: 11,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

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

  Widget _buildGreeting() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF236D3E), Color(0xFF12432D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.16),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -12,
            bottom: -24,
            child: Icon(
              Icons.local_cafe_rounded,
              size: 130,
              color: Colors.white.withValues(alpha: 0.10),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'SAVORA POINT OF SALE',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              const SizedBox(height: 15),
              const Text(
                'Halo, Kasir! 👋',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Siap melayani pesanan hari ini?',
                style: TextStyle(color: Color(0xFFDCE9E0), fontSize: 12),
              ),
              const SizedBox(height: 17),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.calendar_today_rounded,
                      color: Colors.white,
                      size: 15,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _todayLabel(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _todayLabel() {
    final now = DateTime.now();
    const days = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    const months = [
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
    return '${days[now.weekday - 1]}, ${now.day} ${months[now.month - 1]} ${now.year}';
  }

  Widget _buildSummary({
    required int totalTransactions,
    required int totalRevenue,
    required int completedOrders,
    required int availableMenus,
    required int soldOutMenus,
    required bool menuError,
    required bool menuLoading,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Ringkasan Hari Ini',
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
              child: _summaryCard(
                icon: Icons.shopping_cart_outlined,
                title: 'Total Transaksi',
                value: '$totalTransactions',
                subtitle: 'Pesanan hari ini',
                iconColor: const Color(0xFF26764A),
                cardColor: const Color(0xFFEAF4EA),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _summaryCard(
                icon: Icons.payments_outlined,
                title: 'Total Pendapatan',
                value: _formatRupiahCompact(totalRevenue),
                subtitle: 'Dari transaksi lunas',
                iconColor: const Color(0xFF26764A),
                cardColor: const Color(0xFFEAF4EA),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _summaryCard(
                icon: Icons.check_circle_outline_rounded,
                title: 'Pesanan Selesai',
                value: '$completedOrders',
                subtitle: 'Pembayaran berhasil',
                iconColor: const Color(0xFF26764A),
                cardColor: const Color(0xFFEAF4EA),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _summaryCard(
                icon: Icons.local_cafe_outlined,
                title: 'Status Menu',
                value: (menuError || menuLoading)
                    ? '—'
                    : '$availableMenus tersedia',
                subtitle: menuError
                    ? 'Data menu tidak dapat dimuat'
                    : menuLoading
                        ? 'Memuat data menu...'
                        : '$soldOutMenus menu habis',
                iconColor: soldOutMenus > 0
                    ? const Color(0xFFB87538)
                    : const Color(0xFF26764A),
                cardColor: soldOutMenus > 0
                    ? const Color(0xFFFFF1E5)
                    : const Color(0xFFEAF4EA),
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        const Text(
          '* Ringkasan diperbarui otomatis dari Firestore.',
          style: TextStyle(color: muted, fontSize: 9),
        ),
      ],
    );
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

  Widget _summaryCard({
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
    required Color iconColor,
    required Color cardColor,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 132),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: const Color(0xFFE8EEE8)),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.045),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 39,
            height: 39,
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: textColor,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                color: primary,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: muted, fontSize: 9),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Row(
      children: [
        Expanded(
          child: _quickAction(
            title: 'Lihat Transaksi',
            icon: Icons.point_of_sale_rounded,
            filled: true,
            onTap: () => _changeTab(2),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _quickAction(
            title: 'Lihat Menu',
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
    required IconData icon,
    required bool filled,
    required VoidCallback onTap,
  }) {
    return Material(
      color: filled ? primary : Colors.white,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: filled ? primary : const Color(0xFFB8CDBB),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: filled ? Colors.white : primary, size: 21),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  title,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: filled ? Colors.white : primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: filled ? Colors.white : primary,
                size: 19,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecentTransactions(
    List<Map<String, dynamic>> transactions,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(23),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Transaksi Terbaru',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => _changeTab(2),
                style: TextButton.styleFrom(
                  minimumSize: const Size(88, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                child: const Text(
                  'Lihat Semua',
                  style: TextStyle(
                    color: primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          if (transactions.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 22),
              child: Text(
                'Belum ada transaksi.',
                style: TextStyle(color: muted, fontSize: 11),
              ),
            )
          else
            ...transactions.asMap().entries.map((entry) {
              return Column(
                children: [
                  _transactionItem(entry.value),
                  if (entry.key != transactions.length - 1)
                    const Divider(
                      color: Color(0xFFF0F2EF),
                      height: 1,
                      indent: 58,
                    ),
                ],
              );
            }),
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

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openTransactionDetail(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
          child: Row(
            children: [
              Container(
                width: 45,
                height: 45,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF3E9),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.local_cafe_rounded,
                  color: primary,
                  size: 23,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      orderLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: textColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _orderItemsLabel(item),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
                    _formatRupiahCompact(_orderAmount(item)),
                    style: const TextStyle(
                      color: primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatOrderTime(item),
                    style: const TextStyle(color: muted, fontSize: 9),
                  ),
                ],
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF9BA49D),
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ================= NAVBAR PILL SOLID + ACTIVE ICON =================

  Widget _buildBottomNavigation() {
    return SafeArea(
      top: false,
      child: SizedBox(
        height: 100,
        child: LayoutBuilder(
          builder: (context, constraints) {
            const horizontalMargin = 18.0;
            final navWidth = constraints.maxWidth - (horizontalMargin * 2);
            final itemWidth = navWidth / _menuNames.length;
            final selectedCenter =
                horizontalMargin + itemWidth * (_selectedIndex + 0.5);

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
                  // Pill lonjong hijau solid dengan cekungan di posisi ikon aktif.
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _PillNotchNavPainter(
                        selectedCenter: selectedCenter,
                        color: primary,
                      ),
                    ),
                  ),

                  // Perilaku lama dipertahankan: tab aktif menampilkan teks,
                  // sedangkan tab lain hanya menampilkan ikon.
                  Positioned(
                    left: horizontalMargin,
                    right: horizontalMargin,
                    top: 27,
                    bottom: 8,
                    child: Row(
                      children: List.generate(
                        _menuNames.length,
                        (index) => Expanded(child: _buildNavItem(index)),
                      ),
                    ),
                  ),

                  // Ikon aktif mengambang dan bergerak dengan animasi lama.
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeOutBack,
                    left: selectedCenter - 33,
                    top: 0,
                    child: IgnorePointer(
                      child: Container(
                        width: 66,
                        height: 66,
                        decoration: BoxDecoration(
                          color: const Color(0xFFB9DF8F),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFFF7FFF0),
                            width: 4,
                          ),
                          boxShadow: [
                            BoxShadow(
                              // Cahaya tipis hanya pada ikon aktif.
                              color: const Color(0xFFB9DF8F)
                                  .withValues(alpha: 0.20),
                              blurRadius: 12,
                              spreadRadius: 1,
                              offset: const Offset(0, 2),
                            ),
                            BoxShadow(
                              color: const Color(0xFF102F24)
                                  .withValues(alpha: 0.18),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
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
    final isSelected = _selectedIndex == index;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _changeTab(index),
      child: SizedBox(
        height: 68,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isSelected)
              const SizedBox(height: 23)
            else
              Icon(
                _menuIcons[index],
                color: Colors.white,
                size: 22,
              ),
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
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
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
class _PillNotchNavPainter extends CustomPainter {
  final double selectedCenter;
  final Color color;

  const _PillNotchNavPainter({
    required this.selectedCenter,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const left = 18.0;
    final right = size.width - 18.0;
    const top = 24.0;
    final bottom = size.height - 8.0;
    const radius = 34.0;
    const notchHalfWidth = 42.0;
    const notchDepth = 31.0;

    final center = selectedCenter.clamp(
      left + radius + 2,
      right - radius - 2,
    );

    final path = Path()
      ..moveTo(left + radius, top)
      ..lineTo(center - notchHalfWidth, top)
      ..cubicTo(
        center - 26, top,
        center - 28, top + notchDepth,
        center, top + notchDepth,
      )
      ..cubicTo(
        center + 28, top + notchDepth,
        center + 26, top,
        center + notchHalfWidth, top,
      )
      ..lineTo(right - radius, top)
      ..quadraticBezierTo(right, top, right, top + radius)
      ..lineTo(right, bottom - radius)
      ..quadraticBezierTo(right, bottom, right - radius, bottom)
      ..lineTo(left + radius, bottom)
      ..quadraticBezierTo(left, bottom, left, bottom - radius)
      ..lineTo(left, top + radius)
      ..quadraticBezierTo(left, top, left + radius, top)
      ..close();

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    canvas.drawShadow(
      path,
      const Color(0xFF102F24).withValues(alpha: 0.20),
      11,
      true,
    );
    canvas.drawPath(path, fillPaint);

    final edgePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawPath(path, edgePaint);
  }

  @override
  bool shouldRepaint(covariant _PillNotchNavPainter oldDelegate) {
    return oldDelegate.selectedCenter != selectedCenter ||
        oldDelegate.color != color;
  }
}

