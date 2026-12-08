
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:tubes_pemmob/services/menu_firestore_service.dart';
import 'package:flutter/services.dart';

class ResepAdmin extends StatefulWidget {
  const ResepAdmin({super.key});

  @override
  State<ResepAdmin> createState() => _ResepAdminState();
}

class _ResepAdminState extends State<ResepAdmin> {
  static const Color primary = Color(0xFF143C2D);
  static const Color lightGreen = Color(0xFFE1F0DE);
  static const Color textColor = Color(0xFF1F2D2D);
  static const Color muted = Color(0xFF758078);

  final TextEditingController _searchController =
      TextEditingController();

  String _selectedCategory = 'Semua';
  bool _isInitializing = true;
  String? _firestoreError;

  final List<String> _categories = [
    'Semua',
    'Kopi',
    'Teh',
    'Non-Kopi',
    'Jus',
    'Pastry',
  ];

  // Data resep lama digunakan untuk migrasi awal.
  // Harga dan informasi resep tetap dipertahankan.

  @override
  void initState() {
    super.initState();
    _initializeFirestore();
  }

  Future<void> _initializeFirestore() async {
    try {
      await MenuFirestoreService.initializeMenus();

      if (!mounted) return;

      setState(() {
        _isInitializing = false;
        _firestoreError = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isInitializing = false;
        _firestoreError = e.toString();
      });
    }
  }

  List<Map<String, dynamic>> _convertDocuments(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    return docs.map((doc) {
      final data = doc.data();

      final price = data['price'];
      final ingredients = data['ingredients'];
      final steps = data['steps'];

      return <String, dynamic>{
        ...data,
        'id': doc.id,
        'name': data['name'] ?? '',
        'category': data['category'] == 'Pastry'
            ? 'Pastry'
            : _displayCategory(
                (data['subcategory'] ?? '').toString(),
              ),
        'price': price is num ? price.toInt() : 0,
        'description': data['description'] ?? '',
        'ingredients': ingredients is List ? ingredients : <String>[],
        'steps': steps is List ? steps : <String>[],
        'available': data['status'] == 'Tersedia',
        'imageUrl': data['imageUrl'] ?? '',
        'assetPath': data['image'] ?? '',
      };
    }).toList();
  }

  String _displayCategory(String subcategory) {
    switch (subcategory) {
      case 'Coffee':
        return 'Kopi';
      case 'Tea':
        return 'Teh';
      case 'Non-Coffee':
        return 'Non-Kopi';
      case 'Fruit-Based':
        return 'Jus';
      default:
        return 'Non-Kopi';
    }
  }

  List<Map<String, dynamic>> _filterDrinks(
    List<Map<String, dynamic>> drinks,
  ) {
    final keyword = _searchController.text.toLowerCase().trim();

    return drinks.where((drink) {
      final categoryMatches = _selectedCategory == 'Semua' ||
          drink['category'] == _selectedCategory;

      final nameMatches = drink['name']
          .toString()
          .toLowerCase()
          .contains(keyword);

      return categoryMatches && nameMatches;
    }).toList();
  }

