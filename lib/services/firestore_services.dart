import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // =========================
  // DATA USER
  // =========================

  Future<Map<String, dynamic>?> getUserData(String uid) async {
    debugPrint('========== FIRESTORE ==========');
    debugPrint('MENGAMBIL DATA UID: $uid');

    final doc = await _db.collection('users').doc(uid).get();

    debugPrint('DOKUMEN DITEMUKAN: ${doc.exists}');
    debugPrint('DATA DOKUMEN: ${doc.data()}');

    if (!doc.exists) return null;

    return doc.data();
  }

  Future<void> createUserData({
    required String uid,
    required String nama,
    required String email,
    required String role,
  }) async {
    await _db.collection('users').doc(uid).set({
      'nama': nama,
      'email': email,
      'role': role,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // =========================
  // DATA BAHAN SAVORA
  // =========================

  Stream<QuerySnapshot<Map<String, dynamic>>> streamBahan() {
    return _db.collection('stok_bahan').snapshots();
  }

  Map<String, dynamic> konversiDataBahan(Map<String, dynamic> data) {
    return {
      ...data,
      'nama': data['name'] ?? '',
      'kategoriUtama': data['category'] ?? '',
      'kategori': data['category'] ?? '',
      'stok': data['stockQty'] ?? 0,
      'satuan': data['unit'] ?? '',
      'minimum': data['minimumThreshold'] ?? 0,
      'criticalThreshold': data['criticalThreshold'] ?? 0,
      'gambar': data['image'] ?? '',
      'harga': data['pricePerUnit'] ?? data['price'] ?? data['harga'] ?? 0,
    };
  }

  Map<String, dynamic> konversiKeFirestore(Map<String, dynamic> data) {
    final Map<String, dynamic> hasil = {
      'name': data['nama'] ?? data['name'] ?? '',
      'category': data['kategoriUtama'] ??
          data['category'] ??
          data['kategori'] ??
          '',
      'stockQty': data['stok'] ?? data['stockQty'] ?? 0,
      'unit': data['satuan'] ?? data['unit'] ?? '',
      'image': data['gambar'] ?? data['image'] ?? '',
      'pricePerUnit':
          data['harga'] ?? data['pricePerUnit'] ?? data['price'] ?? 0,
    };

    final minimum = data['minimum'] ?? data['minimumThreshold'];

    if (minimum != null) {
      hasil['minimumThreshold'] = minimum;
      hasil['criticalThreshold'] = (minimum as num) * 0.5;
    }

    if (data.containsKey('color')) {
      hasil['color'] = data['color'];
    }

    return hasil;
  }

  Future<String> tambahBahan(Map<String, dynamic> data) async {
    try {
      final dataFirestore = konversiKeFirestore(data);
      final nama = (dataFirestore['name'] ?? '').toString().trim();

      if (nama.isEmpty) {
        throw Exception('Nama bahan tidak boleh kosong.');
      }

      final id = nama
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');

      if (id.isEmpty) {
        throw Exception('Nama bahan tidak valid untuk Document ID.');
      }

      final collection = _db.collection('stok_bahan');
      final snapshot = await collection.get();

      final namaSudahAda = snapshot.docs.any((doc) {
        final namaLama = (doc.data()['name'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
        return namaLama == nama.toLowerCase();
      });

      if (namaSudahAda) {
        throw Exception('Bahan "$nama" sudah tersedia di Firestore.');
      }

      final docRef = collection.doc(id);
      final existingDoc = await docRef.get();

      if (existingDoc.exists) {
        throw Exception(
          'Document ID "$id" sudah digunakan. Data lama tidak diubah.',
        );
      }

      await docRef.set({
        ...dataFirestore,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      debugPrint('BAHAN BERHASIL DISIMPAN');
      debugPrint('DOCUMENT ID: $id');
      debugPrint('NAMA BAHAN: $nama');
      return id;
    } catch (e, stackTrace) {
      debugPrint('GAGAL MENAMBAH BAHAN: $e');
      debugPrint('STACK TRACE: $stackTrace');
      rethrow;
    }
  }

  Future<void> tambahStokBahan({
    required String id,
    required double jumlah,
    String? catatan,
  }) async {
    if (jumlah <= 0) {
      throw Exception('Jumlah stok harus lebih dari 0.');
    }

    final docRef = _db.collection('stok_bahan').doc(id);
    final riwayatRef = docRef.collection('riwayat_stok').doc();

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) {
        throw Exception('Data bahan tidak ditemukan.');
      }

      final data = snapshot.data()!;
      final stokLama = (data['stockQty'] as num?)?.toDouble() ?? 0;
      final stokBaru = stokLama + jumlah;
      final satuan = data['unit']?.toString() ?? '';

      transaction.update(docRef, {
        'stockQty': stokBaru,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      transaction.set(riwayatRef, {
        'type': 'masuk',
        'quantity': jumlah,
        'stockBefore': stokLama,
        'stockAfter': stokBaru,
        'unit': satuan,
        'note': catatan ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // Opname: stok disesuaikan dengan hasil hitung fisik setelah Admin konfirmasi.
  // quantityPhysical adalah jumlah fisik yang benar-benar dihitung.
  Future<void> catatOpname({
    required String id,
    required double quantityPhysical,
    required String performedBy,
    String? performedByUid,
    String? catatan,
  }) async {
    if (quantityPhysical < 0) {
      throw Exception('Jumlah stok fisik tidak boleh negatif.');
    }
    if (performedBy.trim().isEmpty) {
      throw Exception('Nama Admin yang melakukan opname wajib diisi.');
    }

    final docRef = _db.collection('stok_bahan').doc(id);
    final riwayatRef = docRef.collection('riwayat_stok').doc();

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) {
        throw Exception('Data bahan tidak ditemukan.');
      }

      final data = snapshot.data()!;
      final stokSistem = (data['stockQty'] as num?)?.toDouble() ?? 0;
      final selisih = quantityPhysical - stokSistem;
      final satuan = data['unit']?.toString() ?? '';

      transaction.update(docRef, {
        'stockQty': quantityPhysical,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      transaction.set(riwayatRef, {
        'type': 'opname',
        'quantity': quantityPhysical,
        'difference': selisih,
        'stockBefore': stokSistem,
        'stockAfter': quantityPhysical,
        'unit': satuan,
        'note': catatan ?? '',
        'performedBy': performedBy.trim(),
        'performedByUid': performedByUid ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // Waste: stok dikurangi sesuai jumlah bahan yang benar-benar terbuang.
  Future<void> catatWaste({
    required String id,
    required double quantity,
    required String reason,
    required String performedBy,
    String? performedByUid,
    String? catatan,
  }) async {
    if (quantity <= 0) {
      throw Exception('Jumlah waste harus lebih dari 0.');
    }
    if (reason.trim().isEmpty) {
      throw Exception('Alasan waste wajib dipilih.');
    }
    if (performedBy.trim().isEmpty) {
      throw Exception('Nama Admin yang mencatat waste wajib diisi.');
    }

    final docRef = _db.collection('stok_bahan').doc(id);
    final riwayatRef = docRef.collection('riwayat_stok').doc();

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) {
        throw Exception('Data bahan tidak ditemukan.');
      }

      final data = snapshot.data()!;
      final stokLama = (data['stockQty'] as num?)?.toDouble() ?? 0;
      if (quantity > stokLama) {
        throw Exception(
          'Jumlah waste melebihi stok tersedia (${stokLama.toStringAsFixed(2)}).',
        );
      }

      final stokBaru = stokLama - quantity;
      final satuan = data['unit']?.toString() ?? '';

      transaction.update(docRef, {
        'stockQty': stokBaru,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      transaction.set(riwayatRef, {
        'type': 'waste',
        'quantity': quantity,
        'reason': reason.trim(),
        'stockBefore': stokLama,
        'stockAfter': stokBaru,
        'unit': satuan,
        'note': catatan ?? '',
        'performedBy': performedBy.trim(),
        'performedByUid': performedByUid ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> updateBahan(String id, Map<String, dynamic> data) async {
    await _db.collection('stok_bahan').doc(id).update({
      ...konversiKeFirestore(data),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> hapusBahan(String id) async {
    await _db.collection('stok_bahan').doc(id).delete();
  }
}
