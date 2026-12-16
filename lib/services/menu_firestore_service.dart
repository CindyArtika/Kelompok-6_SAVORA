import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:tubes_pemmob/kepala_dapur/menu_status_data.dart';

class MenuFirestoreService {
  MenuFirestoreService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const String collectionName = 'menus';
  static const String migrationId = 'menu_recipe_migration_v1';

  static CollectionReference<Map<String, dynamic>> get _menus =>
      _db.collection(collectionName);

  static DocumentReference<Map<String, dynamic>> get _migrationRef =>
      _db.collection('settings').doc(migrationId);

  // Membuat ID dokumen yang konsisten.
  static String documentId(String name) {
    return name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
  }

  // Menyamakan nama resep lama dengan nama menu utama.
  static const Map<String, String> _recipeAliases = {
    'cookie': 'cookies',
    'croissant': 'butter croissant',
    'cafe latte': 'coffee latte',
    'cafe mocha': 'coffee mocha',
    'fresh orange': 'fresh orange',
    'iced cappuccino': 'cappuccino',
    'kopi susu aren': 'kopi susu gula aren',
    'taro milk': 'taro milk latte',
  };

  static String _recipeLookupName(String menuName) {
    final key = menuName.trim().toLowerCase();
    return _recipeAliases[key] ?? key;
  }

  static String normalizeCategory(String category) {
    return category == 'Pastry' ? 'Pastry' : 'Minuman';
  }

  static String getRecipeSubcategory(String category) {
    switch (category) {
      case 'Kopi':
        return 'Coffee';
      case 'Teh':
        return 'Tea';
      case 'Non-Kopi':
        return 'Non-Coffee';
      case 'Jus':
        return 'Fruit-Based';
      default:
        return '';
    }
  }

  static String getMenuSubcategory(String name) {
    const coffee = [
      'Affogato',
      'Americano',
      'Caramel Latte',
      'Cafe Latte',
      'Cafe Mocha',
      'Hazelnut Latte',
      'Iced Cappuccino',
      'Kopi Susu Aren',
      'Vanilla Latte',
    ];

    const nonCoffee = [
      'Chocolate Hazelnut',
      'Chocolate Milk',
      'Honey Milk',
      'Matcha Latte',
      'Strawberry Matcha',
      'Taro Milk',
      'Vanilla Milk',
      'Red Velvet Latte',
    ];

    const tea = [
      'Green Tea Lemon',
      'Jasmine Milk Tea',
      'Lemon Tea',
      'Orange Tea',
      'Strawberry Tea',
    ];

    const fruitBased = [
      'Fresh Orange',
      'Honey Lemon',
      'Lemon Water',
      'Strawberry Juice',
      'Strawberry Lemon',
    ];

    if (coffee.contains(name)) return 'Coffee';
    if (nonCoffee.contains(name)) return 'Non-Coffee';
    if (tea.contains(name)) return 'Tea';
    if (fruitBased.contains(name)) return 'Fruit-Based';

    return '';
  }

