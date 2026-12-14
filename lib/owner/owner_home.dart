import 'package:flutter/material.dart';
import 'package:tubes_pemmob/widgets/savora_loading.dart';
import 'package:tubes_pemmob/owner/notification_owner.dart';
import 'package:tubes_pemmob/owner/profile_owner.dart';
import 'package:tubes_pemmob/owner/bahan_owner.dart';
import 'package:tubes_pemmob/owner/persetujuan_owner.dart';
import 'package:tubes_pemmob/owner/dashboard_owner.dart';
import 'package:tubes_pemmob/owner/laporan_owner.dart';

class OwnerHome extends StatefulWidget {
  const OwnerHome({super.key});

  @override
  State<OwnerHome> createState() => _OwnerHomeState();
}

class _OwnerHomeState extends State<OwnerHome> {
  static const Color primary = Color(0xFF143C2D);
  static const Color background = Color(0xFFF4F8F5);
  static const Color textColor = Color(0xFF17212D);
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

    // Tombol Back perangkat mengikuti perilaku normal Android.
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: _selectedIndex == 0
            ? _buildDashboard()
            : _selectedIndex == 3
                ? const BahanOwnerPage()
                : _buildOtherPage(),
      ),
      bottomNavigationBar: _buildBottomNavigation(),
    );
  }

  // ================= DASHBOARD OWNER =================

  // Isi beranda (data Firestore) ada di owner_dashboard.dart.
  Widget _buildDashboard() {
    return OwnerDashboardContent(
      header: _buildHeader(),
      onChangeTab: _changeTab,
    );
  }

  // ================= HEADER =================

  Widget _buildHeader() {
    return Container(
      margin: const EdgeInsets.fromLTRB(0, 10, 0, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.08),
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
            decoration: BoxDecoration(
              color: const Color(0xFFDCEBD5),
              borderRadius: BorderRadius.circular(18),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'SAVORA Owner',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFF78B77A),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      'Outlet Buka',
                      style: TextStyle(
                        color: primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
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
              backgroundColor: Color(0xFFDCE8DF),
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
          decoration: const BoxDecoration(
            color: Color(0xFFEAF0EC),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: primary, size: 25),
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
    // Halaman Persetujuan dikerjakan di branch feat-pengadaan.
    if (_selectedIndex == 1) {
      return const PersetujuanOwner();
    }

    // Laporan Keuangan (hanya baca). Header tetap ditampilkan seperti Beranda.
    if (_selectedIndex == 2) {
      return Column(
        children: [
          _buildHeader(),
          const Expanded(child: LaporanOwner()),
        ],
      );
    }

    return Column(
      children: [
        if (_selectedIndex != 3) _buildHeader(),

        Expanded(
          child: _selectedIndex == 3
              ? const BahanOwnerPage()
              : Center(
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
                ),
        ),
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