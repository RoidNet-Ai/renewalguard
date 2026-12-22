import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../data/store.dart';

/// A report is a plain file on the phone: nothing is uploaded, nothing needs an
/// account, and the numbers on it are the numbers the app computed.
Future<File?> buildCsvReport(
  AppController c,
  List<Map<String, dynamic>> records,
) async {
  try {
    final fields = c.spec.fields;
    final buffer = StringBuffer();
    buffer.write('date,title');
    for (final field in fields) {
      buffer.write(',${_csv(field.id)}');
    }
    buffer.write('\n');
    for (final record in records) {
      final date = parseDate(record[c.spec.record.dateField]);
      buffer.write(_csv(date == null ? '' : isoDate(date)));
      buffer.write(',${_csv('${record[c.spec.record.titleField] ?? ''}')}');
      for (final field in fields) {
        buffer.write(',${_csv('${record[field.id] ?? ''}')}');
      }
      buffer.write('\n');
    }
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, '${c.spec.id}-records.csv'));
    await file.writeAsString(buffer.toString());
    return file;
  } catch (_) {
    return null;
  }
}

String _csv(String value) {
  final needsQuotes = value.contains(',') || value.contains('"') || value.contains('\n');
  final escaped = value.replaceAll('"', '""');
  return needsQuotes ? '"$escaped"' : escaped;
}

Future<File?> buildPdfReport(
  AppController c,
  List<Map<String, dynamic>> records,
) async {
  try {
    final arabic = c.arabic;
    final s = c.strings;
    final baseData = await rootBundle
        .load(arabic ? 'assets/fonts/almarai/Almarai-Regular.ttf' : 'assets/fonts/noto/NotoSans-Regular.ttf');
    final boldData = await rootBundle
        .load(arabic ? 'assets/fonts/almarai/Almarai-Bold.ttf' : 'assets/fonts/noto/NotoSans-Bold.ttf');
    final base = pw.Font.ttf(baseData);
    final bold = pw.Font.ttf(boldData);

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: base, bold: bold),
    );

    final fields = c.spec.fields
        .where((f) => !f.isPhoto)
        .take(5)
        .toList();
    final total = records.fold<num>(0, (sum, r) => sum + c.amountOf(r));

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: arabic ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(c.spec.name(arabic),
                    style: pw.TextStyle(font: bold, fontSize: 20)),
                pw.SizedBox(height: 4),
                pw.Text(
                  '${s.t('tabRecords')} · ${clock.now().toIso8601String().substring(0, 10)}',
                  style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headers: [
              c.spec.record.one(arabic),
              for (final field in fields) field.label(arabic),
              if (c.spec.record.amountField.isNotEmpty) s.t('total'),
            ],
            data: [
              for (final record in records)
                [
                  '${record[c.spec.record.titleField] ?? ''}',
                  for (final field in fields)
                    field.isChoice
                        ? c.spec.choiceText(
                            field.id, '${record[field.id] ?? ''}', arabic)
                        : '${record[field.id] ?? ''}',
                  if (c.spec.record.amountField.isNotEmpty)
                    formatAmount(c.amountOf(record), c.currency),
                ],
            ],
            headerStyle: pw.TextStyle(font: bold, fontSize: 10),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
          ),
          pw.SizedBox(height: 10),
          if (c.spec.record.amountField.isNotEmpty)
            pw.Text(
              '${s.t('total')}: ${formatAmount(total, c.currency)}',
              style: pw.TextStyle(font: bold, fontSize: 12),
            ),
          pw.SizedBox(height: 6),
          pw.Text(
            s.t('privacyBody'),
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ],
      ),
    );

    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, '${c.spec.id}-records.pdf'));
    await file.writeAsBytes(await doc.save());
    return file;
  } catch (_) {
    return null;
  }
}

Future<File> backupFile(AppController c) async {
  final dir = await getTemporaryDirectory();
  final file = File(p.join(dir.path, '${c.spec.id}-backup.json'));
  await file.writeAsString(c.backupJson());
  return file;
}

Future<void> shareFile(File file, {required String subject}) async {
  await SharePlus.instance.share(
    ShareParams(files: [XFile(file.path)], subject: subject),
  );
}
