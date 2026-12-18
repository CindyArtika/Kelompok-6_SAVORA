import 'dart:io';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:tubes_pemmob/services/firestore_services.dart';

// BAHAN OWNER PAGE
class BahanOwnerPage extends StatefulWidget {
  const BahanOwnerPage({super.key});

  @override
  State<BahanOwnerPage> createState() => _BahanOwnerPageState();
}

// STATE BAHAN OWNER PAGE
class _BahanOwnerPageState extends State<BahanOwnerPage> {
  static const Color primary = Color(0xFF143C2D);
  static const Color background = Color(0xFFF3F8F4);
  static const Color textColor = Color(0xFF1D2933);
  static const Color muted = Color(0xFF89958E);
  static const Color line = Color(0xFFE5ECE7);
  static const Color warning = Color(0xFFD47A08);
  static const Color warningBg = Color(0xFFFFF0D8);
  static const Color safe = Color(0xFF27833D);
  static const Color safeBg = Color(0xFFE5F5E2);

  final FirestoreService _firestoreService = FirestoreService();
  final TextEditingController _searchController = TextEditingController();

  StreamSubscription? _bahanSubscription;

  final List<Map<String, dynamic>> _bahan = [];

  String _searchQuery = '';
  String _selectedFilter = 'Semua';
  String _selectedKategori = 'Semua';
  bool _sedangMemuat = true;

  // Menjalankan proses awal saat halaman pertama kali dibuat
  @override
  void initState() {
    super.initState();
    _dengarkanDataBahan();
  }

  // Mendengarkan perubahan data bahan dari Firestore
  void _dengarkanDataBahan() {
    _bahanSubscription = _firestoreService.streamBahan().listen(
      (snapshot) {
        if (!mounted) return;

        setState(() {
          _bahan
            ..clear()
            ..addAll(
              snapshot.docs.map((doc) {
                return {
                  ..._firestoreService.konversiDataBahan(doc.data()),
                  'id': doc.id,
                };
              }),
            );

          _sedangMemuat = false;
        });
      },
      onError: (error) {
        debugPrint('Gagal mengambil data bahan: $error');

        if (!mounted) return;

        setState(() {
          _sedangMemuat = false;
        });
      },
    );
  }

  // Melepaskan subscription dan controller agar tidak memakai memori setelah halaman ditutup
  @override
  void dispose() {
    _bahanSubscription?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // FORMAT ANGKA
  String _formatNumber(num value) {
    if (value % 1 == 0) {
      return value.toInt().toString();
    }

    return value.toStringAsFixed(1).replaceAll('.', ',');
  }

  // Mengubah angka menjadi format rupiah
  String _formatRupiah(num value) {
    final angka = value.round().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < angka.length; i++) {
      buffer.write(angka[i]);
      final sisa = angka.length - i - 1;
      if (sisa > 0 && sisa % 3 == 0) buffer.write('.');
    }
    return 'Rp${buffer.toString()}';
  }

  // LABEL HARGA BERDASARKAN SATUAN BAHAN
  String _labelHargaBahan(String? satuan) {
    switch ((satuan ?? '').trim().toLowerCase()) {
      case 'botol':
        return 'Harga per Botol';
      case 'pack':
        return 'Harga per Pack';
      case 'kg':
        return 'Harga per Kg';
      case 'pcs':
        return 'Harga per Pcs';
      case 'gram':
        return 'Harga per 250 Gram';
      case 'roll':
        return 'Harga per Roll';
      case 'box':
        return 'Harga per Box';
      case 'set':
        return 'Harga per Set';
      case 'kaleng':
        return 'Harga per Kaleng';
      case 'liter':
        return 'Harga per Liter';
      default:
        return 'Harga Satuan';
    }
  }

  // MENGHITUNG NILAI TOTAL STOK BERDASARKAN SATUAN
  double _hitungNilaiTotalStok(num harga, num stok, String? satuan) {
    if ((satuan ?? '').trim().toLowerCase() == 'gram') {
      return harga.toDouble() * stok.toDouble() / 250;
    }

    return harga.toDouble() * stok.toDouble();
  }

  // MENGAMBIL TANGGAL PEMBARUAN TERAKHIR DARI DATA BAHAN
  DateTime? _tanggalPembaruan(Map<String, dynamic> item) {
    final value = item['updatedAt'] ?? item['createdAt'];
    if (value == null) return null;
    if (value is DateTime) return value;
    try {
      return value.toDate() as DateTime;
    } catch (_) {
      return DateTime.tryParse(value.toString());
    }
  }

