import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:tubes_pemmob/widgets/savora_loading.dart';
import 'package:tubes_pemmob/owner/notification_owner.dart';
import 'package:tubes_pemmob/owner/profile_owner.dart';
import 'package:tubes_pemmob/owner/bahan_owner.dart';
import 'package:tubes_pemmob/owner/persetujuan_owner.dart';
import 'package:tubes_pemmob/owner/dashboard_owner.dart';
import 'package:tubes_pemmob/owner/laporan_owner.dart';
import 'package:tubes_pemmob/owner/pengaturan_owner.dart';

class OwnerHome extends StatefulWidget {
  const OwnerHome({super.key});

  @override
  State<OwnerHome> createState() => _OwnerHomeState();
}

class _OwnerHomeState extends State<OwnerHome> {
  static const Color primary = Color(0xFF143C2D);
  static const Color background = Color(0xFFF4F8F5);
  static const Color muted = Color(0xFF758078);


  int _selectedIndex = 0;
  bool _isLoading = true;

  final List<String> _menuNames = [
    'Beranda',
    'Persetujuan',
    'Laporan',
    'Bahan',
    'Pengaturan',
  ];

  final List<IconData> _menuIcons = [
    Icons.home_rounded,
    Icons.fact_check_outlined,
    Icons.bar_chart_rounded,
    Icons.inventory_2_outlined,
    Icons.settings_outlined,
  ];
  @override
  void initState() {
    super.initState();
    _initializeDashboard();
  }

  // ================= INITIALIZATION =================

  Future<void> _initializeDashboard() async {
    await Future.delayed(const Duration(milliseconds: 3000));

    if (!mounted) return;

    setState(() {
      _isLoading = false;
    });
  }

  void _changeTab(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Loading hanya muncul saat dashboard pertama kali dibuka.
    if (_isLoading) {
      return const SavoraLoading(
        title: 'Menyiapkan SAVORA Owner',
        subtitle: 'Menyiapkan dashboard pemilik outlet...',
      );
    }

    // Status bar mengikuti pola Kasir: latar hijau tua dengan ikon putih.
    // Area status bar dipisahkan agar header tidak tertimpa status bar.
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
            Container(
              height: MediaQuery.of(context).padding.top,
              color: primary,
            ),
            Expanded(
              child: SafeArea(
                top: false,
                bottom: false,
                child: _selectedIndex == 0
                    ? _buildDashboard()
                    : _buildOtherPage(),
              ),
            ),
          ],
        ),
        bottomNavigationBar: _buildBottomNavigation(),
      ),
    );
  }

  // ================= DASHBOARD OWNER =================

  // Isi beranda (data Firestore) ada di owner_dashboard.dart.
  Widget _buildDashboard() {
    return OwnerDashboardContent(
      // Header dashboard harus memakai latar hijau seperti halaman lain.
      header: Container(
        width: double.infinity,
        color: primary,
        child: _buildHeader(),
      ),
      onChangeTab: _changeTab,
    );
  }

  // ================= HEADER =================

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        20,
        10,
        16,
        4,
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
                    StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      stream: FirebaseFirestore.instance
                          .collection('pengaturan_outlet')
                          .doc('status_operasional')
                          .snapshots(),
                      builder: (context, snapshot) {
                        final isOpen =
                            snapshot.data?.data()?['isOpen'] as bool? ?? true;
                        return Flexible(
                          child: Text(
                            'Owner  •  ${isOpen ? 'Outlet Buka' : 'Outlet Tutup'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFDCE9DF),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => NotificationOwner(
                    onNavigate: (index) {
                      if (!mounted) return;
                      _changeTab(index);
                    },
                  ),
                ),
              );

              if (mounted) {
                setState(() {});
              }
            },
            child: _headerIcon(
              Icons.notifications_none,
              showDot: NotificationOwner.unreadCount > 0,
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ProfileOwner()),
              );
            },
            child: const CircleAvatar(
              radius: 22,
              backgroundColor: Color(0xFFACD684),
              child: CircleAvatar(
                radius: 19,
                backgroundColor: Colors.white,
                child: Icon(Icons.person, color: primary, size: 25),
              ),
            ),
          ),
        ],
      ),
    );
  }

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

  // ================= HALAMAN LAIN =================

  Widget _buildOtherPage() {
    // Setiap halaman selain Beranda memakai header Owner yang sama.
    // Konten halaman berada di bawah header, seperti pola TransaksiKasirPage.
    final Widget page;

    if (_selectedIndex == 1) {
      page = const PersetujuanOwner();
    } else if (_selectedIndex == 2) {
      page = const LaporanOwner();
    } else if (_selectedIndex == 3) {
      page = const BahanOwnerPage();
    } else if (_selectedIndex == 4) {
      page = const PengaturanOwnerPage();
    } else {
      page = Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                color: Colors.lightGreen,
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
              'Halaman ini akan kita buat berikutnya.',
              style: TextStyle(fontSize: 14, color: muted),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Container(
          width: double.infinity,
          color: primary,
          child: _buildHeader(),
        ),
        Expanded(child: page),
      ],
    );
  }

  // ================= BOTTOM NAVIGATION =================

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

  // ================= NAVIGATION ITEM =================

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

// ================= PAINTER BOTTOM NAVIGATION =================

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