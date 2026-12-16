import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../services/menu_firestore_service.dart';

class MenuKasirPage extends StatefulWidget {
  final Widget header;

  const MenuKasirPage({super.key, required this.header});

  @override
  State<MenuKasirPage> createState() => _MenuKasirPageState();
}

class _MenuKasirPageState extends State<MenuKasirPage> {
  static const Color primary = Color(0xFF143C2D);
  static const Color green = Color(0xFF27804B);
  static const Color muted = Color(0xFF758078);
  static const Color red = Color(0xFFD98B80);
  static const Color redBackground = Color(0xFFFBEAE7);
  static const Color background = Color(0xFFF5FBFF);

  late final Stream<QuerySnapshot<Map<String, dynamic>>> _menuStream;

  @override
  void initState() {
    super.initState();
    _menuStream = MenuFirestoreService.watchMenus();
  }

  String _menuSearch = '';
  String _menuCategory = 'Semua';
  final Map<String, Map<String, dynamic>> _cartItems = {};
  final Map<String, int> _cartQuantities = {};
  bool _isPaying = false;

  int get _totalItems =>
      _cartQuantities.values.fold(0, (total, quantity) => total + quantity);

  int get _totalPrice {
    int total = 0;
    for (final entry in _cartItems.entries) {
      final price = (entry.value['price'] as num?)?.toInt() ?? 0;
      total += price * (_cartQuantities[entry.key] ?? 0);
    }
    return total;
  }

