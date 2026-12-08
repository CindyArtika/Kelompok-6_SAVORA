import 'package:flutter/material.dart';

class ResepAdmin extends StatefulWidget {
  const ResepAdmin({super.key});

  @override
  State<ResepAdmin> createState() => _ResepAdminState();
}

class _ResepAdminState extends State<ResepAdmin> {
  static const Color primary = Color(0xFF143C2D);
  static const Color background = Color(0xFFF4F8F5);
  static const Color lightGreen = Color(0xFFE1F0DE);
  static const Color textColor = Color(0xFF1F2D2D);
  static const Color muted = Color(0xFF758078);

  final TextEditingController _searchController = TextEditingController();
  String _selectedCategory = 'Semua';

  final List<String> _categories = [
    'Semua',
    'Kopi',
    'Teh',
    'Non-Kopi',
    'Jus',
    'Pastry',
  ];

  final List<Map<String, dynamic>> _drinks = [
    {
      'name': 'Es Teh Manis',
      'ingredients': [
        '1 kantong teh celup',
        '200 ml air panas',
        '2 sdm gula pasir',
        'Es batu secukupnya',
      ],
      'steps': [
        'Seduh teh dengan air panas selama 3–5 menit.',
        'Masukkan gula, lalu aduk hingga larut.',
        'Tuang ke gelas berisi es batu dan sajikan.',
      ],
      'imageUrl':
          'https://images.unsplash.com/photo-1556679343-c7306c1976bc?w=500',
      'category': 'Teh',
      'price': 8000,
      'description':
          'Teh pilihan dengan rasa manis dan menyegarkan, disajikan dingin.',
      'available': true,
      'icon': Icons.local_cafe,
    },
    {
      'name': 'Lemon Tea',
      'ingredients': [
        '1 kantong teh celup',
        '200 ml air panas',
        '2 irisan lemon',
        '2 sdm madu atau gula',
        'Es batu secukupnya',
      ],
      'steps': [
        'Seduh teh selama 3–5 menit, lalu dinginkan.',
        'Tambahkan madu atau gula dan aduk rata.',
        'Masukkan irisan lemon dan es batu, lalu sajikan.',
      ],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/lemon_tea.png',
      'category': 'Teh',
      'price': 12000,
      'description': 'Perpaduan teh dan lemon dengan rasa segar sedikit asam.',
      'available': true,
      'icon': Icons.local_drink,
    },
    {
      'name': 'Kopi Susu Gula Aren',
      'ingredients': [
        '1 shot espresso (30 ml)',
        '150 ml susu segar',
        '25 ml sirup gula aren',
        'Es batu secukupnya',
      ],
      'steps': [
        'Tuangkan sirup gula aren ke dasar gelas.',
        'Tambahkan es batu dan susu segar.',
        'Tuangkan espresso perlahan di atas susu.',
        'Aduk sebelum diminum.',
      ],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/Kopi_Susu_Aren.png',
      'category': 'Kopi',
      'price': 18000,
      'description':
          'Espresso, susu segar, dan gula aren dengan rasa yang seimbang.',
      'available': true,
      'icon': Icons.coffee,
    },
    {
      'name': 'Cappuccino',
      'ingredients': [
        '1 shot espresso (30 ml)',
        '100 ml susu segar',
        'Busa susu secukupnya',
        'Bubuk cokelat (opsional)',
      ],
      'steps': [
        'Seduh espresso ke dalam cangkir.',
        'Panaskan dan steam susu hingga menghasilkan foam lembut.',
        'Tuangkan susu ke espresso.',
        'Tambahkan sedikit bubuk cokelat jika suka.',
      ],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/Iced_Cappuccino.png',
      'category': 'Kopi',
      'price': 20000,
      'description': 'Kopi espresso dengan susu steamed dan foam yang lembut.',
      'available': true,
      'icon': Icons.coffee,
    },
    {
      'name': 'Matcha Latte',
      'ingredients': [
        '2 sdt bubuk matcha',
        '30 ml air hangat',
        '150 ml susu segar',
        'Es batu secukupnya',
        'Pemanis sesuai selera',
      ],
      'steps': [
        'Ayak bubuk matcha agar tidak menggumpal.',
        'Tuangkan air hangat, lalu kocok hingga larut dan berbusa.',
        'Masukkan es batu dan susu ke gelas.',
        'Tuangkan matcha, tambahkan pemanis, lalu sajikan.',
      ],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/macha_latte.png',
      'category': 'Non-Kopi',
      'price': 22000,
      'description': 'Bubuk matcha pilihan yang dipadukan dengan susu segar.',
      'available': true,
      'icon': Icons.emoji_food_beverage,
    },
    {
      'name': 'Jus Jeruk',
      'ingredients': [
        '3 buah jeruk manis',
        '100 ml air matang',
        'Es batu secukupnya',
        'Madu atau gula sesuai selera',
      ],
      'steps': [
        'Cuci jeruk, kupas, lalu pisahkan bijinya.',
        'Masukkan jeruk dan air ke blender.',
        'Tambahkan madu atau gula sesuai selera, lalu blender.',
        'Saring bila perlu, tuang ke gelas, dan sajikan dengan es.',
      ],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/Fresh_Orange.png',
      'category': 'Jus',
      'price': 15000,
      'description': 'Jus jeruk segar yang dibuat saat dipesan.',
      'available': false,
      'icon': Icons.local_drink,
    },
    {
      'name': 'Affogato',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/affogato.png',
      'category': 'Kopi',
      'price': 22000,
      'description': 'Espresso yang disajikan bersama es krim vanilla.',
      'available': true,
      'icon': Icons.coffee,
    },
    {
      'name': 'Americano',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/americano.png',
      'category': 'Kopi',
      'price': 16000,
      'description':
          'Espresso dengan tambahan air, bercita rasa kopi yang ringan.',
      'available': true,
      'icon': Icons.coffee,
    },
    {
      'name': 'Caramel Latte',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/caramel_latte.png',
      'category': 'Kopi',
      'price': 22000,
      'description': 'Perpaduan espresso, susu, dan sirup karamel.',
      'available': true,
      'icon': Icons.coffee,
    },
    {
      'name': 'Chocolate Hazelnut',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/Chocolate_Hazelnut.png',
      'category': 'Non-Kopi',
      'price': 23000,
      'description': 'Minuman cokelat dengan sentuhan rasa hazelnut.',
      'available': true,
      'icon': Icons.local_cafe,
    },
    {
      'name': 'Chocolate Milk',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/Chocolate_Milk.png',
      'category': 'Non-Kopi',
      'price': 20000,
      'description': 'Susu dengan rasa cokelat yang lembut dan manis.',
      'available': true,
      'icon': Icons.local_cafe,
    },
    {
      'name': 'Coffee Latte',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/coffe_latte.png',
      'category': 'Kopi',
      'price': 20000,
      'description': 'Espresso yang dipadukan dengan susu steamed.',
      'available': true,
      'icon': Icons.coffee,
    },
    {
      'name': 'Coffee Mocha',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/coffe_mocha.png',
      'category': 'Kopi',
      'price': 22000,
      'description': 'Perpaduan espresso, susu, dan cokelat.',
      'available': true,
      'icon': Icons.coffee,
    },
    {
      'name': 'Green Tea Lemon',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/Green_Tea_Lemon.png',
      'category': 'Teh',
      'price': 18000,
      'description': 'Teh hijau dengan sentuhan lemon yang segar.',
      'available': true,
      'icon': Icons.emoji_food_beverage,
    },
    {
      'name': 'Hazelnut Latte',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/Hazelut_latte.png',
      'category': 'Kopi',
      'price': 23000,
      'description': 'Latte dengan aroma dan rasa hazelnut.',
      'available': true,
      'icon': Icons.coffee,
    },
    {
      'name': 'Honey Lemon',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/honey_lemon.png',
      'category': 'Teh',
      'price': 18000,
      'description': 'Perpaduan lemon dan madu dengan rasa segar.',
      'available': true,
      'icon': Icons.emoji_food_beverage,
    },
    {
      'name': 'Honey Milk',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/Honey_milk.png',
      'category': 'Non-Kopi',
      'price': 20000,
      'description': 'Susu lembut dengan tambahan madu.',
      'available': true,
      'icon': Icons.local_cafe,
    },
    {
      'name': 'Jasmine Milk Tea',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/Jasmine_Milk_tea.png',
      'category': 'Teh',
      'price': 20000,
      'description': 'Teh melati yang dipadukan dengan susu.',
      'available': true,
      'icon': Icons.emoji_food_beverage,
    },
    {
      'name': 'Lemon Water',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/Lemon_water.png',
      'category': 'Jus',
      'price': 12000,
      'description': 'Air lemon segar dengan rasa ringan.',
      'available': true,
      'icon': Icons.local_drink,
    },
    {
      'name': 'Orange Tea',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/Orange_Tea.png',
      'category': 'Teh',
      'price': 17000,
      'description': 'Teh dengan perpaduan rasa jeruk yang menyegarkan.',
      'available': true,
      'icon': Icons.emoji_food_beverage,
    },
    {
      'name': 'fresh orange',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/Fresh_Orange.png',
      'category': 'Jus',
      'price': 17000,
      'description': 'Jus jeruk segar dari buah jeruk pilihan dengan cita rasa manis dan sedikit asam yang menyegarkan, disajikan dingin dengan es batu.',
      'available': true,
      'icon': Icons.emoji_food_beverage,
    },
    {
      'name': 'Red Velvet Latte',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/red_velvet_latte.png',
      'category': 'Non-Kopi',
      'price': 22000,
      'description': 'Minuman red velvet creamy dengan rasa manis lembut.',
      'available': true,
      'icon': Icons.local_cafe,
    },
    {
      'name': 'Strawberry Juice',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/Strawberry_juice.png',
      'category': 'Jus',
      'price': 18000,
      'description': 'Jus stroberi segar dengan rasa manis dan sedikit asam.',
      'available': true,
      'icon': Icons.local_drink,
    },
    {
      'name': 'Strawberry Lemon',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/Strawberry_Lemon.png',
      'category': 'Jus',
      'price': 19000,
      'description': 'Perpaduan stroberi dan lemon yang segar.',
      'available': true,
      'icon': Icons.local_drink,
    },
    {
      'name': 'Strawberry Matcha',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/strawberry_matcha.png',
      'category': 'Non-Kopi',
      'price': 24000,
      'description': 'Perpaduan matcha dan stroberi dengan rasa creamy.',
      'available': true,
      'icon': Icons.local_cafe,
    },
    {
      'name': 'Strawberry Tea',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/Strawberry_Tea.png',
      'category': 'Teh',
      'price': 18000,
      'description': 'Teh dengan sentuhan rasa stroberi.',
      'available': true,
      'icon': Icons.emoji_food_beverage,
    },
    {
      'name': 'Taro Milk Latte',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/taro_milk_latte.png',
      'category': 'Non-Kopi',
      'price': 22000,
      'description': 'Susu taro dengan rasa manis dan tekstur lembut.',
      'available': true,
      'icon': Icons.local_cafe,
    },
    {
      'name': 'Vanilla Latte',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/vanilla_latte.png',
      'category': 'Kopi',
      'price': 22000,
      'description': 'Latte dengan aroma vanilla yang lembut.',
      'available': true,
      'icon': Icons.coffee,
    },
    {
      'name': 'Vanilla Milk',
      'ingredients': [],
      'steps': [],
      'imageUrl': '',
      'assetPath': 'assets/images/Menu_Minuman/vanilla_milk.png',
      'category': 'Non-Kopi',
      'price': 19000,
      'description': 'Susu vanilla yang creamy dan menyegarkan.',
      'available': true,
      'icon': Icons.local_cafe,
    },
    {
      'name': 'Brownies',
      'ingredients': [
        '100 gram brownies siap saji',
        'Cokelat leleh secukupnya',
        'Topping sesuai selera',
      ],
      'steps': [
        'Siapkan brownies pada piring saji.',
        'Hangatkan sebentar bila diinginkan.',
        'Tambahkan cokelat leleh atau topping, lalu sajikan.',
      ],
      'imageUrl': '',
      'assetPath': 'assets/images/Pastry/brownies.png',
      'category': 'Pastry',
      'price': 16000,
      'description':
          'Brownies cokelat dengan tekstur lembut dan rasa cokelat yang kaya.',
      'available': true,
      'icon': Icons.bakery_dining,
    },
    {
      'name': 'Butter Croissant',
      'ingredients': ['1 buah butter croissant', '10 gram butter (opsional)'],
      'steps': [
        'Panaskan oven sekitar 160–170°C.',
        'Panggang croissant selama 3–5 menit hingga hangat dan renyah.',
        'Sajikan selagi hangat.',
      ],
      'imageUrl': '',
      'assetPath': 'assets/images/Pastry/butter_croissant.png',
      'category': 'Pastry',
      'price': 18000,
      'description': 'Croissant butter berlapis dengan tekstur renyah di luar dan lembut di dalam.',
      'available': true,
      'icon': Icons.bakery_dining,
    },
    {
      'name': 'Cheese Danish',
      'ingredients': ['1 buah cheese danish', 'Cream cheese secukupnya'],
      'steps': [
        'Siapkan cheese danish.',
        'Hangatkan dalam oven selama 3–5 menit jika diinginkan.',
        'Sajikan selagi hangat.',
      ],
      'imageUrl': '',
      'assetPath': 'assets/images/Pastry/cheese_danish.png',
      'category': 'Pastry',
      'price': 20000,
      'description': 'Pastry berlapis dengan isian keju yang gurih dan lembut.',
      'available': true,
      'icon': Icons.bakery_dining,
    },
    {
      'name': 'Chocolate Croissant',
      'ingredients': ['1 buah chocolate croissant'],
      'steps': [
        'Panaskan oven sekitar 160–170°C.',
        'Panggang selama 3–5 menit hingga hangat.',
        'Sajikan selagi hangat.',
      ],
      'imageUrl': '',
      'assetPath': 'assets/images/Pastry/chocolate_croissant.png',
      'category': 'Pastry',
      'price': 20000,
      'description': 'Croissant berlapis dengan isian cokelat yang manis.',
      'available': true,
      'icon': Icons.bakery_dining,
    },
    {
      'name': 'Chocolate Danish',
      'ingredients': ['1 buah chocolate danish'],
      'steps': [
        'Siapkan chocolate danish.',
        'Hangatkan dalam oven selama 3–5 menit jika diinginkan.',
        'Sajikan selagi hangat.',
      ],
      'imageUrl': '',
      'assetPath': 'assets/images/Pastry/chocolate_danish.png',
      'category': 'Pastry',
      'price': 20000,
      'description':
          'Pastry berlapis dengan isian cokelat yang manis dan lembut.',
      'available': true,
      'icon': Icons.bakery_dining,
    },
    {
      'name': 'Cinnamon Roll',
      'ingredients': [
        '1 buah cinnamon roll',
        'Glaze atau gula halus secukupnya',
      ],
      'steps': [
        'Siapkan cinnamon roll.',
        'Hangatkan selama 2–3 menit.',
        'Tambahkan glaze atau gula halus, lalu sajikan.',
      ],
      'imageUrl': '',
      'assetPath': 'assets/images/Pastry/cinnamon_roll.png',
      'category': 'Pastry',
      'price': 18000,
      'description':
          'Roti gulung dengan aroma kayu manis dan rasa manis yang khas.',
      'available': true,
      'icon': Icons.bakery_dining,
    },
    {
      'name': 'Cookies',
      'ingredients': ['2–3 keping cookies'],
      'steps': [
        'Siapkan cookies di piring saji.',
        'Sajikan langsung bersama minuman favorit.',
      ],
      'imageUrl': '',
      'assetPath': 'assets/images/Pastry/cookies.png',
      'category': 'Pastry',
      'price': 12000,
      'description': 'Cookies renyah sebagai teman menikmati minuman SAVORA.',
      'available': true,
      'icon': Icons.bakery_dining,
    },
    {
      'name': 'Muffin',
      'ingredients': ['1 buah muffin'],
      'steps': [
        'Siapkan muffin di piring saji.',
        'Hangatkan sebentar jika diinginkan.',
        'Sajikan.',
      ],
      'imageUrl': '',
      'assetPath': 'assets/images/Pastry/muffin.png',
      'category': 'Pastry',
      'price': 15000,
      'description':
          'Muffin lembut dengan rasa manis yang cocok sebagai camilan.',
      'available': true,
      'icon': Icons.bakery_dining,
    },
    {
      'name': 'Pain au Chocolat',
      'ingredients': ['1 buah pain au chocolat'],
      'steps': [
        'Panaskan oven sekitar 160–170°C.',
        'Panggang selama 3–5 menit hingga hangat.',
        'Sajikan selagi hangat.',
      ],
      'imageUrl': '',
      'assetPath': 'assets/images/Pastry/pain_au_chocolat.png',
      'category': 'Pastry',
      'price': 20000,
      'description': 'Pastry khas dengan lapisan renyah dan isian cokelat.',
      'available': true,
      'icon': Icons.bakery_dining,
    },
  ];

