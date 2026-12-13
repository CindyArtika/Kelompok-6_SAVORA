import 'dart:io';

import 'package:excel_plus/excel_plus.dart' as xl;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

// Ekspor Laporan Keuangan Owner ke PDF dan Excel (.xlsx).
// File dibuat di folder sementara aplikasi lalu dibagikan lewat share sheet
// sistem (simpan ke Drive/File, kirim ke WhatsApp/email, dsb.).
//
// Teks pada PDF sengaja memakai karakter Latin biasa (tanpa simbol khusus)
// agar tampil benar dengan font bawaan PDF.

// ================= DATA =================

class ReportTxn {
  final bool isIncome;
  final double amount;
  final String category;
  final String description;
  final String? paymentMethod; // 'QRIS' / 'CASH' / null
  final String sourceLabel; // 'Kasir' / 'Dicatat Admin'
  final DateTime date;

  const ReportTxn({
    required this.isIncome,
    required this.amount,
    required this.category,
    required this.description,
    required this.paymentMethod,
    required this.sourceLabel,
    required this.date,
  });
}

class ReportMenu {
  final String name;
  final double qty;
  final double revenue;

  const ReportMenu({required this.name, required this.qty, required this.revenue});
}

class ReportData {
  final String periodLabel;
  final String prevLabel;
  final String fileTag;
  final double income;
  final double expense;
  final double prevIncome;
  final double prevExpense;
  final int count;
  final int orders;
  final int prevOrders;
  final double? avgOrder;
  final double? prevAvgOrder;
  final double? inventoryValue;
  final int inventoryMissing;
  final List<MapEntry<String, double>> expenseByCategory;
  final double qris;
  final double tunai;
  final double kasirLainnya;
  final double manual;
  final List<ReportMenu> menus; // terurut dari terlaris
  final String? busiestHour;
  final List<ReportTxn> transactions; // sudah terurut terbaru -> terlama
  final DateTime generatedAt;

  const ReportData({
    required this.periodLabel,
    required this.prevLabel,
    required this.fileTag,
    required this.income,
    required this.expense,
    required this.prevIncome,
    required this.prevExpense,
    required this.count,
    required this.orders,
    required this.prevOrders,
    required this.avgOrder,
    required this.prevAvgOrder,
    required this.inventoryValue,
    required this.inventoryMissing,
    required this.expenseByCategory,
    required this.qris,
    required this.tunai,
    required this.kasirLainnya,
    required this.manual,
    required this.menus,
    required this.busiestHour,
    required this.transactions,
    required this.generatedAt,
  });

  double get profit => income - expense;
  double get prevProfit => prevIncome - prevExpense;
  double? get margin => income > 0 ? profit / income * 100 : null;
}

// ================= HELPER FORMAT =================

const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

String _rupiah(num value) {
  final negative = value < 0;
  final digits = value.abs().round().toString();
  final out = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    out.write(digits[i]);
    final remaining = digits.length - i - 1;
    if (remaining > 0 && remaining % 3 == 0) out.write('.');
  }
  return '${negative ? '-' : ''}Rp $out';
}

String _two(int v) => v.toString().padLeft(2, '0');

String _dateTime(DateTime d) =>
    '${d.day} ${_months[d.month - 1]} ${d.year} ${_two(d.hour)}:${_two(d.minute)}';

String _pct(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

String _change(double cur, double prev) {
  if (prev == 0 && cur == 0) return '-';
  if (prev == 0) return 'Baru';
  final p = (cur - prev) / prev.abs() * 100;
  return '${p >= 0 ? '+' : '-'}${_pct(p.abs())}%';
}

String _share(double value, double total) =>
    total <= 0 ? '0%' : '${_pct(value / total * 100)}%';

String _methodLabel(String? pm) => pm == 'CASH'
    ? 'Tunai'
    : (pm == 'QRIS' ? 'QRIS' : (pm == null ? '-' : 'Lainnya'));

String _qtyText(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

String _cut(String text, int max) =>
    text.length <= max ? text : '${text.substring(0, max - 3)}...';

// ================= PUBLIK =================

Future<void> shareReportPdf(ReportData data) async {
  final bytes = await _buildPdf(data);
  await _saveAndShare(
    bytes: bytes,
    fileName: 'Laporan_SAVORA_${data.fileTag}.pdf',
    mime: 'application/pdf',
    subject: 'Laporan Keuangan SAVORA - ${data.periodLabel}',
  );
}

Future<void> shareReportExcel(ReportData data) async {
  final bytes = _buildExcel(data);
  await _saveAndShare(
    bytes: bytes,
    fileName: 'Laporan_SAVORA_${data.fileTag}.xlsx',
    mime: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    subject: 'Laporan Keuangan SAVORA - ${data.periodLabel}',
  );
}

Future<void> _saveAndShare({
  required List<int> bytes,
  required String fileName,
  required String mime,
  required String subject,
}) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$fileName');
  await file.writeAsBytes(bytes, flush: true);

  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: mime)],
      subject: subject,
      text: subject,
    ),
  );
}