  String _formatRupiah(num value) {
    final digits = value.round().toString();
    final result = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      result.write(digits[i]);
      final remaining = digits.length - i - 1;
      if (remaining > 0 && remaining % 3 == 0) result.write('.');
    }
    return 'Rp${result.toString()}';
  }

  bool _isAvailable(Map<String, dynamic> menu) =>
      (menu['status'] ?? '').toString() == 'Tersedia';

  void _message(String message, {Color color = primary}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _addToCart(Map<String, dynamic> menu) {
    final name = (menu['name'] ?? '').toString();
    final price = menu['price'];
    if (name.isEmpty) return;
    if (!_isAvailable(menu)) {
      _message('Menu sedang habis.', color: red);
      return;
    }
    if (price is! num || price <= 0) {
      _message('Harga menu belum diatur.', color: red);
      return;
    }
    setState(() {
      _cartItems[name] = Map<String, dynamic>.from(menu);
      _cartQuantities[name] = (_cartQuantities[name] ?? 0) + 1;
    });
  }

  void _changeQuantity(String name, int change) {
    if (!_cartQuantities.containsKey(name)) return;
    setState(() {
      final next = (_cartQuantities[name] ?? 0) + change;
      if (next <= 0) {
        _cartQuantities.remove(name);
        _cartItems.remove(name);
      } else {
        _cartQuantities[name] = next;
      }
    });
  }

  void _removeCartItem(String name) {
    setState(() {
      _cartQuantities.remove(name);
      _cartItems.remove(name);
    });
  }


  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        widget.header,
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _menuStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _stateMessage(Icons.cloud_off_outlined,
                    'Gagal memuat menu', 'Periksa koneksi dan izin Firestore.\n${snapshot.error}');
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator(color: primary));
              }

              final allMenus = snapshot.data?.docs ?? [];
              final menus = allMenus.where((doc) {
                final data = doc.data();
                final name = (data['name'] ?? '').toString().toLowerCase();
                final category = (data['category'] ?? '').toString();
                return name.contains(_menuSearch.toLowerCase()) &&
                    (_menuCategory == 'Semua' || category == _menuCategory);
              }).toList();
              final available = allMenus.where((d) => _isAvailable(d.data())).length;

              return Stack(
                children: [
                  ListView(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 110),
                    children: [
                      Row(children: [
                        Expanded(child: _menuCountCard('Tersedia', available, green, Icons.check_circle_outline)),
                        const SizedBox(width: 10),
                        Expanded(child: _menuCountCard('Habis', allMenus.length - available, red, Icons.remove_circle_outline)),
                      ]),
                      const SizedBox(height: 18),
                      TextField(
                        onChanged: (value) => setState(() => _menuSearch = value),
                        decoration: InputDecoration(
                          hintText: 'Cari nama menu...',
                          prefixIcon: const Icon(Icons.search, color: muted),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: ['Semua', 'Minuman', 'Pastry'].map((category) {
                            final selected = _menuCategory == category;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(category),
                                selected: selected,
                                onSelected: (_) => setState(() => _menuCategory = category),
                                selectedColor: const Color(0xFFDCEBDD),
                                labelStyle: TextStyle(color: selected ? primary : muted, fontWeight: FontWeight.w700),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text('${menus.length} menu ditemukan', style: const TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 12),
                      if (menus.isEmpty)
                        _stateMessage(Icons.search_off, 'Menu tidak ditemukan', 'Coba gunakan kata kunci atau kategori lain.')
                      else
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: menus.length,
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            mainAxisExtent: 265,
                          ),
                          itemBuilder: (context, index) => _kasirMenuCard(menus[index].data()),
                        ),
                    ],
                  ),
                  if (_cartItems.isNotEmpty)
                    Positioned(left: 18, right: 18, bottom: 14, child: _buildCartBar()),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _menuCountCard(String title, int count, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15)),
      child: Row(children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 9),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 11, color: muted)),
          Text('$count', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: color)),
        ])),
      ]),
    );
  }

  Widget _kasirMenuCard(Map<String, dynamic> menu) {
    final name = (menu['name'] ?? 'Tanpa nama').toString();
    final category = (menu['category'] ?? '').toString();
    final image = (menu['image'] ?? '').toString();
    final price = menu['price'] is num ? (menu['price'] as num).toInt() : int.tryParse('${menu['price']}') ?? 0;
    final available = _isAvailable(menu);
    final quantity = _cartQuantities[name] ?? 0;

    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFFEAF0EA))),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          SizedBox(
            height: 115,
            width: double.infinity,
            child: image.isNotEmpty ? Image.asset(image, fit: BoxFit.cover, 
            errorBuilder: (context, error, stackTrace) => _imageFallback()) : _imageFallback(),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(color: available ? green : redBackground, borderRadius: BorderRadius.circular(20)),
              child: Text(available ? 'Tersedia' : 'Habis', style: TextStyle(color: available ? Colors.white : const Color(0xFF9D5148), fontSize: 9, fontWeight: FontWeight.w800)),
            ),
          ),
        ]),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: primary, fontSize: 13, fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text(category, style: const TextStyle(color: muted, fontSize: 10)),
              const Spacer(),
              Text(price > 0 ? _formatRupiah(price) : 'Harga belum diatur', style: const TextStyle(color: green, fontSize: 14, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 34,
                child: ElevatedButton(
                  onPressed: available && price > 0 ? () => _addToCart(menu) : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: const Color(0xFFE5E9E5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                    padding: EdgeInsets.zero,
                  ),
                  child: Text(!available ? 'Menu Habis' : quantity > 0 ? '+ Tambah ($quantity)' : '+ Tambah', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _imageFallback() => Container(
    color: const Color(0xFFEAF0EA),
    child: const Center(child: Icon(Icons.local_cafe_outlined, size: 40, color: muted)),
  );

  Widget _buildCartBar() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: primary,
        borderRadius: BorderRadius.circular(17),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Row(children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.shopping_bag_outlined, color: Colors.white),
        ),
        const SizedBox(width: 11),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$_totalItems item', style: const TextStyle(color: Colors.white70, fontSize: 11)),
          Text(_formatRupiah(_totalPrice), style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
        ])),
        ElevatedButton(
          onPressed: _isPaying ? null : _showCart,
          style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: primary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))),
          child: const Text('Checkout', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
        ),
      ]),
    );
  }

  // CHECKOUT
  Future<void> _showCart() async {
    if (_cartItems.isEmpty || _isPaying) return;
    String selectedPaymentMethod = 'qris';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
            decoration: const BoxDecoration(color: background, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
            child: SafeArea(
              top: false,
              child: Column(children: [
                const SizedBox(height: 12),
                Container(width: 42, height: 4, 
                decoration: BoxDecoration(color: Colors.black12, 
                borderRadius: BorderRadius.circular(10))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
                  child: Row(children: [
                    const Expanded(child: Text('Checkout', style: TextStyle(fontSize: 23, 
                    fontWeight: FontWeight.w900, color: primary))),
                    Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7), 
                    decoration: BoxDecoration(color: const Color(0xFFE6EFE6), 
                    borderRadius: BorderRadius.circular(20)), 
                    child: Text('$_totalItems item', style: const TextStyle(color: green, 
                    fontWeight: FontWeight.w800, fontSize: 12))),
                  ]),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                    children: [
                      const Text('Pesanan kamu', style: TextStyle(fontSize: 16, color: primary, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 12),
                      ..._cartItems.entries.map((entry) {
                        final name = entry.key;
                        final menu = entry.value;
                        final quantity = _cartQuantities[name] ?? 0;
                        final price = (menu['price'] as num?)?.toInt() ?? 0;
                        final image = (menu['image'] ?? '').toString();
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17)),
                          child: Row(children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(width: 66, height: 66, child: image.isNotEmpty ? Image.asset(image, fit: BoxFit.cover, 
                              errorBuilder: (context, error, stackTrace) => _imageFallback()) : _imageFallback()),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, color: primary)),
                              const SizedBox(height: 3),
                              Text((menu['category'] ?? '').toString(), style: const TextStyle(color: muted, fontSize: 11)),
                              const SizedBox(height: 5),
                              Text(_formatRupiah(price), style: const TextStyle(fontWeight: FontWeight.w900, color: primary)),
                            ])),
                            Row(mainAxisSize: MainAxisSize.min, children: [
                              _quantityButton(Icons.remove, () {
                                _changeQuantity(name, -1);
                                setSheetState(() {});
                              }, isAdd: false),
                              Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Text('$quantity', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14))),
                              _quantityButton(Icons.add, () {
                                _changeQuantity(name, 1);
                                setSheetState(() {});
                              }, isAdd: true),
                              const SizedBox(width: 7),
                              InkWell(
                                onTap: () {
                                  _removeCartItem(name);
                                  setSheetState(() {});
                                },
                                borderRadius: BorderRadius.circular(20),
                                child: const Padding(
                                  padding: EdgeInsets.all(5),
                                  child: Icon(Icons.delete_outline_rounded, color: Color(0xFFD98B80), size: 19),
                                ),
                              ),
                            ]),
                          ]),
                        );
                      }),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                        child: Column(children: [
                          _totalmaryRow('Subtotal', _formatRupiah(_totalPrice)),
                          const SizedBox(height: 12),
                          const Divider(height: 1),
                          const SizedBox(height: 12),
                          _totalmaryRow('Total bayar', _formatRupiah(_totalPrice), isTotal: true),
                        ]),
                      ),
                      const SizedBox(height: 20),
                      const Text('Metode pembayaran', style: TextStyle(fontSize: 16, color: primary, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 11),
                      Row(children: [
                        Expanded(child: _paymentMethodCard(
                          title: 'QRIS', subtitle: 'Pembayaran QR', icon: Icons.qr_code_2_rounded,
                          selected: selectedPaymentMethod == 'qris',
                          onTap: () => setSheetState(() => selectedPaymentMethod = 'qris'),
                        )),
                        const SizedBox(width: 11),
                        Expanded(child: _paymentMethodCard(
                          title: 'Tunai', subtitle: 'Bayar di kasir', icon: Icons.payments_outlined,
                          selected: selectedPaymentMethod == 'cash',
                          onTap: () => setSheetState(() => selectedPaymentMethod = 'cash'),
                        )),
                      ]),
                      const SizedBox(height: 15),
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: const [
                        Icon(Icons.lock_outline, size: 14, color: muted),
                        SizedBox(width: 6),
                        Text('Transaksi tercatat di sistem SAVORA', style: TextStyle(color: muted, fontSize: 11)),
                      ]),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                  decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x10000000), blurRadius: 12, offset: Offset(0, -3))]),
                  child: SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: _cartItems.isEmpty || _isPaying ? null : () {
                        final method = selectedPaymentMethod;
                        Navigator.pop(sheetContext);
                        if (method == 'qris') {
                          _showQrisSimulation();
                        } else {
                          _showPaymentConfirmation(paymentMethod: 'cash');
                        }
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                      child: Text('Lanjutkan Pembayaran • ${_formatRupiah(_totalPrice)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                    ),
                  ),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }

  Widget _quantityButton(IconData icon, VoidCallback onTap, {required bool isAdd}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30),
      child: Container(
        width: 29,
        height: 29,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: isAdd ? green : const Color(0xFFD8DFD8), width: 1.4)),
        child: Icon(icon, size: 17, color: isAdd ? green : muted),
      ),
    );
  }

  Widget _totalmaryRow(String label, String value, {bool isTotal = false}) {
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: TextStyle(color: isTotal ? primary : muted, fontSize: isTotal ? 15 : 13, fontWeight: isTotal ? FontWeight.w900 : FontWeight.w500)),
      Text(value, style: TextStyle(color: isTotal ? green : primary, fontSize: isTotal ? 20 : 14, fontWeight: FontWeight.w900)),
    ]);
  }

  Widget _paymentMethodCard({required String title, required String subtitle, required IconData icon, required bool selected, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFEDF5ED) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? green : const Color(0xFFE1E8E1), width: selected ? 2 : 1),
        ),
        child: Row(children: [
          Icon(icon, color: selected ? green : muted, size: 28),
          const SizedBox(width: 9),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: primary, fontWeight: FontWeight.w900, fontSize: 13)),
            const SizedBox(height: 3),
            Text(subtitle, style: const TextStyle(color: muted, fontSize: 10)),
          ])),
          Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? green : muted, size: 19),
        ]),
      ),
    );
  }

  // QRIS DEMO - tidak memproses pembayaran sungguhan.
  