  // Mengubah waktu pembaruan menjadi teks tanggal dan jam
  String _formatTanggalPembaruan(Map<String, dynamic> item) {
    final tanggal = _tanggalPembaruan(item);
    if (tanggal == null) return 'Belum tersedia';
    final d = tanggal.day.toString().padLeft(2, '0');
    final m = tanggal.month.toString().padLeft(2, '0');
    final y = tanggal.year.toString();
    final jam = tanggal.hour.toString().padLeft(2, '0');
    final menit = tanggal.minute.toString().padLeft(2, '0');
    return '$d/$m/$y • $jam:$menit';
  }

  // NILAI STOK
  // Mengambil nilai angka dari field stok atau harga; jika kosong, hasilnya nol.
  double _nilaiStok(Map<String, dynamic> item, String key) {
    return (item[key] as num?)?.toDouble() ?? 0;
  }

  // STATUS STOK - KRISIS <= 50% DARI BATAS MINIMUM
  double _batasKritis(Map<String, dynamic> item) {
    final tersimpan = item['criticalThreshold'];
    if (tersimpan is num && tersimpan > 0) {
      return tersimpan.toDouble();
    }
    return _nilaiStok(item, 'minimum') * 0.5;
  }

  // Status stok krisis
  bool _stokKrisis(Map<String, dynamic> item) {
    return _nilaiStok(item, 'stok') <= _batasKritis(item);
  }

  // Status stok menipis
  bool _stokMenipis(Map<String, dynamic> item) {
    final stok = _nilaiStok(item, 'stok');
    final kritis = _batasKritis(item);
    final minimum = _nilaiStok(item, 'minimum');
    return stok > kritis && stok <= minimum;
  }

  // Status stok aman
  bool _stokAman(Map<String, dynamic> item) {
    return _nilaiStok(item, 'stok') > _nilaiStok(item, 'minimum');
  }

  // Data dasar untuk hitungan status mengikuti kategori yang dipilih.
  // Mengambil daftar bahan yang sesuai dengan kategori yang sedang dipilih.
  List<Map<String, dynamic>> get _bahanSesuaiKategori {
    if (_selectedKategori == 'Semua') return _bahan;

    return _bahan.where((item) {
      final kategoriItem = (item['kategoriUtama'] ?? item['kategori'] ?? '')
          .toString()
          .trim();
      return kategoriItem == _selectedKategori;
    }).toList();
  }

  // jumlah bahan dengan status krisi
  int get _jumlahKrisis => _bahanSesuaiKategori.where(_stokKrisis).length;

  // jumlah bahan dengan status menipis
  int get _jumlahMenipis => _bahanSesuaiKategori.where(_stokMenipis).length;

  // jumlah bahan dengan status aman
  int get _jumlahAman => _bahanSesuaiKategori.where(_stokAman).length;