// ================= PDF =================

Future<List<int>> _buildPdf(ReportData d) async {
  final doc = pw.Document(
    title: 'Laporan Keuangan SAVORA',
    author: 'SAVORA',
  );

  final green = PdfColor.fromHex('#143C2D');
  final grey = PdfColors.grey700;

  pw.Widget heading(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 16, bottom: 6),
        child: pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: 12,
            fontWeight: pw.FontWeight.bold,
            color: green,
          ),
        ),
      );

  pw.Widget table({
    required List<String> headers,
    required List<List<String>> rows,
    required Map<int, pw.TableColumnWidth> widths,
    Set<int> right = const {},
  }) {
    pw.Widget cell(String text, int col, {bool header = false}) => pw.Container(
          alignment:
              right.contains(col) ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
          padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
          child: pw.Text(
            text,
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: header ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: header ? PdfColors.white : PdfColors.black,
            ),
          ),
        );

    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
      columnWidths: widths,
      children: [
        pw.TableRow(
          repeat: true,
          decoration: pw.BoxDecoration(color: green),
          children: [
            for (int i = 0; i < headers.length; i++) cell(headers[i], i, header: true),
          ],
        ),
        for (final row in rows)
          pw.TableRow(
            children: [
              for (int i = 0; i < row.length; i++) cell(row[i], i),
            ],
          ),
      ],
    );
  }

  final marginText = d.margin == null ? '-' : '${_pct(d.margin!)}%';

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Halaman ${context.pageNumber} dari ${context.pagesCount}',
          style: pw.TextStyle(fontSize: 8, color: grey),
        ),
      ),
      build: (context) => [
        pw.Text(
          'LAPORAN KEUANGAN SAVORA',
          style: pw.TextStyle(
            fontSize: 18,
            fontWeight: pw.FontWeight.bold,
            color: green,
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          'Periode: ${d.periodLabel}',
          style: const pw.TextStyle(fontSize: 10),
        ),
        pw.Text(
          'Dibuat: ${_dateTime(d.generatedAt)}',
          style: pw.TextStyle(fontSize: 9, color: grey),
        ),

        heading('Ringkasan'),
        table(
          headers: ['Keterangan', 'Periode ini', 'Periode sebelumnya', 'Perubahan'],
          widths: const {
            0: pw.FlexColumnWidth(2.2),
            1: pw.FlexColumnWidth(2),
            2: pw.FlexColumnWidth(2),
            3: pw.FlexColumnWidth(1.2),
          },
          right: const {1, 2, 3},
          rows: [
            ['Pendapatan', _rupiah(d.income), _rupiah(d.prevIncome), _change(d.income, d.prevIncome)],
            ['Pengeluaran', _rupiah(d.expense), _rupiah(d.prevExpense), _change(d.expense, d.prevExpense)],
            [
              d.profit >= 0 ? 'Laba bersih' : 'Rugi bersih',
              _rupiah(d.profit),
              _rupiah(d.prevProfit),
              _change(d.profit, d.prevProfit),
            ],
            ['Margin laba', marginText, '', ''],
            ['Jumlah transaksi', '${d.count}', '', ''],
            [
              'Jumlah pesanan',
              '${d.orders}',
              '${d.prevOrders}',
              _change(d.orders.toDouble(), d.prevOrders.toDouble()),
            ],
            [
              'Rata-rata per pesanan',
              d.avgOrder == null ? '-' : _rupiah(d.avgOrder!),
              d.prevAvgOrder == null ? '-' : _rupiah(d.prevAvgOrder!),
              _change(d.avgOrder ?? 0, d.prevAvgOrder ?? 0),
            ],
          ],
        ),
        pw.SizedBox(height: 3),
        pw.Text(
          'Periode sebelumnya: ${d.prevLabel}',
          style: pw.TextStyle(fontSize: 8, color: grey),
        ),

        if (d.inventoryValue != null) ...[
          pw.SizedBox(height: 8),
          pw.Text(
            'Nilai persediaan saat ini (stok x harga satuan): ${_rupiah(d.inventoryValue!)}',
            style: const pw.TextStyle(fontSize: 9),
          ),
          if (d.inventoryMissing > 0)
            pw.Text(
              '${d.inventoryMissing} bahan belum punya harga satuan dan belum dihitung.',
              style: pw.TextStyle(fontSize: 8, color: grey),
            ),
        ],

        heading('Pengeluaran per Kategori'),
        if (d.expenseByCategory.isEmpty)
          pw.Text('Tidak ada pengeluaran pada periode ini.',
              style: const pw.TextStyle(fontSize: 9))
        else
          table(
            headers: ['Kategori', 'Jumlah', 'Porsi'],
            widths: const {
              0: pw.FlexColumnWidth(3),
              1: pw.FlexColumnWidth(2),
              2: pw.FlexColumnWidth(1),
            },
            right: const {1, 2},
            rows: [
              for (final e in d.expenseByCategory)
                [e.key, _rupiah(e.value), _share(e.value, d.expense)],
            ],
          ),

        heading('Sumber Pendapatan'),
        if (d.income <= 0)
          pw.Text('Tidak ada pendapatan pada periode ini.',
              style: const pw.TextStyle(fontSize: 9))
        else
          table(
            headers: ['Sumber', 'Jumlah', 'Porsi'],
            widths: const {
              0: pw.FlexColumnWidth(3),
              1: pw.FlexColumnWidth(2),
              2: pw.FlexColumnWidth(1),
            },
            right: const {1, 2},
            rows: [
              if (d.qris > 0)
                ['Penjualan Kasir - QRIS', _rupiah(d.qris), _share(d.qris, d.income)],
              if (d.tunai > 0)
                ['Penjualan Kasir - Tunai', _rupiah(d.tunai), _share(d.tunai, d.income)],
              if (d.kasirLainnya > 0)
                [
                  'Penjualan Kasir - Metode lain',
                  _rupiah(d.kasirLainnya),
                  _share(d.kasirLainnya, d.income),
                ],
              if (d.manual > 0)
                ['Dicatat manual oleh Admin', _rupiah(d.manual), _share(d.manual, d.income)],
            ],
          ),

        if (d.menus.isNotEmpty) ...[
          heading('Menu Terlaris'),
          table(
            headers: ['No', 'Menu', 'Terjual', 'Pendapatan'],
            widths: const {
              0: pw.FlexColumnWidth(0.8),
              1: pw.FlexColumnWidth(4),
              2: pw.FlexColumnWidth(1.4),
              3: pw.FlexColumnWidth(2.2),
            },
            right: const {0, 2, 3},
            rows: [
              for (int i = 0; i < d.menus.length && i < 10; i++)
                [
                  '${i + 1}',
                  d.menus[i].name,
                  _qtyText(d.menus[i].qty),
                  _rupiah(d.menus[i].revenue),
                ],
            ],
          ),
          if (d.busiestHour != null) ...[
            pw.SizedBox(height: 4),
            pw.Text(
              'Jam tersibuk: ${d.busiestHour}',
              style: const pw.TextStyle(fontSize: 9),
            ),
          ],
        ],

        heading('Rincian Transaksi (${d.transactions.length})'),
        if (d.transactions.isEmpty)
          pw.Text('Tidak ada transaksi.', style: const pw.TextStyle(fontSize: 9))
        else
          table(
            headers: ['Tanggal', 'Jenis', 'Kategori', 'Keterangan', 'Dicatat', 'Jumlah'],
            widths: const {
              0: pw.FlexColumnWidth(2.3),
              1: pw.FlexColumnWidth(1.5),
              2: pw.FlexColumnWidth(1.8),
              3: pw.FlexColumnWidth(3),
              4: pw.FlexColumnWidth(1.7),
              5: pw.FlexColumnWidth(2),
            },
            right: const {5},
            rows: [
              for (final t in d.transactions)
                [
                  _dateTime(t.date),
                  t.isIncome ? 'Pendapatan' : 'Pengeluaran',
                  t.category,
                  _cut(t.description, 60),
                  t.sourceLabel,
                  '${t.isIncome ? '+' : '-'}${_rupiah(t.amount)}',
                ],
            ],
          ),
      ],
    ),
  );

  return doc.save();
}