  String _rupiah(int price) {
    final value = price.toString();
    final buffer = StringBuffer();

    for (int i = 0; i < value.length; i++) {
      if (i > 0 && (value.length - i) % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(value[i]);
    }

    return 'Rp$buffer';
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
  
Future<void> _showDrinkForm({
  Map<String, dynamic>? drink,
}) async {
  final nameController = TextEditingController(
    text: drink?['name'] ?? '',
  );

  final priceController = TextEditingController(
    text: drink == null ? '' : drink['price'].toString(),
  );

  final descriptionController = TextEditingController(
    text: drink?['description'] ?? '',
  );

  final imageController = TextEditingController(
    text: drink?['imageUrl'] ?? '',
  );

  String formatNumbered(List items) {
    return items
        .asMap()
        .entries
        .map((entry) => '${entry.key + 1}. ${entry.value}')
        .join('\n');
  }

  List<String> parseNumbered(String value) {
    return value
        .split('\n')
        .map(
          (item) => item
              .trim()
              .replaceFirst(RegExp(r'^\d+\.\s*'), '')
              .trim(),
        )
        .where((item) => item.isNotEmpty)
        .toList();
  }

  final ingredientsController = TextEditingController(
    text: formatNumbered(
      drink?['ingredients'] as List? ?? [],
    ),
  );

  final stepsController = TextEditingController(
    text: formatNumbered(
      drink?['steps'] as List? ?? [],
    ),
  );

  String category = drink?['category'] ?? 'Kopi';
  bool available = drink?['available'] ?? true;

  InputDecoration fieldDecoration(
    String hint, {
    IconData? icon,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: icon == null ? null : Icon(icon, color: muted),
      filled: true,
      fillColor: const Color(0xFFF5F8F5),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(
          color: Color(0xFFE8EEE9),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(
          color: primary,
          width: 1.5,
        ),
      ),
    );
  }

  Widget sectionTitle(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: primary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12,
              color: muted,
            ),
          ),
        ],
      ),
    );
  }

  Widget fieldLabel(String label, {bool required = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
          if (required)
            const Text(
              ' *',
              style: TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
        ],
      ),
    );
  }

  Widget numberedField(
    TextEditingController controller, {
    required String hint,
    required int minLines,
    required int maxLines,
    required IconData icon,
  }) {
    return TextField(
      controller: controller,
      minLines: minLines,
      maxLines: maxLines,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
      inputFormatters: [
        TextInputFormatter.withFunction((oldValue, newValue) {
          if (newValue.text.length > oldValue.text.length &&
              newValue.text.endsWith('\n') &&
              !oldValue.text.endsWith('\n')) {
            final number =
                '\n'.allMatches(newValue.text).length + 1;

            final newText = '${newValue.text}$number. ';

            return TextEditingValue(
              text: newText,
              selection: TextSelection.collapsed(
                offset: newText.length,
              ),
            );
          }

          return newValue;
        }),
      ],
      decoration: fieldDecoration(
        hint,
        icon: icon,
      ),
    );
  }

  try {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.88,
              minChildSize: 0.55,
              maxChildSize: 0.96,
              builder: (context, scrollController) {
                return Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                  child: Column(
                    children: [
                      // HANDLE
                      Padding(
                        padding: const EdgeInsets.only(
                          top: 12,
                          bottom: 10,
                        ),
                        child: Container(
                          width: 42,
                          height: 5,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),

                      // HEADER
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          22, 4, 18, 15,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 45,
                              height: 45,
                              decoration: BoxDecoration(
                                color: lightGreen,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.menu_book_rounded,
                                color: primary,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    drink == null
                                        ? 'Tambah Resep Menu'
                                        : 'Edit Resep Menu',
                                    style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                      color: primary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  const Text(
                                    'Lengkapi informasi menu SAVORA',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () =>
                                  Navigator.pop(sheetContext),
                              icon: const Icon(Icons.close_rounded),
                              color: muted,
                            ),
                          ],
                        ),
                      ),

                      const Divider(height: 1),

                      // FORM CONTENT
                      Expanded(
                        child: SingleChildScrollView(
                          controller: scrollController,
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(
                            20, 20, 20, 25,
                          ),
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              sectionTitle(
                                'Informasi Menu',
                                'Masukkan identitas dan harga menu',
                              ),

                              fieldLabel('Nama menu', required: true),
                              TextField(
                                controller: nameController,
                                decoration: fieldDecoration(
                                  'Contoh: Caramel Latte',
                                  icon: Icons.local_cafe_outlined,
                                ),
                              ),

                              const SizedBox(height: 16),

                              fieldLabel('Kategori'),
                              DropdownButtonFormField<String>(
                                initialValue: category,
                                isExpanded: true,
                                decoration: fieldDecoration(
                                  'Pilih kategori',
                                ),
                                items: const [
                                  'Kopi',
                                  'Teh',
                                  'Non-Kopi',
                                  'Jus',
                                  'Pastry',
                                ].map((item) {
                                  return DropdownMenuItem(
                                    value: item,
                                    child: Text(item),
                                  );
                                }).toList(),
                                onChanged: (value) {
                                  if (value != null) {
                                    setSheetState(() {
                                      category = value;
                                    });
                                  }
                                },
                              ),

                              const SizedBox(height: 16),

                              fieldLabel('Harga (Rp)', required: true),
                              TextField(
                                controller: priceController,
                                keyboardType: TextInputType.number,
                                decoration: fieldDecoration(
                                  'Contoh: 15000',
                                  icon: Icons.payments_outlined,
                                ),
                              ),

                              const SizedBox(height: 16),

                              fieldLabel('URL gambar (opsional)'),
                              TextField(
                                controller: imageController,
                                keyboardType: TextInputType.url,
                                decoration: fieldDecoration(
                                  'Masukkan URL gambar',
                                  icon: Icons.image_outlined,
                                ),
                              ),

                              const SizedBox(height: 16),

                              fieldLabel('Deskripsi'),
                              TextField(
                                controller: descriptionController,
                                minLines: 3,
                                maxLines: 5,
                                decoration: fieldDecoration(
                                  'Ceritakan karakteristik menu...',
                                  icon: Icons.description_outlined,
                                ),
                              ),

                              const SizedBox(height: 26),
                              const Divider(),
                              const SizedBox(height: 18),

                              sectionTitle(
                                'Bahan-bahan',
                                'Tekan Enter untuk menambahkan nomor berikutnya',
                              ),

                              numberedField(
                                ingredientsController,
                                hint: '1. Espresso 30 ml',
                                minLines: 4,
                                maxLines: 9,
                                icon: Icons.restaurant_outlined,
                              ),

                              const SizedBox(height: 10),

                              const Row(
                                children: [
                                  Icon(
                                    Icons.lightbulb_outline,
                                    color: Color(0xFF6B956C),
                                    size: 16,
                                  ),
                                  SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'Setiap bahan ditulis pada baris baru.',
                                      style: TextStyle(
                                        color: muted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 26),
                              const Divider(),
                              const SizedBox(height: 18),

                              sectionTitle(
                                'Langkah Pembuatan',
                                'Tuliskan urutan proses pembuatan menu',
                              ),

                              numberedField(
                                stepsController,
                                hint: '1. Siapkan gelas saji',
                                minLines: 4,
                                maxLines: 10,
                                icon: Icons.format_list_numbered,
                              ),

                              const SizedBox(height: 24),

                              // STATUS
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF5F8F5),
                                  borderRadius:
                                      BorderRadius.circular(15),
                                ),
                                child: SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  activeThumbColor: primary,
                                  title: const Text(
                                    'Tersedia untuk dipesan',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  subtitle: const Text(
                                    'Pengaturan status mengikuti data stok menu',
                                    style: TextStyle(fontSize: 10),
                                  ),
                                  value: available,
                                  onChanged: (value) {
                                    setSheetState(() {
                                      available = value;
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // FOOTER
                      Container(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          12,
                          20,
                          MediaQuery.of(context).viewInsets.bottom > 0
                              ? 12
                              : 20,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 12,
                              offset: const Offset(0, -3),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () =>
                                    Navigator.pop(sheetContext),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: muted,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 15,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(14),
                                  ),
                                ),
                                child: const Text('Batal'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  final name =
                                      nameController.text.trim();

                                  final price = int.tryParse(
                                    priceController.text.trim(),
                                  );

                                  if (name.isEmpty ||
                                      price == null ||
                                      price <= 0) {
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Isi nama dan harga dengan benar.',
                                        ),
                                      ),
                                    );
                                    return;
                                  }

                                  Navigator.pop(
                                    sheetContext,
                                    {
                                      'name': name,
                                      'category': category,
                                      'price': price,
                                      'description':
                                          descriptionController.text.trim(),
                                      'imageUrl':
                                          imageController.text.trim(),
                                      'ingredients': parseNumbered(
                                        ingredientsController.text,
                                      ),
                                      'steps': parseNumbered(
                                        stepsController.text,
                                      ),
                                      'available': available,
                                    },
                                  );
                                },
                                icon: const Icon(
                                  Icons.save_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  drink == null ? 'Simpan Resep' : 'Perbarui',
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primary,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 15,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(14),
                                  ),
                                  elevation: 0,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );

    if (!mounted || result == null) return;

    await MenuFirestoreService.saveRecipe(
      name: result['name'],
      category: result['category'],
      price: result['price'],
      description: result['description'],
      ingredients: List<String>.from(result['ingredients']),
      steps: List<String>.from(result['steps']),
      available: result['available'],
      imageUrl: result['imageUrl'],
      assetPath: drink?['assetPath'] ?? '',
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          drink == null
              ? 'Resep berhasil ditambahkan.'
              : 'Resep berhasil diperbarui.',
        ),
      ),
    );
  } catch (e) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Gagal menyimpan resep: $e'),
      ),
    );
  } finally {
  await Future.delayed(const Duration(milliseconds: 400));

  nameController.dispose();
  priceController.dispose();
  descriptionController.dispose();
  imageController.dispose();
  ingredientsController.dispose();
  stepsController.dispose();
}
}


  void _showDrinkDetail(Map<String, dynamic> drink) {
    final ingredients = drink['ingredients'] as List? ?? [];
    final steps = drink['steps'] as List? ?? [];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(26),
        ),
      ),
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.88,
        maxChildSize: 0.95,
        minChildSize: 0.55,
        builder: (context, controller) {
          return ListView(
            controller: controller,
            padding: const EdgeInsets.all(22),
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.black12,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              _drinkImage(
                drink,
                width: double.infinity,
                height: 210,
              ),
              const SizedBox(height: 18),
              Text(
                drink['name'].toString(),
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  color: primary,
                ),
              ),
              Text(
                drink['category'].toString(),
                style: const TextStyle(color: muted),
              ),
              const SizedBox(height: 10),
              Text(
                _rupiah((drink['price'] as num).toInt()),
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: primary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                (drink['description'] ?? '').toString(),
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'Bahan-bahan',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: primary,
                ),
              ),
              const SizedBox(height: 10),
              if (ingredients.isEmpty)
                const Text(
                  'Bahan-bahan belum ditambahkan.',
                  style: TextStyle(color: muted),
                )
              else
                ...ingredients.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.check_circle,
                          color: primary,
                          size: 18,
                        ),
                        const SizedBox(width: 9),
                        Expanded(child: Text(item.toString())),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              const Text(
                'Langkah Pembuatan',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: primary,
                ),
              ),
              const SizedBox(height: 10),
              if (steps.isEmpty)
                const Text(
                  'Langkah pembuatan belum ditambahkan.',
                  style: TextStyle(color: muted),
                )
              else
                ...steps.asMap().entries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 14,
                          backgroundColor: lightGreen,
                          child: Text(
                            '${entry.key + 1}',
                            style: const TextStyle(
                              color: primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(entry.value.toString()),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Text(
                    'Status menu',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  _statusBadge(drink['available'] == true),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _deleteDrink(Map<String, dynamic> drink) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus resep menu?'),
        content: Text(
          'Informasi resep "${drink['name']}" akan dihapus. '
          'Menu utama dan status stok tetap dipertahankan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Hapus resep',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await MenuFirestoreService.deleteRecipe(
        drink['name'].toString(),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Informasi resep berhasil dihapus.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menghapus resep: $e')),
      );
    }
  }

  Widget _summaryCard(
    String title,
    String value,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 13,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.white, Color(0xFFF4F8F1)],
        ),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE5EDE4)),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 39,
            height: 39,
            decoration: BoxDecoration(
              color: lightGreen,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: primary, size: 19),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: primary,
                  ),
                ),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 9,
                    color: muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(
    int total,
    int availableCount,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 178,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(25),
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF285B46),
                  Color(0xFF102F25),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: primary.withValues(alpha: 0.16),
                  blurRadius: 20,
                  offset: const Offset(0, 9),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(25),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    'https://images.unsplash.com/photo-1513558161293-cdaf765edfd4?w=1200',
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: primary,
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFF102F25).withValues(alpha: 0.94),
                          const Color(0xFF143C2D).withValues(alpha: 0.5),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'SAVORA • DRINK & BAKERY COLLECTION',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 13),
                        const Text(
                          'Racikan Segar,\nTeman di Setiap Gigitan.',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            height: 1.12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 9),
                        const Text(
                          'Kelola resep minuman dan roti favorit SAVORA',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    right: 17,
                    top: 17,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Image.asset(
                        'assets/images/Logo_savora.png',
                        width: 45,
                        height: 45,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Koleksi Resep',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: primary,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Semua resep minuman dan roti dalam satu tempat',
                      style: TextStyle(fontSize: 11, color: muted),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _showDrinkForm(),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Tambah resep'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _summaryCard(
                  'Total Resep',
                  '$total',
                  Icons.menu_book_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _summaryCard(
                  'Siap Disajikan',
                  '$availableCount',
                  Icons.check_circle_outline_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Cari nama minuman atau roti...',
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: primary,
              ),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 7),
              itemBuilder: (context, index) {
                final category = _categories[index];
                final selected = _selectedCategory == category;

                return ChoiceChip(
                  label: Text(category),
                  selected: selected,
                  onSelected: (_) {
                    setState(() => _selectedCategory = category);
                  },
                  selectedColor: primary,
                  backgroundColor: Colors.white,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : muted,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                  showCheckmark: false,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ================= DRINK IMAGE =================

  Widget _drinkImage(
    Map<String, dynamic> drink, {
    double? width,
    double? height,
  }) {
    final assetPath = (drink['assetPath'] ?? '').toString();
    final imageUrl = (drink['imageUrl'] ?? '').toString();

    Widget fallback() {
      return Container(
        width: width,
        height: height,
        color: lightGreen,
        child: const Icon(
          Icons.local_drink,
          color: primary,
          size: 28,
        ),
      );
    }

    if (assetPath.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Image.asset(
          assetPath,
          width: width,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback(),
        ),
      );
    }

    if (imageUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Image.network(
          imageUrl,
          width: width,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback(),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: fallback(),
    );
  }

  // ================= STATUS BADGE =================

  Widget _statusBadge(bool available) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: available
            ? const Color(0xFFE5F4E8)
            : const Color(0xFFFFE9E7),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        available ? 'Tersedia' : 'Habis',
        style: TextStyle(
          color: available
              ? const Color(0xFF267344)
              : const Color(0xFFC34B42),
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isInitializing) {
      return const Center(
        child: CircularProgressIndicator(color: primary),
      );
    }

    if (_firestoreError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off,
                color: Colors.red,
                size: 45,
              ),
              const SizedBox(height: 12),
              const Text(
                'Gagal menghubungkan ke Firestore',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: primary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _firestoreError!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: muted),
              ),
              const SizedBox(height: 15),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _isInitializing = true;
                    _firestoreError = null;
                  });
                  _initializeFirestore();
                },
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: MenuFirestoreService.watchMenus(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text('Gagal membaca menu: ${snapshot.error}'),
          );
        }

        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: primary),
          );
        }

        final allDrinks = _convertDocuments(snapshot.data!.docs);
        final filtered = _filterDrinks(allDrinks);

        final availableCount = allDrinks
            .where((drink) => drink['available'] == true)
            .length;

        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFFF0F6F0),
                Color(0xFFFAF8F2),
              ],
            ),
          ),
          child: Column(
            children: [
              _buildHeader(
                allDrinks.length,
                availableCount,
              ),
              Expanded(
                child: filtered.isEmpty
                    ? const Center(
                        child: Text(
                          'Resep belum ditemukan',
                          style: TextStyle(
                            color: primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          18,
                          2,
                          18,
                          24,
                        ),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: 11),
                        itemBuilder: (context, index) {
                          final drink = filtered[index];

                          return Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(19),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(19),
                              onTap: () => _showDrinkDetail(drink),
                              child: Container(
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(19),
                                  border: Border.all(
                                    color: const Color(0xFFE9EFE8),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    _drinkImage(
                                      drink,
                                      width: 86,
                                      height: 91,
                                    ),
                                    const SizedBox(width: 13),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            drink['name'].toString(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 13,
                                              color: textColor,
                                            ),
                                          ),
                                          const SizedBox(height: 5),
                                          Text(
                                            drink['description']
                                                .toString(),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 10,
                                              color: muted,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            (drink['price'] as num) > 0
                                                ? _rupiah(
                                                    (drink['price'] as num)
                                                        .toInt(),
                                                  )
                                                : 'Harga belum diatur',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 13,
                                              color: primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Column(
                                      children: [
                                        _statusBadge(
                                          drink['available'] == true,
                                        ),
                                        PopupMenuButton<String>(
                                          icon: const Icon(
                                            Icons.more_vert_rounded,
                                            color: muted,
                                            size: 20,
                                          ),
                                          onSelected: (value) {
                                            if (value == 'detail') {
                                              _showDrinkDetail(drink);
                                            } else if (value == 'edit') {
                                              _showDrinkForm(drink: drink);
                                            } else if (value == 'delete') {
                                              _deleteDrink(drink);
                                            }
                                          },
                                          itemBuilder: (_) => const [
                                            PopupMenuItem(
                                              value: 'detail',
                                              child: Text('Lihat detail resep'),
                                            ),
                                            PopupMenuItem(
                                              value: 'edit',
                                              child: Text('Edit resep'),
                                            ),
                                            PopupMenuItem(
                                              value: 'delete',
                                              child: Text('Hapus resep'),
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
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