  // Daftar kategori bahan yang tersedia, diambil dari data bahan yang ada.
  List<String> get _daftarKategori {
    final kategori =
        _bahan
            .map(
              (item) => (item['kategoriUtama'] ?? item['kategori'] ?? '')
                  .toString()
                  .trim(),
            )
            .where((value) => value.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    return ['Semua', ...kategori];
  }

  // MENGHITUNG PERSENTASE STOK TERHADAP BATAS MINIMUM
  double _persentaseStok(Map<String, dynamic> item) {
    final stok = _nilaiStok(item, 'stok');
    final minimum = _nilaiStok(item, 'minimum');

    if (minimum <= 0) return 0;

    return (stok / minimum) * 100;
  }

  // BAHAN PERLU PERHATIAN - URUTAN PRIORITAS
  List<Map<String, dynamic>> get _bahanPerluPerhatian {
    final hasil = _bahan.where(
      (item) => _stokKrisis(item) || _stokMenipis(item),
    ).toList();

    hasil.sort((a, b) {
      // KRISIS SELALU DIDAHULUKAN
      final statusA = _stokKrisis(a) ? 0 : 1;
      final statusB = _stokKrisis(b) ? 0 : 1;

      if (statusA != statusB) {
        return statusA.compareTo(statusB);
      }

      // URUTKAN DARI PERSENTASE STOK TERENDAH
      return _persentaseStok(a).compareTo(_persentaseStok(b));
    });

    return hasil;
  }

  // PENCARIAN DAN FILTER
  List<Map<String, dynamic>> get _filteredBahan {
    final query = _searchQuery.trim().toLowerCase();

    return _bahanSesuaiKategori.where((item) {
      final nama = (item['nama'] ?? item['name'] ?? '')
          .toString()
          .toLowerCase();
      final kategori = (item['kategori'] ?? item['category'] ?? '')
          .toString()
          .toLowerCase();
      final kategoriUtama = (item['kategoriUtama'] ?? '')
          .toString()
          .toLowerCase();

      final cocokSearch =
          query.isEmpty ||
          nama.contains(query) ||
          kategori.contains(query) ||
          kategoriUtama.contains(query);

      final cocokFilter =
          _selectedFilter == 'Semua' ||
          (_selectedFilter == 'Krisis' && _stokKrisis(item)) ||
          (_selectedFilter == 'Menipis' && _stokMenipis(item)) ||
          (_selectedFilter == 'Aman' && _stokAman(item));

      return cocokSearch && cocokFilter;
    }).toList();
  }

  // Mengubah status filter yang dipilih
  void _selectFilter(String filter) {
    setState(() {
      _selectedFilter = filter;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
          children: [
            _buildHero(),

            const SizedBox(height: 8),

            _buildSummary(),

            const SizedBox(height: 18),

            if (!_sedangMemuat && _bahanPerluPerhatian.isNotEmpty)
              _buildAttentionSection(),

            const SizedBox(height: 12),

            _buildListHeading(),

            const SizedBox(height: 11),

            _buildSearch(),

            const SizedBox(height: 10),

            _buildFilters(),

            const SizedBox(height: 13),

            if (_sedangMemuat)
              const Padding(
                padding: EdgeInsets.all(30),
                child: Center(child: CircularProgressIndicator(color: primary)),
              )
            else if (_filteredBahan.isEmpty)
              _buildEmptyState()
            else
              ..._filteredBahan.map((item) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 13),
                  child: _buildBahanCard(item),
                );
              }),
          ],
        ),
      ),
    );
  }

  // HEADER BAHAN
  // Judul dan gambar di page bahan
  Widget _buildHero() {
    return SizedBox(
      height: 145,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -18,
            top: -15,
            bottom: -5,
            width: 205,
            child: ShaderMask(
              shaderCallback: (bounds) {
                return const RadialGradient(
                  center: Alignment(0.45, 0.45),
                  radius: 0.85,
                  colors: [Colors.black, Colors.black, Colors.transparent],
                  stops: [0.0, 0.58, 1.0],
                ).createShader(bounds);
              },
              blendMode: BlendMode.dstIn,
              child: Image.asset(
                'assets/images/bahan/header_bahan.png',
                fit: BoxFit.contain,
                alignment: Alignment.centerRight,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),

          Positioned(
            left: 0,
            top: 5,
            right: 115,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Bahan',
                  style: TextStyle(
                    color: primary,
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1,
                  ),
                ),

                const SizedBox(height: 5),

                const Text(
                  'Pantau persediaan bahan baku SAVORA\n'
                  'dengan mudah dan terstruktur.',
                  style: TextStyle(
                    color: Color(0xFF58645D),
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),

                const SizedBox(height: 9),

                Container(
                  width: 62,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFF83C45E),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // RINGKASAN STOK
  Widget _buildSummary() {
    return Row(
      children: [
        Expanded(
          child: _summaryCard(
            icon: Icons.inventory_2_outlined,
            title: 'Total Bahan',
            value: '${_bahan.length}',
            iconColor: primary,
            iconBg: const Color(0xFFD9F3D4),
            cardBg: const Color(0xFFF8FCF8),
          ),
        ),

        const SizedBox(width: 9),

        Expanded(
          child: _summaryCard(
            icon: Icons.error_outline_rounded,
            title: 'Stok Krisis',
            value: '$_jumlahKrisis',
            iconColor: Colors.red,
            iconBg: const Color(0xFFFDE8E7),
            cardBg: const Color(0xFFFFF7F6),
          ),
        ),

        const SizedBox(width: 9),

        Expanded(
          child: _summaryCard(
            icon: Icons.warning_amber_rounded,
            title: 'Stok Menipis',
            value: '$_jumlahMenipis',
            iconColor: warning,
            iconBg: const Color(0xFFFFE7C5),
            cardBg: const Color(0xFFFFF9F1),
          ),
        ),

        const SizedBox(width: 9),

        Expanded(
          child: _summaryCard(
            icon: Icons.verified_user_outlined,
            title: 'Stok Aman',
            value: '$_jumlahAman',
            iconColor: primary,
            iconBg: const Color(0xFFD9F3D4),
            cardBg: const Color(0xFFF8FCF8),
          ),
        ),
      ],
    );
  }

  // Membangun satu kartu ringkasan yang berisi ikon, judul, dan nilai
  Widget _summaryCard({
    required IconData icon,
    required String title,
    required String value,
    required Color iconColor,
    required Color iconBg,
    required Color cardBg,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 104),
      padding: const EdgeInsets.fromLTRB(11, 10, 8, 9),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.07),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            child: Icon(icon, color: iconColor, size: 21),
          ),

          const SizedBox(height: 6),

          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              title,
              maxLines: 1,
              style: const TextStyle(
                color: Color(0xFF58645D),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          const SizedBox(height: 3),

          Text(
            value,
            style: const TextStyle(
              color: textColor,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  // BAHAN PERLU PERHATIAN
  Widget _buildAttentionSection() {
    final semua = _bahanPerluPerhatian;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF5),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFF4E5CC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFE7C5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.notifications_active_outlined,
                  color: warning,
                  size: 19,
                ),
              ),
              const SizedBox(width: 9),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bahan Perlu Perhatian',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Prioritas bahan dengan stok krisis dan menipis',
                      style: TextStyle(color: muted, fontSize: 10),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE7C5),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${semua.length}',
                  style: const TextStyle(
                    color: warning,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...semua
              .take(3)
              .map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _buildAttentionCard(item),
                ),
              ),
          if (semua.length > 3)
            Center(
              child: TextButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => _SemuaBahanPerhatianPage(
                        bahan: semua,
                        itemBuilder: _buildBahanCard,
                      ),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.arrow_forward_rounded,
                  color: primary,
                  size: 17,
                ),
                label: Text(
                  'Lihat Semua (${semua.length})',
                  style: const TextStyle(
                    color: primary,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // JUDUL DAFTAR BAHAN
  Widget _buildListHeading() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'Daftar Bahan',
          style: TextStyle(
            color: textColor,
            fontSize: 21,
            fontWeight: FontWeight.w900,
          ),
        ),

        Text(
          '${_bahan.length} bahan',
          style: const TextStyle(
            color: muted,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  // SEARCH BAR
  Widget _buildSearch() {
    return TextField(
      controller: _searchController,
      onChanged: (value) {
        setState(() {
          _searchQuery = value;
        });
      },
      decoration: InputDecoration(
        isDense: true,
        constraints: const BoxConstraints(minHeight: 42),
        hintText: 'Cari nama atau kategori bahan...',
        hintStyle: const TextStyle(color: Color(0xFF8B9690), fontSize: 12),
        prefixIcon: const Icon(Icons.search_rounded, color: primary, size: 20),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 40,
          minHeight: 40,
        ),
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_searchQuery.isNotEmpty)
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
                icon: const Icon(Icons.close_rounded, color: muted, size: 18),
              ),
            Container(width: 1, height: 25, color: line),
            PopupMenuButton<String>(
              tooltip: 'Filter kategori',
              onSelected: (value) {
                setState(() => _selectedKategori = value);
              },
              icon: const Icon(
                Icons.filter_list_rounded,
                color: primary,
                size: 21,
              ),
              itemBuilder: (context) => _daftarKategori
                  .map(
                    (kategori) => PopupMenuItem<String>(
                      value: kategori,
                      child: Row(
                        children: [
                          if (_selectedKategori == kategori)
                            const Icon(
                              Icons.check_rounded,
                              color: primary,
                              size: 17,
                            )
                          else
                            const SizedBox(width: 17),
                          const SizedBox(width: 8),
                          Text(kategori),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: const BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: const BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: const BorderSide(color: primary, width: 1.2),
        ),
      ),
    );
  }

  // FILTER STOK BAHAN
  Widget _buildFilters() {
    final filters = [
      ('Semua', _bahanSesuaiKategori.length),
      ('Krisis', _jumlahKrisis),
      ('Menipis', _jumlahMenipis),
      ('Aman', _jumlahAman),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((entry) {
          final selected = _selectedFilter == entry.$1;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text('${entry.$1} (${entry.$2})'),
              selected: selected,
              onSelected: (_) {
                _selectFilter(entry.$1);
              },
              selectedColor: primary,
              backgroundColor: Colors.white,
              labelStyle: TextStyle(
                color: selected ? Colors.white : const Color(0xFF58645D),
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
              side: BorderSide(
                color: selected ? primary : const Color(0xFFDDE6DF),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              showCheckmark: false,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            ),
          );
        }).toList(),
      ),
    );
  }

  // KARTU RINGKAS BAHAN PERLU PERHATIAN
  Widget _buildAttentionCard(Map<String, dynamic> item) {
    final stok = _nilaiStok(item, 'stok');
    final minimum = _nilaiStok(item, 'minimum');
    final krisis = _stokKrisis(item);
    final menipis = _stokMenipis(item);
    final warna = krisis ? Colors.red : warning;
    final satuan = item['satuan']?.toString() ?? '';
    final imagePath = item['gambar']?.toString() ?? '';
    final target = minimum * 2;
    final progress = target <= 0 ? 0.0 : (stok / target).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: line),
      ),
      child: Column(
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 58,
                  height: 58,
                  child: imagePath.isEmpty
                      ? _imageFallback()
                      : imagePath.startsWith('assets/')
                      ? Image.asset(
                          imagePath,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _imageFallback(),
                        )
                      : Image.file(
                          File(imagePath),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _imageFallback(),
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['nama']?.toString() ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: textColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Stok: ${_formatNumber(stok)} $satuan',
                      style: TextStyle(
                        color: warna,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: krisis ? const Color(0xFFFDE8E7) : warningBg,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            krisis
                                ? 'Stok krisis'
                                : menipis
                                ? 'Stok menipis'
                                : 'Stok aman',
                            style: TextStyle(
                              color: warna,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            'Minimum: ${_formatNumber(minimum)} $satuan',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: muted, fontSize: 9),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: const Color(0xFFE9ECE9),
              valueColor: AlwaysStoppedAnimation<Color>(warna),
            ),
          ),
        ],
      ),
    );
  }

  // CARD BAHAN OWNER
  // Membangun kartu bahan yang menampilkan informasi stok, status, dan gambar bahan.
  Widget _buildBahanCard(Map<String, dynamic> item) {
    final stok = _nilaiStok(item, 'stok');
    final minimum = _nilaiStok(item, 'minimum');

    final krisis = _stokKrisis(item);
    final menipis = _stokMenipis(item);

    final statusText = krisis
        ? 'Stok krisis'
        : menipis
        ? 'Stok menipis'
        : 'Stok aman';

    final statusColor = krisis
        ? Colors.red
        : menipis
        ? warning
        : safe;

    final statusBg = krisis
        ? const Color(0xFFFDE8E7)
        : menipis
        ? warningBg
        : safeBg;

    // TARGET STOK AMAN = 2 KALI BATAS MINIMUM
    final targetStokAman = minimum * 2;

    final ratio = targetStokAman <= 0 ? 0.0 : stok / targetStokAman;

    final barValue = ratio.clamp(0.0, 1.0);
    final percentText = '${(barValue * 100).round()}%';

    final satuan = item['satuan']?.toString() ?? '';
    final imagePath = item['gambar']?.toString() ?? '';
    final harga = _nilaiStok(item, 'harga');

    final nilaiTotalStok = _hitungNilaiTotalStok(harga, stok, satuan);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF0F3F0)),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 68,
                  height: 68,
                  child: imagePath.isEmpty
                      ? _imageFallback()
                      : imagePath.startsWith('assets/')
                      ? Image.asset(
                          imagePath,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _imageFallback(),
                        )
                      : Image.file(
                          File(imagePath),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _imageFallback(),
                        ),
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['nama']?.toString() ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: textColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),

                    const SizedBox(height: 2),

                    Text(
                      item['kategori']?.toString() ?? '',
                      style: const TextStyle(color: muted, fontSize: 10),
                    ),

                    const SizedBox(height: 7),

                    Row(
                      children: [
                        Expanded(
                          child: RichText(
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            text: TextSpan(
                              style: const TextStyle(
                                color: textColor,
                                fontSize: 11,
                              ),
                              children: [
                                const TextSpan(text: 'Stok: '),
                                TextSpan(
                                  text: '${_formatNumber(stok)} $satuan',
                                  style: TextStyle(
                                    color: statusColor,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(width: 5),

                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                krisis
                                    ? Icons.error_outline_rounded
                                    : menipis
                                    ? Icons.warning_amber_rounded
                                    : Icons.check_rounded,
                                size: 10,
                                color: statusColor,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                statusText,
                                style: TextStyle(
                                  color: statusColor,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Minimum: ${_formatNumber(minimum)} $satuan',
              style: const TextStyle(
                color: muted,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),

          const SizedBox(height: 9),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF6F9F6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _detailInfo(
                        _labelHargaBahan(satuan),
                        _formatRupiah(harga),
                        Icons.sell_outlined,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _detailInfo(
                        'Nilai stok',
                        _formatRupiah(nilaiTotalStok),
                        Icons.account_balance_wallet_outlined,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    const Icon(Icons.update_rounded, size: 12, color: muted),
                    const SizedBox(width: 5),
                    const Text(
                      'Diperbarui: ',
                      style: TextStyle(color: muted, fontSize: 9),
                    ),
                    Expanded(
                      child: Text(
                        _formatTanggalPembaruan(item),
                        style: const TextStyle(
                          color: Color(0xFF58645D),
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 9),

          // PROGRESS BAR STOK
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                    value: barValue,
                    minHeight: 8,
                    backgroundColor: const Color(0xFFE9ECE9),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      krisis
                          ? Colors.red
                          : menipis
                          ? const Color(0xFFE98B12)
                          : const Color(0xFF42B51D),
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 8),

              Text(
                percentText,
                style: const TextStyle(
                  color: Color(0xFF53615A),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Membangun baris informasi detail dengan ikon, label, dan nilai.
  Widget _detailInfo(String label, String value, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 13, color: primary),
        const SizedBox(width: 5),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: muted, fontSize: 8),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: textColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // GAMBAR PENGGANTI
  Widget _imageFallback() {
    return Container(
      color: const Color(0xFFEAF2EC),
      child: const Icon(Icons.inventory_2_outlined, color: primary, size: 34),
    );
  }

  // EMPTY STATE ( g ad abahan yg cocok)
  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: line),
      ),
      child: const Column(
        children: [
          Icon(Icons.inventory_2_outlined, color: Color(0xFFB7C5BA), size: 48),

          SizedBox(height: 12),

          Text(
            'Bahan tidak ditemukan',
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),

          SizedBox(height: 5),

          Text(
            'Coba ubah kata kunci atau filter pencarian.',
            textAlign: TextAlign.center,
            style: TextStyle(color: muted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

// Halaman untuk menampilkan semua bahan yang perlu perhatian, dengan opsi filter kategori.
class _SemuaBahanPerhatianPage extends StatefulWidget {
  const _SemuaBahanPerhatianPage({
    required this.bahan,
    required this.itemBuilder,
  });

  final List<Map<String, dynamic>> bahan;
  final Widget Function(Map<String, dynamic>) itemBuilder;

  @override
  State<_SemuaBahanPerhatianPage> createState() =>
      _SemuaBahanPerhatianPageState();
}

class _SemuaBahanPerhatianPageState extends State<_SemuaBahanPerhatianPage> {
  static const Color primary = Color(0xFF143C2D);
  static const Color background = Color(0xFFF3F8F4);
  static const Color muted = Color(0xFF89958E);
  static const Color line = Color(0xFFE5ECE7);

  String _selectedCategory = 'Semua';
  
  // Mengambil kategori yang tersedia untuk filter pada halaman daftar perhatian.
  List<String> get _categories {
    final categories =
        widget.bahan
            .map(
              (item) => (item['kategoriUtama'] ?? item['kategori'] ?? '')
                  .toString()
                  .trim(),
            )
            .where((category) => category.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    return ['Semua', ...categories];
  }

  List<Map<String, dynamic>> get _filteredBahan {
    if (_selectedCategory == 'Semua') return widget.bahan;
    return widget.bahan.where((item) {
      final category = (item['kategoriUtama'] ?? item['kategori'] ?? '')
          .toString()
          .trim();
      return category == _selectedCategory;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredBahan;

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        foregroundColor: primary,
        elevation: 0,
        title: const Text(
          'Bahan Perlu Perhatian',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: line),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedCategory,
                  isExpanded: true,
                  icon: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: primary,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  hint: const Text('Pilih kategori'),
                  items: _categories
                      .map(
                        (category) => DropdownMenuItem<String>(
                          value: category,
                          child: Text(
                            category == 'Semua' ? 'Semua Kategori' : category,
                            style: const TextStyle(
                              color: primary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _selectedCategory = value);
                  },
                ),
              ),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Icon(
                            Icons.inventory_2_outlined,
                            size: 42,
                            color: muted,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'Tidak ada bahan perlu perhatian\nuntuk kategori ini.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: muted, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) =>
                        widget.itemBuilder(filtered[index]),
                  ),
          ),
        ],
      ),
    );
  }
}