void _showQrisSimulation() {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(sheetContext).size.height * 0.90,
        ),
        decoration: const BoxDecoration(
          color: Color(0xFFF5FBFF),
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(28),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),

              // HANDLE
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD9E3DA),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),

              // HEADER
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 12),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Pembayaran QRIS',
                        style: TextStyle(
                          color: primary,
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE5F1E3),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'QRIS',
                        style: TextStyle(
                          color: green,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ISI QRIS
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Pindai kode berikut untuk simulasi',
                        style: TextStyle(
                          color: muted,
                          fontSize: 12,
                        ),
                      ),

                      const SizedBox(height: 20),

                      // QR CODE
                      Container(
                        width: 200,
                        height: 200,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(
                            color: const Color(0xFFE5EAE5),
                          ),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const _QrisDemoPattern(),
                      ),

                      const SizedBox(height: 18),

                      // TOTAL PEMBAYARAN
                      Text(
                        _formatRupiah(_totalPrice),
                        style: const TextStyle(
                          color: primary,
                          fontSize: 27,
                          fontWeight: FontWeight.w900,
                        ),
                      ),

                      const SizedBox(height: 9),

                      // LABEL SIMULASI
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF4DD),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'SIMULASI • BUKAN QRIS AKTUAL',
                          style: TextStyle(
                            color: Color(0xFF946A19),
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),

                      const SizedBox(height: 14),

                      const Text(
                        'Tekan tombol di bawah untuk melanjutkan simulasi pembayaran.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: muted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // TOMBOL BAWAH
              Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x10000000),
                      blurRadius: 12,
                      offset: Offset(0, -3),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(sheetContext);

                          _showPaymentConfirmation(
                            paymentMethod: 'qris',
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        child: const Text(
                          'Saya Sudah Membayar',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 4),

                    TextButton(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                      },
                      child: const Text(
                        'Batalkan',
                        style: TextStyle(
                          color: muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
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
  
  // SWIPE TO PAY - SAVORA LIGHT THEME
  void _showPaymentConfirmation({required String paymentMethod}) {
    double progress = 0;
    bool completed = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: false,
      enableDrag: false,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final width = MediaQuery.of(context).size.width - 48;

          return Container(
            padding: const EdgeInsets.fromLTRB(24, 25, 24, 28),
            decoration: const BoxDecoration(
              color: Color(0xFFF5FBFF),
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(30),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD9E5DC),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 22),

                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: green.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.verified_user_outlined,
                      color: green,
                      size: 30,
                    ),
                  ),

                  const SizedBox(height: 14),

                  const Text(
                    'Konfirmasi Pembayaran',
                    style: TextStyle(
                      color: primary,
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                    ),
                  ),

                  const SizedBox(height: 7),

                  Text(
                    paymentMethod == 'qris'
                        ? 'Pembayaran melalui QRIS'
                        : 'Pembayaran tunai',
                    style: const TextStyle(
                      color: muted,
                      fontSize: 12,
                    ),
                  ),

                  const SizedBox(height: 13),

                  Text(
                    _formatRupiah(_totalPrice),
                    style: const TextStyle(
                      color: primary,
                      fontSize: 31,
                      fontWeight: FontWeight.w900,
                    ),
                  ),

                  const SizedBox(height: 24),

                  Container(
                    height: 70,
                    width: double.infinity,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE6F0E6),
                      borderRadius: BorderRadius.circular(40),
                      border: Border.all(
                        color: const Color(0xFFD3E5D3),
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Center(
                          child: Opacity(
                            opacity: progress > 0.45 ? 0 : 1,
                            child: const Text(
                              'GESER UNTUK MEMBAYAR',
                              style: TextStyle(
                                color: primary,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),

                        Align(
                          alignment: Alignment(
                            -1 + (progress * 2),
                            0,
                          ),
                          child: GestureDetector(
                            onHorizontalDragUpdate: completed
                                ? null
                                : (details) {
                                    setSheetState(() {
                                      progress = (progress +
                                              details.delta.dx /
                                                  (width - 64))
                                          .clamp(0.0, 1.0);
                                    });
                                  },
                            onHorizontalDragEnd: completed
                                ? null
                                : (_) {
                                    if (progress >= 0.82) {
                                      completed = true;
                                      setSheetState(() => progress = 1);

                                      Navigator.pop(sheetContext);

                                      _processPayment(
                                        paymentMethod: paymentMethod,
                                      );
                                    } else {
                                      setSheetState(() => progress = 0);
                                    }
                                  },
                            child: Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: const Color(0xFF4C8547),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: green.withValues(alpha: 0.25),
                                    blurRadius: 10,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.chevron_right_rounded,
                                color: Colors.white,
                                size: 36,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  const Text(
                    'Geser tombol hijau ke kanan sampai penuh',
                    style: TextStyle(
                      color: muted,
                      fontSize: 11,
                    ),
                  ),

                  const SizedBox(height: 12),

                  TextButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text(
                      'Batalkan',
                      style: TextStyle(
                        color: muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
  // SIMPAN PESANAN DAN PENDAPATAN DALAM SATU TRANSAKSI FIRESTORE.
  Future<void> _processPayment({required String paymentMethod}) async {
    if (_isPaying || _cartItems.isEmpty) return;
    final firestore = FirebaseFirestore.instance;
    final currentUser = FirebaseAuth.instance.currentUser;
    final orderRef = firestore.collection('orders').doc();
    final financialRef = firestore.collection('financial_transactions').doc();
    final now = Timestamp.now();
    final items = _cartItems.entries.map((entry) {
      final quantity = _cartQuantities[entry.key] ?? 0;
      final price = (entry.value['price'] as num?)?.toInt() ?? 0;
      return {'name': entry.key, 'quantity': quantity, 'price': price, 'subtotal': price * quantity};
    }).toList();
    final totalItems = _totalItems;
    final total = _totalPrice;
    setState(() => _isPaying = true);

    try {
      if (currentUser == null) {
        throw StateError('Akun kasir belum login. Silakan login kembali.');
      }

      // Ambil nama kasir dari profil users/{uid} yang sedang login.
      // UID disimpan agar sesuai Security Rules dan riwayat per kasir.
      final userSnapshot = await firestore
          .collection('users')
          .doc(currentUser.uid)
          .get();
      final profileName = userSnapshot.data()?['nama'];
      final displayName = currentUser.displayName?.trim() ?? '';
      final cashierName = profileName is String && profileName.trim().isNotEmpty
          ? profileName.trim()
          : displayName.isNotEmpty
              ? displayName
              : 'Kasir';

      await firestore.runTransaction((transaction) async {
        transaction.set(orderRef, {
          'orderId': orderRef.id,
          'items': items,
          'totalItems': totalItems,
          'totalAmount': total,
          'status': 'paid',
          'paymentMethod': paymentMethod,
          'cashierUid': currentUser.uid,
          'cashierName': cashierName,
          'date': now,
          'createdAt': FieldValue.serverTimestamp(),
        });
        transaction.set(financialRef, {
          'type': 'income',
          'amount': total,
          'category': 'Penjualan',
          'description': 'Penjualan Kasir - ${orderRef.id} (${paymentMethod.toUpperCase()})',
          'orderId': orderRef.id,
          'source': 'kasir',
          'paymentMethod': paymentMethod,
          'date': now,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });

      if (!mounted) return;
      setState(() {
        _cartItems.clear();
        _cartQuantities.clear();
        _isPaying = false;
      });
      _showPaymentSuccess(orderRef.id, total, totalItems, paymentMethod, items);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isPaying = false);
      _message('Pembayaran gagal: $e', color: red);
    }
  }

  // HALAMAN PEMBAYARAN BERHASIL + CONFETTI
  
  // PEMBAYARAN BERHASIL - SAVORA MEDIUM POPUP
 

void _showPaymentSuccess(
  String orderId,
  int total,
  int totalItems,
  String paymentMethod,
  List<Map<String, dynamic>> items,
) {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    builder: (dialogContext) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 24,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 370),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Stack(
            children: [
              // BACKGROUND DAN KONTEN POPUP
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
                decoration: const BoxDecoration(
                  color: Color(0xFFF5FBFF),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // ICON CHECKLIST
                      Container(
                        width: 76,
                        height: 76,
                        decoration: const BoxDecoration(
                          color: Color(0xFFE5F1E3),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_circle_rounded,
                          color: Color(0xFF4C8547),
                          size: 49,
                        ),
                      ),

                      const SizedBox(height: 17),

                      const Text(
                        'Pembayaran Berhasil!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: primary,
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                        ),
                      ),

                      const SizedBox(height: 6),

                      const Text(
                        'Transaksi kamu berhasil diproses.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: muted,
                          fontSize: 12,
                        ),
                      ),

                      const SizedBox(height: 17),

                      // TOTAL PEMBAYARAN
                      Text(
                        _formatRupiah(total),
                        style: const TextStyle(
                          color: Color(0xFF4C8547),
                          fontSize: 29,
                          fontWeight: FontWeight.w900,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE5F1E3),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${paymentMethod.toUpperCase()} • SAVORA',
                          style: const TextStyle(
                            color: Color(0xFF4C8547),
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // DETAIL TRANSAKSI
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: const Color(0xFFE6EEE6),
                          ),
                        ),
                        child: Column(
                          children: [
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Detail Transaksi',
                                style: TextStyle(
                                  color: primary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),

                            const SizedBox(height: 13),

                            _successRow(
                              'No. pesanan',
                              orderId,
                            ),

                            const SizedBox(height: 12),

                            _successRow(
                              'Metode pembayaran',
                              paymentMethod.toUpperCase(),
                            ),

                            const SizedBox(height: 12),

                            _successRow(
                              'Jumlah item',
                              '$totalItems item',
                            ),

                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Divider(
                                height: 1,
                                color: Color(0xFFEAF0EA),
                              ),
                            ),

                            _successRow(
                              'Status pembayaran',
                              'Berhasil',
                              valueColor: const Color(0xFF4C8547),
                            ),

                            const SizedBox(height: 12),

                            _successRow(
                              'Total dibayar',
                              _formatRupiah(total),
                              valueColor: const Color(0xFF4C8547),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // CETAK / SIMPAN STRUK
                      SizedBox(
                        width: double.infinity,
                        height: 47,
                        child: OutlinedButton.icon(
                          onPressed: () => _printReceipt(
                            orderId: orderId,
                            total: total,
                            totalItems: totalItems,
                            paymentMethod: paymentMethod,
                            items: items,
                          ),
                          icon: const Icon(Icons.receipt_long_rounded),
                          label: const Text('Cetak Struk'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: primary,
                            side: const BorderSide(color: Color(0xFFB8CDBB)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // TOMBOL SELESAI
                      SizedBox(
                        width: double.infinity,
                        height: 49,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF4C8547),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Selesai',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // CONFETTI DI ATAS POPUP
              const Positioned.fill(
                child: IgnorePointer(
                  child: _ConfettiEffect(),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}


  Future<void> _printReceipt({
    required String orderId,
    required int total,
    required int totalItems,
    required String paymentMethod,
    required List<Map<String, dynamic>> items,
  }) async {
    final doc = pw.Document();
    final now = DateTime.now();
    final dateText = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}  ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(80 * PdfPageFormat.mm, 300 * PdfPageFormat.mm, marginAll: 5 * PdfPageFormat.mm),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Center(child: pw.Text('SAVORA', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold))),
            pw.Center(child: pw.Text('STRUK PEMBAYARAN', style: const pw.TextStyle(fontSize: 9))),
            pw.SizedBox(height: 10),
            pw.Text('No: $orderId', style: const pw.TextStyle(fontSize: 8)),
            pw.Text('Tanggal: $dateText', style: const pw.TextStyle(fontSize: 8)),
            pw.Text('Pembayaran: ${paymentMethod.toUpperCase()}', style: const pw.TextStyle(fontSize: 8)),
            pw.Divider(),
            ...items.map((item) {
              final name = (item['name'] ?? '').toString();
              final qty = (item['quantity'] as num?)?.toInt() ?? 0;
              final price = (item['price'] as num?)?.toInt() ?? 0;
              final subtotal = (item['subtotal'] as num?)?.toInt() ?? price * qty;
              return pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 3),
                child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  pw.Text(name, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                  pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
                    pw.Text('$qty x Rp${price.toString()}', style: const pw.TextStyle(fontSize: 8)),
                    pw.Text('Rp${subtotal.toString()}', style: const pw.TextStyle(fontSize: 8)),
                  ]),
                ]),
              );
            }),
            pw.Divider(),
            pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
              pw.Text('Total item', style: const pw.TextStyle(fontSize: 9)),
              pw.Text('$totalItems', style: const pw.TextStyle(fontSize: 9)),
            ]),
            pw.SizedBox(height: 4),
            pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
              pw.Text('TOTAL', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
              pw.Text('Rp${total.toString()}', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
            ]),
            pw.SizedBox(height: 16),
            pw.Center(child: pw.Text('Terima kasih telah berbelanja!', style: const pw.TextStyle(fontSize: 8))),
            pw.Center(child: pw.Text('SAVORA • Have a lovely sip', style: const pw.TextStyle(fontSize: 7))),
          ],
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }

  Widget _successRow(String label, String value, {Color valueColor = primary}) {
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Expanded(child: Text(label, style: const TextStyle(color: muted, fontSize: 12))),
      const SizedBox(width: 10),
      Flexible(child: Text(value, textAlign: TextAlign.right, style: TextStyle(color: valueColor, fontSize: 12, fontWeight: FontWeight.w900))),
    ]);
  }

  Widget _stateMessage(IconData icon, String title, String subtitle) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Column(children: [
        Icon(icon, size: 38, color: muted),
        const SizedBox(height: 10),
        Text(title, style: const TextStyle(color: primary, fontWeight: FontWeight.w800)),
        const SizedBox(height: 5),
        Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 12)),
      ]),
    );
  }
}

// Pola visual bertanda DEMO, bukan QR pembayaran yang dapat dipindai.
class _QrisDemoPattern extends StatelessWidget {
  const _QrisDemoPattern();

 @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _DemoQrPainter(), 
    child: const Center(child: Icon(Icons.local_cafe_rounded, 
    color: Color(0xFF143C2D), size: 25)));
  }
}
class _DemoQrPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF173D2B)..style = PaintingStyle.fill;
    const cells = 21;
    final cell = size.width / cells;
    final random = math.Random(21);
    for (int y = 0; y < cells; y++) {
      for (int x = 0; x < cells; x++) {
        final inFinder = (x < 7 && y < 7) || (x >= cells - 7 && y < 7) || (x < 7 && y >= cells - 7);
        if (inFinder) {
          final localX = x < 7 ? x : x - (cells - 7);
          final localY = y < 7 ? y : y - (cells - 7);
          final edge = localX == 0 || localX == 6 || localY == 0 || localY == 6;
          final center = localX >= 2 && localX <= 4 && localY >= 2 && localY <= 4;
          if (edge || center) canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell * .88, cell * .88), paint);
        } else if (random.nextBool()) {
          canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell * .82, cell * .82), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// Confetti animasi tanpa package tambahan.