// ================= EXCEL =================

List<int> _buildExcel(ReportData d) {
  final excel = xl.Excel.createExcel();

  // Sheet 1: ringkasan
  excel.rename('Sheet1', 'Ringkasan');
  final ringkasan = excel['Ringkasan'];
  ringkasan.setColumnWidth(0, 30.0);
  ringkasan.setColumnWidth(1, 22.0);
  ringkasan.setColumnWidth(2, 22.0);
  ringkasan.setColumnWidth(3, 14.0);

  ringkasan.appendRow([xl.TextCellValue('LAPORAN KEUANGAN SAVORA')]);
  ringkasan.appendRow([xl.TextCellValue('Periode'), xl.TextCellValue(d.periodLabel)]);
  ringkasan.appendRow([
    xl.TextCellValue('Periode pembanding'),
    xl.TextCellValue(d.prevLabel),
  ]);
  ringkasan.appendRow([xl.TextCellValue('Dibuat'), xl.TextCellValue(_dateTime(d.generatedAt))]);
  ringkasan.appendRow([xl.TextCellValue('')]);

  ringkasan.appendRow([
    xl.TextCellValue('Keterangan'),
    xl.TextCellValue('Periode ini (Rp)'),
    xl.TextCellValue('Periode sebelumnya (Rp)'),
    xl.TextCellValue('Perubahan'),
  ]);
  ringkasan.appendRow([
    xl.TextCellValue('Pendapatan'),
    xl.DoubleCellValue(d.income),
    xl.DoubleCellValue(d.prevIncome),
    xl.TextCellValue(_change(d.income, d.prevIncome)),
  ]);
  ringkasan.appendRow([
    xl.TextCellValue('Pengeluaran'),
    xl.DoubleCellValue(d.expense),
    xl.DoubleCellValue(d.prevExpense),
    xl.TextCellValue(_change(d.expense, d.prevExpense)),
  ]);
  ringkasan.appendRow([
    xl.TextCellValue(d.profit >= 0 ? 'Laba bersih' : 'Rugi bersih'),
    xl.DoubleCellValue(d.profit),
    xl.DoubleCellValue(d.prevProfit),
    xl.TextCellValue(_change(d.profit, d.prevProfit)),
  ]);
  ringkasan.appendRow([
    xl.TextCellValue('Margin laba'),
    xl.TextCellValue(d.margin == null ? '-' : '${_pct(d.margin!)}%'),
  ]);
  ringkasan.appendRow([
    xl.TextCellValue('Jumlah transaksi'),
    xl.IntCellValue(d.count),
  ]);
  ringkasan.appendRow([
    xl.TextCellValue('Jumlah pesanan'),
    xl.IntCellValue(d.orders),
    xl.IntCellValue(d.prevOrders),
    xl.TextCellValue(_change(d.orders.toDouble(), d.prevOrders.toDouble())),
  ]);
  ringkasan.appendRow([
    xl.TextCellValue('Rata-rata per pesanan (Rp)'),
    d.avgOrder == null ? xl.TextCellValue('-') : xl.DoubleCellValue(d.avgOrder!),
    d.prevAvgOrder == null ? xl.TextCellValue('-') : xl.DoubleCellValue(d.prevAvgOrder!),
    xl.TextCellValue(_change(d.avgOrder ?? 0, d.prevAvgOrder ?? 0)),
  ]);

  ringkasan.appendRow([xl.TextCellValue('')]);
  ringkasan.appendRow([xl.TextCellValue('Pengeluaran per kategori')]);
  ringkasan.appendRow([
    xl.TextCellValue('Kategori'),
    xl.TextCellValue('Jumlah (Rp)'),
    xl.TextCellValue('Porsi'),
  ]);
  for (final e in d.expenseByCategory) {
    ringkasan.appendRow([
      xl.TextCellValue(e.key),
      xl.DoubleCellValue(e.value),
      xl.TextCellValue(_share(e.value, d.expense)),
    ]);
  }

  ringkasan.appendRow([xl.TextCellValue('')]);
  ringkasan.appendRow([xl.TextCellValue('Sumber pendapatan')]);
  ringkasan.appendRow([
    xl.TextCellValue('Sumber'),
    xl.TextCellValue('Jumlah (Rp)'),
    xl.TextCellValue('Porsi'),
  ]);
  if (d.qris > 0) {
    ringkasan.appendRow([
      xl.TextCellValue('Penjualan Kasir - QRIS'),
      xl.DoubleCellValue(d.qris),
      xl.TextCellValue(_share(d.qris, d.income)),
    ]);
  }
  if (d.tunai > 0) {
    ringkasan.appendRow([
      xl.TextCellValue('Penjualan Kasir - Tunai'),
      xl.DoubleCellValue(d.tunai),
      xl.TextCellValue(_share(d.tunai, d.income)),
    ]);
  }
  if (d.kasirLainnya > 0) {
    ringkasan.appendRow([
      xl.TextCellValue('Penjualan Kasir - Metode lain'),
      xl.DoubleCellValue(d.kasirLainnya),
      xl.TextCellValue(_share(d.kasirLainnya, d.income)),
    ]);
  }
  if (d.manual > 0) {
    ringkasan.appendRow([
      xl.TextCellValue('Dicatat manual oleh Admin'),
      xl.DoubleCellValue(d.manual),
      xl.TextCellValue(_share(d.manual, d.income)),
    ]);
  }

  if (d.inventoryValue != null) {
    ringkasan.appendRow([xl.TextCellValue('')]);
    ringkasan.appendRow([
      xl.TextCellValue('Nilai persediaan saat ini (Rp)'),
      xl.DoubleCellValue(d.inventoryValue!),
    ]);
    if (d.inventoryMissing > 0) {
      ringkasan.appendRow([
        xl.TextCellValue('Bahan tanpa harga satuan'),
        xl.IntCellValue(d.inventoryMissing),
      ]);
    }
  }

  if (d.busiestHour != null) {
    ringkasan.appendRow([xl.TextCellValue('')]);
    ringkasan.appendRow([
      xl.TextCellValue('Jam tersibuk'),
      xl.TextCellValue(d.busiestHour!),
    ]);
  }

  // Sheet: menu terlaris (seluruh menu)
  if (d.menus.isNotEmpty) {
    final menu = excel['Menu Terlaris'];
    menu.setColumnWidth(0, 8.0);
    menu.setColumnWidth(1, 34.0);
    menu.setColumnWidth(2, 14.0);
    menu.setColumnWidth(3, 20.0);
    menu.appendRow([
      xl.TextCellValue('No'),
      xl.TextCellValue('Menu'),
      xl.TextCellValue('Terjual'),
      xl.TextCellValue('Pendapatan (Rp)'),
    ]);
    for (int i = 0; i < d.menus.length; i++) {
      menu.appendRow([
        xl.IntCellValue(i + 1),
        xl.TextCellValue(d.menus[i].name),
        xl.DoubleCellValue(d.menus[i].qty),
        xl.DoubleCellValue(d.menus[i].revenue),
      ]);
    }
  }

  // Sheet: seluruh transaksi
  final transaksi = excel['Transaksi'];
  transaksi.setColumnWidth(0, 20.0);
  transaksi.setColumnWidth(1, 14.0);
  transaksi.setColumnWidth(2, 20.0);
  transaksi.setColumnWidth(3, 46.0);
  transaksi.setColumnWidth(4, 16.0);
  transaksi.setColumnWidth(5, 12.0);
  transaksi.setColumnWidth(6, 18.0);

  transaksi.appendRow([
    xl.TextCellValue('Tanggal'),
    xl.TextCellValue('Jenis'),
    xl.TextCellValue('Kategori'),
    xl.TextCellValue('Keterangan'),
    xl.TextCellValue('Dicatat oleh'),
    xl.TextCellValue('Pembayaran'),
    xl.TextCellValue('Jumlah (Rp)'),
  ]);
  for (final t in d.transactions) {
    transaksi.appendRow([
      xl.TextCellValue(_dateTime(t.date)),
      xl.TextCellValue(t.isIncome ? 'Pendapatan' : 'Pengeluaran'),
      xl.TextCellValue(t.category),
      xl.TextCellValue(t.description),
      xl.TextCellValue(t.sourceLabel),
      xl.TextCellValue(_methodLabel(t.paymentMethod)),
      // pengeluaran bernilai negatif agar mudah dijumlahkan di Excel
      xl.DoubleCellValue(t.isIncome ? t.amount : -t.amount),
    ]);
  }

  final bytes = excel.save();
  if (bytes == null) {
    throw StateError('Gagal membuat file Excel.');
  }
  return bytes;
}