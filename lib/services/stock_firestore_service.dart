import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';

class StockFirestoreService {
  StockFirestoreService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const String collectionName = 'stok_bahan';
  static const String requestCollectionName = 'pengajuan_stok_bahan';
  static const String adminNotificationCollection = 'notifikasi_admin';

  static Future<void> importStocksFromJson() async {
    final snapshot = await _db.collection(collectionName).limit(1).get();
    if (snapshot.docs.isNotEmpty) return;
    final raw = await rootBundle.loadString('assets/data/data_stok_bahan_savora.json');
    final decoded = jsonDecode(raw);
    if (decoded is! List) throw const FormatException('Format JSON stok harus berupa List.');
    final batch = _db.batch();
    for (final value in decoded) {
      if (value is! Map) continue;
      final data = Map<String, dynamic>.from(value);
      final name = (data['name'] ?? data['nama'] ?? '').toString().trim();
      if (name.isEmpty) continue;
      batch.set(_db.collection(collectionName).doc(documentId(name)), {
        ...data,
        'name': name,
        'stockQty': _asDouble(data['stockQty'] ?? data['stock'] ?? 0),
        'unit': (data['unit'] ?? data['satuan'] ?? 'Pcs').toString(),
        'category': (data['category'] ?? data['kategori'] ?? '').toString(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
    await batch.commit();
  }

  static String documentId(String name) => name.toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchStocks() =>
      _db.collection(collectionName).orderBy('name').snapshots();

  static Map<String, dynamic> normalize(Map<String, dynamic> data) {
    final qty = _asDouble(data['stockQty']);
    final min = _asDouble(data['minimumThreshold']);
    final critical = _asDouble(data['criticalThreshold']);
    final status = qty <= critical ? 'Kritis' : qty <= min ? 'Menipis' : 'Aman';
    return {
      ...data,
      'name': (data['name'] ?? '').toString(),
      'stockQty': qty,
      'unit': (data['unit'] ?? 'Pcs').toString(),
      'category': (data['category'] ?? '').toString(),
      'stock': '${_formatNumber(qty)} ${data['unit'] ?? 'Pcs'}',
      'status': status,
      'updated': _formatUpdated(data['updatedAt']),
    };
  }

  static Future<void> initializeFromLegacy(List<Map<String, dynamic>> legacyStocks) async {
    final snapshot = await _db.collection(collectionName).limit(1).get();
    if (snapshot.docs.isNotEmpty || legacyStocks.isEmpty) return;
    final batch = _db.batch();
    for (final item in legacyStocks) {
      final name = (item['name'] ?? '').toString().trim();
      if (name.isEmpty) continue;
      batch.set(_db.collection(collectionName).doc(documentId(name)), {
        ...item,
        'name': name,
        'stockQty': _asDouble(item['stockQty']),
        'unit': (item['unit'] ?? 'Pcs').toString(),
        'category': (item['category'] ?? '').toString(),
        'criticalThreshold': _asDouble(item['criticalThreshold']),
        'minimumThreshold': _asDouble(item['minimumThreshold']),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
    await batch.commit();
  }

  static Future<void> updateStock({
    required String stockId,
    required double stockQty,
    required double criticalThreshold,
    required double minimumThreshold,
  }) async {
    if (stockQty < 0 || criticalThreshold < 0 || minimumThreshold < 0) {
      throw ArgumentError('Nilai stok dan batas stok tidak boleh negatif.');
    }
    if (criticalThreshold > minimumThreshold) {
      throw ArgumentError('Batas kritis tidak boleh lebih besar dari batas minimum.');
    }
    await _db.collection(collectionName).doc(stockId).update({
      'stockQty': stockQty,
      'criticalThreshold': criticalThreshold,
      'minimumThreshold': minimumThreshold,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Mencatat waste dan mengurangi stok dalam satu transaksi Firestore.
  // Riwayat dan perubahan stok tersimpan bersama sehingga tidak terjadi
  // pengurangan stok berulang dari satu kali pencatatan.
  static Future<void> recordWaste({
    required String stockId,
    required double quantity,
    required String reason,
    String note = '',
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Sesi pengguna tidak ditemukan. Silakan login ulang.');
    }
    if (quantity <= 0) {
      throw ArgumentError('Jumlah waste harus lebih dari 0.');
    }
    if (reason.trim().isEmpty) {
      throw ArgumentError('Pilih alasan waste terlebih dahulu.');
    }

    final userRef = _db.collection('users').doc(user.uid);
    final stockRef = _db.collection(collectionName).doc(stockId);
    final historyRef = stockRef.collection('riwayat_stok').doc();
    final notificationRef =
        _db.collection(adminNotificationCollection).doc();

    await _db.runTransaction((transaction) async {
      // Semua pembacaan dilakukan sebelum penulisan transaksi.
      final userSnapshot = await transaction.get(userRef);
      final stockSnapshot = await transaction.get(stockRef);

      if (!userSnapshot.exists) {
        throw StateError('Data pengguna tidak ditemukan.');
      }
      final userData = userSnapshot.data() ?? <String, dynamic>{};
      if ((userData['role'] ?? '').toString() != 'kepala_dapur') {
        throw StateError('Hanya Kepala Dapur yang dapat mencatat waste.');
      }
      if (!stockSnapshot.exists) {
        throw StateError('Data bahan tidak ditemukan.');
      }

      final stockData = stockSnapshot.data() ?? <String, dynamic>{};
      final stockBefore = _asDouble(stockData['stockQty']);
      if (quantity > stockBefore) {
        throw StateError(
          'Jumlah waste melebihi stok tersedia (${_formatNumber(stockBefore)} ${stockData['unit'] ?? 'Pcs'}).',
        );
      }

      final stockAfter = stockBefore - quantity;
      final stockName = (stockData['name'] ?? 'Bahan').toString();
      final unit = (stockData['unit'] ?? 'Pcs').toString();
      final pricePerUnit = _asDouble(stockData['pricePerUnit']);
      final lossValue = unit.toLowerCase() == 'gram'
    ? (quantity / 250) * pricePerUnit
    : quantity * pricePerUnit;
      final recorderName =
          (userData['nama'] ?? user.displayName ?? 'Kepala Dapur').toString();

      // 1. Perbarui stok.
      transaction.update(stockRef, {
        'stockQty': stockAfter,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // 2. Simpan riwayat waste.
      transaction.set(historyRef, {
        'type': 'waste',
        'stockName': stockName,
        'quantity': quantity,
        'unit': unit,
        'pricePerUnit': pricePerUnit,
        'lossValue': lossValue,
        'reason': reason.trim(),
        'note': note.trim(),
        'stockBefore': stockBefore,
        'stockAfter': stockAfter,
        'recordedByUid': user.uid,
        'recordedByName': recorderName,
        'recordedByRole': 'kepala_dapur',
        'approvalStatus': 'menunggu_verifikasi_admin',
        'verifiedByUid': null,
        'verifiedByName': null,
        'verifiedAt': null,
        'adminNote': '',
        'createdAt': FieldValue.serverTimestamp(),
      });

      // 3. Buat notifikasi Admin dalam transaksi yang sama.
      transaction.set(notificationRef, {
        'title': 'Laporan Waste Baru',
        'message':
            '$recorderName mencatat waste $stockName sebanyak ${_formatNumber(quantity)} $unit. Alasan: ${reason.trim()}. Estimasi kerugian: Rp ${_formatNumber(lossValue)}.',
        'type': 'waste',
        'stockId': stockId,
        'stockName': stockName,
        'quantity': quantity,
        'unit': unit,
        'lossValue': lossValue,
        'reason': reason.trim(),
        'note': note.trim(),
        'recordedByUid': user.uid,
        'recordedByName': recorderName,
        'recipientRole': 'admin',
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }


  // Admin memverifikasi satu laporan waste. Status hanya dapat diputuskan
  // sekali; stok tidak dikurangi lagi karena sudah berkurang saat pencatatan.
  static Future<void> decideWaste({
    required DocumentReference<Map<String, dynamic>> wasteRef,
    required bool approved,
    String adminNote = '',
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Sesi pengguna tidak ditemukan. Silakan login ulang.');
    }

    final userRef = _db.collection('users').doc(user.uid);
    await _db.runTransaction((transaction) async {
      final userSnapshot = await transaction.get(userRef);
      final wasteSnapshot = await transaction.get(wasteRef);

      if (!userSnapshot.exists ||
          (userSnapshot.data()?['role'] ?? '').toString() != 'admin') {
        throw StateError('Hanya Admin yang dapat memverifikasi waste.');
      }
      if (!wasteSnapshot.exists) {
        throw StateError('Data waste tidak ditemukan.');
      }

      final waste = wasteSnapshot.data() ?? <String, dynamic>{};
      if ((waste['type'] ?? '').toString() != 'waste') {
        throw StateError('Dokumen ini bukan laporan waste.');
      }
      if ((waste['approvalStatus'] ?? 'menunggu_verifikasi_admin')
              .toString() !=
          'menunggu_verifikasi_admin') {
        throw StateError('Laporan waste ini sudah pernah diverifikasi.');
      }

      final userData = userSnapshot.data() ?? <String, dynamic>{};
      final adminName =
          (userData['nama'] ?? user.displayName ?? 'Admin').toString();

      transaction.update(wasteRef, {
        'approvalStatus': approved ? 'disetujui' : 'ditolak',
        'verifiedByUid': user.uid,
        'verifiedByName': adminName,
        'verifiedAt': FieldValue.serverTimestamp(),
        'adminNote': adminNote.trim(),
      });
    });
  }

  // Riwayat waste lintas bahan untuk halaman pemantauan.
  static Stream<QuerySnapshot<Map<String, dynamic>>> watchWasteHistory() =>
      _db.collectionGroup('riwayat_stok')
          .where('type', isEqualTo: 'waste')
          .snapshots();

  static Future<String> createStockRequest({
    required String name,
    required String unit,
    required double quantity,
    required String note,
    required double currentStock,
    String category = '',
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Sesi pengguna tidak ditemukan. Silakan login ulang.');
    }
    if (quantity <= 0 || currentStock < 0) {
      throw ArgumentError('Jumlah pengajuan atau stok saat ini tidak valid.');
    }

    final userDoc = await _db.collection('users').doc(user.uid).get();
    final userData = userDoc.data() ?? <String, dynamic>{};

    // Pastikan hanya akun dengan role Kepala Dapur yang dapat mengajukan bahan.
    final requesterRole = (userData['role'] ?? '').toString().trim();
    if (requesterRole != 'kepala_dapur') {
      throw StateError(
        'Akun ini tidak memiliki role Kepala Dapur.',
      );
    }

    final requesterName =
        (userData['nama'] ?? user.displayName ?? 'Kepala Dapur').toString();

    final requestRef = _db.collection(requestCollectionName).doc();
    final notificationRef =
        _db.collection(adminNotificationCollection).doc();
    final batch = _db.batch();

    batch.set(requestRef, {
      'requesterUid': user.uid,
      'requesterName': requesterName,
      'requesterEmail': user.email ?? '',
      'requesterRole': requesterRole,
      'namaBahan': name,
      'kategori': category,
      'satuan': unit,
      'jumlahDiajukan': quantity,
      'jumlahAwal': quantity,
      'jumlahRevisiAdmin': null,
      'stokSaatPengajuan': currentStock,
      'catatan': note,
      'status': 'Menunggu Konfirmasi Admin',
      'catatanAdmin': null,
      'adminUid': null,
      'adminName': null,
      'waktuKonfirmasiAdmin': null,
      'keputusanOwner': null,
      'catatanOwner': null,
      'ownerUid': null,
      'ownerName': null,
      'waktuKeputusanOwner': null,
      'supplier': null,
      'nomorPO': null,
      'detailPO': null,
      'waktuPO': null,
      'waktuBarangDiterima': null,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'riwayatStatus': [
        {
          'status': 'Menunggu Konfirmasi Admin',
          'olehUid': user.uid,
          'olehRole': 'kepala_dapur',
          'waktu': Timestamp.now(),
        }
      ],
    });

    batch.set(notificationRef, {
      'requestId': requestRef.id,
      'title': 'Pengajuan Bahan Baru',
      'message':
          '$requesterName mengajukan $name sebanyak ${_formatNumber(quantity)} $unit.',
      'type': 'pengajuan_bahan',
      'isRead': false,
      'recipientRole': 'admin',
      'createdAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
    return requestRef.id;
  }

  // Hanya pengaju sendiri yang dapat mengedit selama belum diproses Admin.
  static Future<void> updateStockRequest({
    required String requestId,
    required double quantity,
    required String note,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sesi pengguna tidak ditemukan.');
    if (quantity <= 0) throw ArgumentError('Jumlah pengajuan harus lebih dari 0.');
    final ref = _db.collection(requestCollectionName).doc(requestId);
    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      if (!snapshot.exists) throw StateError('Pengajuan tidak ditemukan.');
      final data = snapshot.data()!;
      if (data['requesterUid'] != user.uid) throw StateError('Kamu tidak memiliki pengajuan ini.');
      if (data['status'] != 'Menunggu Konfirmasi Admin') {
        throw StateError('Pengajuan tidak bisa diedit karena sudah diproses Admin.');
      }
      final history = List<Map<String, dynamic>>.from(
        (data['riwayatStatus'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
      );
      history.add({
        'status': 'Pengajuan Diperbarui',
        'olehUid': user.uid,
        'olehRole': 'kepala_dapur',
        'waktu': Timestamp.now(),
      });
      transaction.update(ref, {
        'jumlahDiajukan': quantity,
        'jumlahAwal': quantity,
        'catatan': note,
        'updatedAt': FieldValue.serverTimestamp(),
        'riwayatStatus': history,
      });
    });
  }

  // Pembatalan dicatat sebagai status, bukan menghapus dokumen riwayat.
  static Future<void> cancelStockRequest({required String requestId}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sesi pengguna tidak ditemukan.');
    final ref = _db.collection(requestCollectionName).doc(requestId);
    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      if (!snapshot.exists) throw StateError('Pengajuan tidak ditemukan.');
      final data = snapshot.data()!;
      if (data['requesterUid'] != user.uid) throw StateError('Kamu tidak memiliki pengajuan ini.');
      if (data['status'] != 'Menunggu Konfirmasi Admin') {
        throw StateError('Pengajuan tidak bisa dibatalkan karena sudah diproses Admin.');
      }
      final history = List<Map<String, dynamic>>.from(
        (data['riwayatStatus'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
      );
      history.add({
        'status': 'Dibatalkan Kepala Dapur',
        'olehUid': user.uid,
        'olehRole': 'kepala_dapur',
        'waktu': Timestamp.now(),
      });
      transaction.update(ref, {
        'status': 'Dibatalkan Kepala Dapur',
        'updatedAt': FieldValue.serverTimestamp(),
        'riwayatStatus': history,
      });
    });
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchMyStockRequests() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Stream.empty();
    return _db.collection(requestCollectionName)
        .where('requesterUid', isEqualTo: user.uid)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchAllStockRequests() =>
      _db.collection(requestCollectionName).orderBy('createdAt', descending: true).snapshots();


  // Stream notifikasi Admin secara real-time.
  static Stream<QuerySnapshot<Map<String, dynamic>>>
      watchAdminNotifications() {
    return _db
        .collection(adminNotificationCollection)
        .where('recipientRole', isEqualTo: 'admin')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // Menandai satu notifikasi sebagai sudah dibaca.
  static Future<void> markAdminNotificationAsRead(
    String notificationId,
  ) async {
    await _db
        .collection(adminNotificationCollection)
        .doc(notificationId)
        .update({
      'isRead': true,
      'readAt': FieldValue.serverTimestamp(),
    });
  }

  // Menandai semua notifikasi sebagai sudah dibaca.
  static Future<void> markAllAdminNotificationsAsRead(
    List<String> notificationIds,
  ) async {
    if (notificationIds.isEmpty) return;
    final batch = _db.batch();
    for (final id in notificationIds) {
      batch.update(
        _db.collection(adminNotificationCollection).doc(id),
        {
          'isRead': true,
          'readAt': FieldValue.serverTimestamp(),
        },
      );
    }
    await batch.commit();
  }
  
   // ================= NOTIFIKASI DAN PERSETUJUAN OWNER =================

  static const String ownerNotificationCollection = 'notifikasi_owner';
  static const String adminResultNotificationCollection =
      'notifikasi_admin';
  static const String dapurNotificationCollection = 'notifikasi_kepala_dapur';

  // Mengambil pengajuan yang sudah disetujui Admin dan menunggu Owner.
  static Stream<QuerySnapshot<Map<String, dynamic>>>
      watchOwnerPendingRequests() {
    return _db
        .collection(requestCollectionName)
        .where('status', isEqualTo: 'Menunggu Persetujuan Owner')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // Admin meneruskan pengajuan ke Owner.
  static Future<void> forwardRequestToOwner({
    required String requestId,
    required String adminNote,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sesi Admin tidak ditemukan.');

    final userSnapshot = await _db.collection('users').doc(user.uid).get();
    final role = (userSnapshot.data()?['role'] ?? '').toString();
    if (role != 'admin') {
      throw StateError('Hanya Admin yang dapat meneruskan pengajuan.');
    }

    final requestRef = _db.collection(requestCollectionName).doc(requestId);
    final notificationRef =
        _db.collection(ownerNotificationCollection).doc();

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(requestRef);
      if (!snapshot.exists) throw StateError('Pengajuan tidak ditemukan.');

      final data = snapshot.data()!;
      if (data['status'] != 'Menunggu Konfirmasi Admin') {
        throw StateError('Pengajuan ini sudah diproses Admin.');
      }

      final history = List<Map<String, dynamic>>.from(
        (data['riwayatStatus'] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e)),
      );

      history.add({
        'status': 'Menunggu Persetujuan Owner',
        'olehUid': user.uid,
        'olehRole': 'admin',
        'waktu': Timestamp.now(),
      });

      transaction.update(requestRef, {
        'status': 'Menunggu Persetujuan Owner',
        'catatanAdmin': adminNote,
        'adminUid': user.uid,
        'adminName': user.displayName ?? 'Admin',
        'waktuKonfirmasiAdmin': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'riwayatStatus': history,
      });

      transaction.set(notificationRef, {
        'requestId': requestId,
        'title': 'PO Menunggu Persetujuan',
        'message':
            'Admin meneruskan pengajuan ${data['namaBahan'] ?? 'bahan'} untuk diperiksa.',
        'type': 'persetujuan',
        'recipientRole': 'owner',
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // Owner mengambil keputusan: menyetujui atau menolak.
  static Future<void> decideOwnerRequest({
    required String requestId,
    required bool approved,
    required String note,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sesi Owner tidak ditemukan.');

    final userSnapshot = await _db.collection('users').doc(user.uid).get();
    final userData = userSnapshot.data() ?? {};
    if ((userData['role'] ?? '').toString() != 'owner') {
      throw StateError('Hanya Owner yang dapat memutuskan pengajuan.');
    }

    final requestRef = _db.collection(requestCollectionName).doc(requestId);
    final adminNotifRef =
        _db.collection(adminResultNotificationCollection).doc();
    final dapurNotifRef =
        _db.collection(dapurNotificationCollection).doc();

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(requestRef);
      if (!snapshot.exists) throw StateError('Pengajuan tidak ditemukan.');

      final data = snapshot.data()!;
      if (data['status'] != 'Menunggu Persetujuan Owner') {
        throw StateError('Pengajuan ini sudah diputuskan atau tidak tersedia.');
      }

      final newStatus = approved ? 'Disetujui Owner' : 'Ditolak Owner';
      final history = List<Map<String, dynamic>>.from(
        (data['riwayatStatus'] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e)),
      );

      history.add({
        'status': newStatus,
        'olehUid': user.uid,
        'olehRole': 'owner',
        'waktu': Timestamp.now(),
      });

      final bahan = (data['namaBahan'] ?? 'pengajuan bahan').toString();
      final keputusan = approved ? 'menyetujui' : 'menolak';

      transaction.update(requestRef, {
        'status': newStatus,
        'keputusanOwner': approved ? 'Disetujui' : 'Ditolak',
        'catatanOwner': note,
        'ownerUid': user.uid,
        'ownerName': (userData['nama'] ?? user.displayName ?? 'Owner').toString(),
        'waktuKeputusanOwner': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'riwayatStatus': history,
      });

      transaction.set(adminNotifRef, {
        'requestId': requestId,
        'title': approved ? 'PO Disetujui Owner' : 'PO Ditolak Owner',
        'message': 'Owner $keputusan pengajuan $bahan.',
        'type': 'hasil_persetujuan_owner',
        'recipientRole': 'admin',
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      transaction.set(dapurNotifRef, {
        'requestId': requestId,
        'title': approved ? 'Pengajuan Bahan Disetujui' : 'Pengajuan Bahan Ditolak',
        'message': 'Owner $keputusan pengajuan $bahan.',
        'type': 'hasil_persetujuan_owner',
        'recipientUid': data['requesterUid'],
        'recipientRole': 'kepala_dapur',
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchOwnerNotifications() {
    return _db
        .collection(ownerNotificationCollection)
        .where('recipientRole', isEqualTo: 'owner')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  static Future<void> markOwnerNotificationAsRead(String id) async {
    await _db.collection(ownerNotificationCollection).doc(id).update({
      'isRead': true,
      'readAt': FieldValue.serverTimestamp(),
    });
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchDapurNotifications() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Stream.empty();

    return _db
        .collection(dapurNotificationCollection)
        .where('recipientUid', isEqualTo: user.uid)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // Memproses persetujuan atau penolakan pengajuan oleh Admin.
static Future<void> decideStockRequest({
  required String requestId,
  required bool approved,
  required String adminNote,
}) async {
  final admin = FirebaseAuth.instance.currentUser;

  if (admin == null) {
    throw StateError('Sesi Admin tidak ditemukan. Silakan login ulang.');
  }

  final adminDoc = await _db.collection('users').doc(admin.uid).get();
  final adminData = adminDoc.data() ?? <String, dynamic>{};

  if (adminData['role'] != 'admin') {
    throw StateError('Akun ini tidak memiliki akses sebagai Admin.');
  }

  final requestRef = _db
      .collection(requestCollectionName)
      .doc(requestId);

  await _db.runTransaction((transaction) async {
    final snapshot = await transaction.get(requestRef);

    if (!snapshot.exists) {
      throw StateError('Pengajuan tidak ditemukan.');
    }

    final data = snapshot.data()!;

    if (data['status'] != 'Menunggu Konfirmasi Admin') {
      throw StateError('Pengajuan ini sudah diproses.');
    }

    final newStatus = approved
        ? 'Menunggu Persetujuan Owner'
        : 'Ditolak Admin';

    final history = List<Map<String, dynamic>>.from(
      (data['riwayatStatus'] as List? ?? [])
          .whereType<Map>()
          .map((entry) => Map<String, dynamic>.from(entry)),
    );

    history.add({
      'status': newStatus,
      'olehUid': admin.uid,
      'olehRole': 'admin',
      'waktu': Timestamp.now(),
    });

    transaction.update(requestRef, {
      'status': newStatus,
      'catatanAdmin': adminNote,
      'adminUid': admin.uid,
      'adminName': adminData['nama'] ?? admin.displayName ?? 'Admin',
      'waktuKonfirmasiAdmin': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'riwayatStatus': history,
    });
  });
}

static double _asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value == null) return 0;

  return double.tryParse(
        value.toString().replaceAll(',', '.'),
      ) ??
      0;
}

  static String _formatNumber(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : value.toString();

  static String _formatUpdated(dynamic value) {
    if (value is Timestamp) {
      final diff = DateTime.now().difference(value.toDate());
      if (diff.inMinutes < 1) return 'Baru saja';
      if (diff.inHours < 1) return '${diff.inMinutes} menit lalu';
      if (diff.inDays < 1) return '${diff.inHours} jam lalu';
      return '${diff.inDays} hari lalu';
    }
    return 'Belum diperbarui';
  }
}