class _ConfettiEffect extends StatefulWidget {
  const _ConfettiEffect();

  @override
  State<_ConfettiEffect> createState() => _ConfettiEffectState();
}

class _ConfettiEffectState extends State<_ConfettiEffect> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 4))..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) => CustomPaint(painter: _ConfettiPainter(_controller.value), size: Size.infinite),
  );
}

class _ConfettiPainter extends CustomPainter {
  final double progress;
  _ConfettiPainter(this.progress);

 static const List<Color> colors = [
  Color(0xFFFFE082), // Kuning
  Color(0xFFFF8A80), // Merah muda
  Color(0xFF80DEEA), // Biru
  Color(0xFFE1BEE7), // Ungu
  Color(0xFFFFFFFF), // Putih
  Color(0xFFA5D6A7), // Hijau
];
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < 95; i++) {
      final random = math.Random(i * 17 + 4);
      final startX = random.nextDouble() * size.width;
      final drift = math.sin(progress * math.pi * 2 + i) * 24;
      final y = -20 + (progress * (size.height + 60) * (0.65 + random.nextDouble() * 0.6));
      final x = (startX + drift + math.sin(progress * 8 + i) * 12) % size.width;
      final w = 4 + random.nextDouble() * 5;
      final h = 7 + random.nextDouble() * 8;
      paint.color = colors[i % colors.length].withValues(alpha: (1 - progress * .25).clamp(0.0, 1.0).toDouble());
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(progress * 9 + i.toDouble());
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: w, height: h), const Radius.circular(1.5)), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) => oldDelegate.progress != progress;
}