  // Membuat daftar menu utama tanpa menimpa dokumen yang sudah ada.
  static Future<void> initializeMenus() async {
    final batch = _db.batch();

    for (final menu in menuStatusSavora) {
      final name = menu['name'] ?? '';
      if (name.isEmpty) continue;

      final ref = _menus.doc(documentId(name));
      final snapshot = await ref.get();

      if (snapshot.exists) continue;

      final category = menu['category'] ?? 'Minuman';

      batch.set(ref, {
        'name': name,
        'category': category,
        'subcategory': category == 'Minuman' ? getMenuSubcategory(name) : '',
        'image': menu['image'] ?? '',
        'status': menu['status'] ?? 'Tersedia',
        'available': (menu['status'] ?? 'Tersedia') == 'Tersedia',
        'price': 0,
        'description': '',
        'ingredients': <String>[],
        'steps': <String>[],
        'imageUrl': '',
        'assetPath': menu['image'] ?? '',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
  }

  // Memindahkan harga dan resep dari daftar _drinks lama satu kali saja.
  static Future<bool> migrateRecipes(
    List<Map<String, dynamic>> oldRecipes,
  ) async {
    final migrationSnapshot = await _migrationRef.get();

    if (migrationSnapshot.exists) {
      return false;
    }

    final recipesByName = <String, Map<String, dynamic>>{};

    for (final recipe in oldRecipes) {
      final name = (recipe['name'] ?? '').toString().trim();
      if (name.isEmpty) continue;

      recipesByName[name.toLowerCase()] = recipe;
    }

    final batch = _db.batch();

    for (final menu in menuStatusSavora) {
      final name = menu['name'] ?? '';
      if (name.isEmpty) continue;

      final lookupName = _recipeLookupName(name);
      final recipe = recipesByName[lookupName];

      if (recipe == null) continue;

      final ref = _menus.doc(documentId(name));
      final snapshot = await ref.get();
      final existingData = snapshot.data() ?? {};

      final status = (existingData['status'] ?? 'Tersedia').toString();

      final ingredients = (recipe['ingredients'] as List? ?? [])
          .map((item) => item.toString())
          .toList();

      final steps = (recipe['steps'] as List? ?? [])
          .map((item) => item.toString())
          .toList();

      final price = recipe['price'] is num
          ? (recipe['price'] as num).toInt()
          : int.tryParse('${recipe['price']}') ?? 0;

      final menuImage = menu['image'] ?? '';

      batch.set(ref, {
        'name': name,
        'category': menu['category'] ?? 'Minuman',
        'subcategory': menu['category'] == 'Minuman'
            ? getMenuSubcategory(name)
            : '',
        'price': price,
        'description': (recipe['description'] ?? '').toString(),
        'ingredients': ingredients,
        'steps': steps,
        'image': menuImage,
        'assetPath': menuImage,
        'imageUrl': (recipe['imageUrl'] ?? '').toString(),
        'status': status,
        'available': status == 'Tersedia',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    batch.set(_migrationRef, {
      'completed': true,
      'completedAt': FieldValue.serverTimestamp(),
      'version': 1,
    });

    await batch.commit();

    return true;
  }

  // Menggabungkan inisialisasi menu dan migrasi resep.
  static Future<void> initializeAndMigrate(
    List<Map<String, dynamic>> oldRecipes,
  ) async {
    await initializeMenus();
    await migrateRecipes(oldRecipes);
  }

  // Memperbarui subkategori menu minuman yang sudah ada.
  static Future<int> migrateSubcategories() async {
    final snapshot = await _menus.get();

    final batch = _db.batch();
    int updatedCount = 0;

    for (final doc in snapshot.docs) {
      final data = doc.data();

      if (data['category'] != 'Minuman') continue;

      final name = (data['name'] ?? '').toString();
      final subcategory = getMenuSubcategory(name);

      if (subcategory.isEmpty) continue;
      if (data['subcategory'] == subcategory) continue;

      batch.update(doc.reference, {
        'subcategory': subcategory,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      updatedCount++;
    }

    if (updatedCount > 0) {
      await batch.commit();
    }

    return updatedCount;
  }

  // Membaca semua menu secara realtime.
  static Stream<QuerySnapshot<Map<String, dynamic>>> watchMenus() {
    return _menus.snapshots();
  }

  // Membaca satu menu.
  static Future<Map<String, dynamic>?> getMenu(String name) async {
    final snapshot = await _menus.doc(documentId(name)).get();

    if (!snapshot.exists) return null;

    return snapshot.data();
  }

  // Menyimpan resep baru atau memperbarui resep yang sudah ada.
  // Status menu lama tetap dipertahankan.
  static Future<void> saveRecipe({
    required String name,
    required String category,
    required int price,
    required String description,
    required List<String> ingredients,
    required List<String> steps,
    required bool available,
    String imageUrl = '',
    String assetPath = '',
  }) async {
    final ref = _menus.doc(documentId(name));
    final existing = await ref.get();
    final oldData = existing.data() ?? {};

    final oldStatus = (oldData['status'] ?? '').toString();
    final status = oldStatus.isNotEmpty
        ? oldStatus
        : (available ? 'Tersedia' : 'Habis');

    final oldImage = (oldData['image'] ?? '').toString();

    await ref.set({
      'name': name,
      'category': normalizeCategory(category),
      'subcategory': getRecipeSubcategory(category),
      'price': price,
      'description': description,
      'ingredients': ingredients,
      'steps': steps,
      'status': status,
      'available': status == 'Tersedia',
      'image': assetPath.isNotEmpty ? assetPath : oldImage,
      'assetPath': assetPath.isNotEmpty
          ? assetPath
          : (oldData['assetPath'] ?? ''),
      'imageUrl': imageUrl,
      'updatedAt': FieldValue.serverTimestamp(),
      if (!existing.exists) 'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // Mengubah status dari Kepala Dapur.
    static Future<void> updateStatus({
      required String name,
      required String status,
      String? category,
      String? image,
    }) async {
      await _menus.doc(documentId(name)).set({
        'name': name,
        'category': ?category,
        'image': ?image,
        'status': status,
        'available': status == 'Tersedia',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

  // Menghapus informasi resep, tetapi mempertahankan menu utama.
  static Future<void> deleteRecipe(String name) async {
    await _menus.doc(documentId(name)).update({
      'price': FieldValue.delete(),
      'description': FieldValue.delete(),
      'ingredients': FieldValue.delete(),
      'steps': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