  List<Map<String, dynamic>> get _filteredDrinks {
    final keyword = _searchController.text.toLowerCase().trim();
    return _drinks.where((drink) {
      final matchesCategory =
          _selectedCategory == 'Semua' ||
          drink['category'] == _selectedCategory;
      final matchesSearch = drink['name'].toString().toLowerCase().contains(
        keyword,
      );
      return matchesCategory && matchesSearch;
    }).toList();
  }

  String _rupiah(int price) {
    final value = price.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < value.length; i++) {
      if (i > 0 && (value.length - i) % 3 == 0) buffer.write('.');
      buffer.write(value[i]);
    }
    return 'Rp$buffer';
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _showDrinkForm({Map<String, dynamic>? drink, int? index}) async {
    final nameController = TextEditingController(text: drink?['name'] ?? '');
    final priceController = TextEditingController(
      text: drink == null ? '' : drink['price'].toString(),
    );
    final descriptionController = TextEditingController(
      text: drink?['description'] ?? '',
    );
    final imageController = TextEditingController(
      text: drink?['imageUrl'] ?? '',
    );
    final ingredientsController = TextEditingController(
      text: (drink?['ingredients'] as List<dynamic>?)?.join('\n') ?? '',
    );
    final stepsController = TextEditingController(
      text: (drink?['steps'] as List<dynamic>?)?.join('\n') ?? '',
    );

    String category = drink?['category'] ?? 'Kopi';
    bool available = drink?['available'] ?? true;

    Map<String, dynamic>? savedDrink;

    try {
      savedDrink = await showDialog<Map<String, dynamic>>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (dialogContext, setDialogState) {
              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
                title: Text(
                  drink == null ? 'Tambah Resep Menu' : 'Edit Resep Menu',
                  style: const TextStyle(
                    color: primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _formLabel('Nama menu'),
                      TextField(
                        controller: nameController,
                        decoration: _inputDecoration(
                          'Contoh: Es Teh Manis / Croissant Butter',
                        ),
                      ),
                      const SizedBox(height: 14),
                      _formLabel('Kategori'),
                      DropdownButtonFormField<String>(
                        initialValue: category,
                        decoration: _inputDecoration('Pilih kategori'),
                        items:
                            const ['Kopi', 'Teh', 'Non-Kopi', 'Jus', 'Pastry']
                                .map(
                                  (item) => DropdownMenuItem(
                                    value: item,
                                    child: Text(item),
                                  ),
                                )
                                .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => category = value);
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      _formLabel('Harga (Rp)'),
                      TextField(
                        controller: priceController,
                        keyboardType: TextInputType.number,
                        decoration: _inputDecoration('Contoh: 15000'),
                      ),
                      const SizedBox(height: 14),
                      _formLabel('URL gambar menu (opsional)'),
                      TextField(
                        controller: imageController,
                        keyboardType: TextInputType.url,
                        decoration: _inputDecoration(
                          'Masukkan URL jika ingin memakai gambar sendiri. Gambar bawaan menu tetap digunakan.',
                        ),
                      ),
                      const SizedBox(height: 14),
                      _formLabel('Deskripsi menu'),
                      TextField(
                        controller: descriptionController,
                        maxLines: 3,
                        decoration: _inputDecoration('Deskripsi singkat menu'),
                      ),
                      const SizedBox(height: 14),
                      _formLabel('Bahan-bahan (satu bahan per baris)'),
                      TextField(
                        controller: ingredientsController,
                        minLines: 3,
                        maxLines: 6,
                        decoration: _inputDecoration(
                          'Contoh:\n1 shot espresso\n150 ml susu segar\nEs batu',
                        ),
                      ),
                      const SizedBox(height: 14),
                      _formLabel('Langkah pembuatan (satu langkah per baris)'),
                      TextField(
                        controller: stepsController,
                        minLines: 4,
                        maxLines: 8,
                        decoration: _inputDecoration(
                          'Tuliskan langkah pembuatan secara berurutan...',
                        ),
                      ),
                      const SizedBox(height: 12),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: primary,
                        title: const Text('Tersedia untuk dipesan'),
                        value: available,
                        onChanged: (value) {
                          setDialogState(() => available = value);
                        },
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () {
                      FocusScope.of(dialogContext).unfocus();
                      Navigator.of(dialogContext).pop();
                    },
                    child: const Text('Batal', style: TextStyle(color: muted)),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      final name = nameController.text.trim();
                      final price = int.tryParse(priceController.text.trim());

                      if (name.isEmpty || price == null || price <= 0) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Isi nama dan harga menu dengan benar.',
                            ),
                          ),
                        );
                        return;
                      }

                      final newDrink = <String, dynamic>{
                        'name': name,
                        'category': category,
                        'price': price,
                        'description': descriptionController.text.trim().isEmpty
                            ? 'Belum ada deskripsi.'
                            : descriptionController.text.trim(),
                        'available': available,
                        'imageUrl': imageController.text.trim(),
                        'assetPath': category == 'Pastry'
                            ? (_pastryAssetForName(name) ??
                                  drink?['assetPath'] ??
                                  '')
                            : '',
                        'ingredients': ingredientsController.text
                            .split('\n')
                            .map((item) => item.trim())
                            .where((item) => item.isNotEmpty)
                            .toList(),
                        'steps': stepsController.text
                            .split('\n')
                            .map((item) => item.trim())
                            .where((item) => item.isNotEmpty)
                            .toList(),
                        'icon': _iconForCategory(category),
                      };

                      // Tutup keyboard lebih dahulu agar TextField dan FocusNode
                      // dilepas dengan aman sebelum dialog ditutup.
                      FocusScope.of(dialogContext).unfocus();
                      Navigator.of(dialogContext).pop(newDrink);
                    },
                    child: Text(drink == null ? 'Simpan' : 'Perbarui'),
                  ),
                ],
              );
            },
          );
        },
      );

      // Simpan perubahan setelah dialog benar-benar mengembalikan hasil.
      if (!mounted || savedDrink == null) return;

      setState(() {
        if (index == null) {
          _drinks.add(savedDrink!);
        } else if (index >= 0 && index < _drinks.length) {
          _drinks[index] = savedDrink!;
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            drink == null
                ? 'Resep menu berhasil ditambahkan.'
                : 'Resep menu berhasil diperbarui.',
          ),
        ),
      );
    } finally {
      // Controller dibuang setelah dialog selesai, bukan saat TextField
      // masih berada di dalam proses penutupan route.
      nameController.dispose();
      priceController.dispose();
      descriptionController.dispose();
      imageController.dispose();
      ingredientsController.dispose();
      stepsController.dispose();
    }
  }

  String? _pastryAssetForName(String name) {
    const assets = <String, String>{
      'brownies': 'assets/images/Pastry/brownies.png',
      'butter croissant': 'assets/images/Pastry/butter_croissant.png',
      'cheese danish': 'assets/images/Pastry/cheese_danish.png',
      'chocolate croissant': 'assets/images/Pastry/chocolate_croissant.png',
      'chocolate danish': 'assets/images/Pastry/chocolate_danish.png',
      'cinnamon roll': 'assets/images/Pastry/cinnamon_roll.png',
      'cookies': 'assets/images/Pastry/cookies.png',
      'muffin': 'assets/images/Pastry/muffin.png',
      'pain au chocolat': 'assets/images/Pastry/pain_au_chocolat.png',
    };
    return assets[name.trim().toLowerCase()];
  }

  IconData _iconForCategory(String category) {
    switch (category) {
      case 'Kopi':
        return Icons.coffee;
      case 'Teh':
        return Icons.emoji_food_beverage;
      case 'Jus':
        return Icons.local_drink;
      case 'Pastry':
        return Icons.bakery_dining;
      default:
        return Icons.local_cafe;
    }
  }

  Widget _formLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.w700, color: textColor),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: muted, fontSize: 13),
      filled: true,
      fillColor: background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    );
  }

  Widget _drinkImage(
    Map<String, dynamic> drink, {
    double? width,
    double? height,
  }) {
    final assetPath = (drink['assetPath'] ?? '').toString().trim();
    final imageUrl = (drink['imageUrl'] ?? '').toString().trim();

    Widget fallback() => Container(
      width: width,
      height: height,
      color: lightGreen,
      child: const Icon(Icons.local_drink, color: primary, size: 28),
    );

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

  void _showDrinkDetail(Map<String, dynamic> drink) {
    final ingredients = (drink['ingredients'] as List<dynamic>? ?? []);
    final steps = (drink['steps'] as List<dynamic>? ?? []);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.88,
        maxChildSize: 0.95,
        minChildSize: 0.55,
        builder: (context, scrollController) => ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 30),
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
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(
                height: 210,
                width: double.infinity,
                child: _drinkImage(drink, width: double.infinity, height: 210),
              ),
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
            const SizedBox(height: 5),
            Text(
              drink['category'].toString(),
              style: const TextStyle(color: muted),
            ),
            const SizedBox(height: 10),
            Text(
              _rupiah(drink['price'] as int),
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.check_circle, color: primary, size: 18),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          item.toString(),
                          style: const TextStyle(color: textColor, height: 1.4),
                        ),
                      ),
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
                      Container(
                        width: 27,
                        height: 27,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: lightGreen,
                          borderRadius: BorderRadius.circular(9),
                        ),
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
                        child: Text(
                          entry.value.toString(),
                          style: const TextStyle(
                            color: textColor,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text(
                  'Status menu',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                _statusBadge(drink['available'] as bool),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusBadge(bool available) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: available ? const Color(0xFFE5F4E8) : const Color(0xFFFFE9E7),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        available ? 'Tersedia' : 'Habis',
        style: TextStyle(
          color: available ? const Color(0xFF267344) : const Color(0xFFC34B42),
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  void _deleteDrink(int index) {
    final name = _drinks[index]['name'];
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus resep menu?'),
        content: Text('Resep "$name" akan dihapus dari daftar.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal', style: TextStyle(color: muted)),
          ),
          TextButton(
            onPressed: () {
              setState(() => _drinks.removeAt(index));
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Menu berhasil dihapus.')),
              );
            },
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredDrinks;
    final availableCount = _drinks
        .where((drink) => drink['available'] == true)
        .length;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF0F6F0), Color(0xFFFAF8F2)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Banner foto minuman dengan lapisan gradasi
                Container(
                  height: 178,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(25),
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
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF285B46), Color(0xFF102F25)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                          ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [
                                const Color(0xFF102F25).withValues(alpha: 0.94),
                                const Color(0xFF143C2D).withValues(alpha: 0.76),
                                const Color(0xFF143C2D).withValues(alpha: 0.12),
                              ],
                              stops: const [0.0, 0.56, 1.0],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.17),
                                  borderRadius: BorderRadius.circular(30),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.24),
                                  ),
                                ),
                                child: const Text(
                                  'SAVORA  •  DRINK & BAKERY COLLECTION',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.4,
                                  ),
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
                                  letterSpacing: -0.5,
                                ),
                              ),
                              const SizedBox(height: 9),
                              Text(
                                'Kelola resep minuman dan roti favorit SAVORA',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.88),
                                  fontSize: 11,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Logo SAVORA ditempatkan di kanan atas banner.
                        Positioned(
                          top: 17,
                          right: 17,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF4F8F0)
                                  .withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.8),
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.12),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Image.asset(
                              'assets/images/Logo_savora.png',
                              width: 48,
                              height: 48,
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
                  crossAxisAlignment: CrossAxisAlignment.center,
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
                              letterSpacing: -0.4,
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
                        elevation: 3,
                        shadowColor: primary.withValues(alpha: 0.25),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 12,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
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
                        '${_drinks.length}',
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
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [
                      BoxShadow(
                        color: primary.withValues(alpha: 0.045),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 13, color: textColor),
                    decoration: InputDecoration(
                      hintText: 'Cari nama minuman atau roti...',
                      hintStyle: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF9AA69E),
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: primary,
                        size: 21,
                      ),
                      filled: true,
                      fillColor: Colors.transparent,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: BorderSide.none,
                      ),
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
                        onSelected: (_) =>
                            setState(() => _selectedCategory = category),
                        selectedColor: primary,
                        backgroundColor: Colors.white,
                        labelStyle: TextStyle(
                          color: selected ? Colors.white : muted,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                        side: BorderSide(
                          color: selected ? primary : const Color(0xFFE5ECE5),
                        ),
                        showCheckmark: false,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: const BoxDecoration(
                            color: lightGreen,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.search_off_rounded,
                            size: 34,
                            color: primary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Resep belum ditemukan',
                          style: TextStyle(
                            color: primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Coba kata kunci atau kategori lain',
                          style: TextStyle(color: muted, fontSize: 11),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 2, 18, 24),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 11),
                    itemBuilder: (context, index) {
                      final drink = filtered[index];
                      final originalIndex = _drinks.indexOf(drink);
                      return Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(19),
                        elevation: 0,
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
                              boxShadow: [
                                BoxShadow(
                                  color: primary.withValues(alpha: 0.045),
                                  blurRadius: 13,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                _drinkImage(drink, width: 86, height: 91),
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
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        drink['description'].toString(),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          height: 1.35,
                                          color: muted,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        _rupiah(drink['price'] as int),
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
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    _statusBadge(drink['available'] as bool),
                                    const SizedBox(height: 10),
                                    PopupMenuButton<String>(
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      icon: const Icon(
                                        Icons.more_vert_rounded,
                                        color: muted,
                                        size: 20,
                                      ),
                                      onSelected: (value) {
                                        if (value == 'edit') {
                                          _showDrinkForm(
                                            drink: drink,
                                            index: originalIndex,
                                          );
                                        } else if (value == 'delete') {
                                          _deleteDrink(originalIndex);
                                        } else if (value == 'detail') {
                                          _showDrinkDetail(drink);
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
  }

  Widget _summaryCard(String title, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, Color(0xFFF4F8F1)],
        ),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE5EDE4)),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.045),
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
              gradient: const LinearGradient(
                colors: [Color(0xFFE5F2E2), Color(0xFFD2E8D2)],
              ),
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
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 3),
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
}
