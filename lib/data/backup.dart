import 'dart:convert';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../core/app_config.dart';
import 'database.dart';
import 'models.dart';

/// JSON ব্যাকআপ রপ্তানি/আমদানি ও CSV রপ্তানি।
abstract final class BackupService {
  static String _stamp() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year}${two(n.month)}${two(n.day)}-${two(n.hour)}${two(n.minute)}';
  }

  static Future<String> exportJson() async {
    final tables = await AppDatabase.instance.exportAllTables();
    return const JsonEncoder.withIndent('  ').convert({
      'app': AppConfig.backupAppKey,
      'formatVersion': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'tables': tables,
    });
  }

  /// সতর্কতা: বর্তমান সব তথ্য মুছে ব্যাকআপের তথ্য বসবে।
  static Future<void> importJson(String text) async {
    final decoded = jsonDecode(text);
    if (decoded is! Map || decoded['app'] != AppConfig.backupAppKey) {
      throw FormatException('এটি ${AppConfig.appName}-এর ব্যাকআপ নয়');
    }
    final raw = decoded['tables'];
    if (raw is! Map) throw const FormatException('ব্যাকআপে তথ্য পাওয়া যায়নি');
    final data = <String, List<Map<String, Object?>>>{};
    for (final table in AppDatabase.backupTables) {
      final rows = raw[table];
      data[table] = [
        if (rows is List)
          for (final row in rows)
            if (row is Map)
              row.map((k, v) => MapEntry(k.toString(), v as Object?)),
      ];
    }
    await AppDatabase.instance.importAllTables(data);
  }

  static String _cell(String v) => '"${v.replaceAll('"', '""')}"';

  static Future<String> exportTxCsv() async {
    final txs = await AppDatabase.instance.allTx();
    final b = StringBuffer('﻿তারিখ,ধরন,টাইটেল,খাত,পরিমাণ (টাকা),নোট\n');
    for (final tx in txs) {
      b.writeln([
        tx.date == null
            ? ''
            : '${tx.date!.year}-${tx.date!.month.toString().padLeft(2, '0')}-${tx.date!.day.toString().padLeft(2, '0')}',
        tx.type.label,
        _cell(tx.title),
        _cell(tx.category),
        (tx.amountPoisha / 100).toStringAsFixed(2),
        _cell(tx.note),
      ].join(','));
    }
    return b.toString();
  }

  static Future<String> exportDeliveryCsv() async {
    final db = AppDatabase.instance;
    final men = {for (final m in await db.deliveryMen()) m.id: m.name};
    final orders = await db.orders();
    final b = StringBuffer(
        '﻿তারিখ,ম্যান,জায়গা,রেস্টুরেন্ট,কালেকশন,রেস্ট. পে,চার্জ,লাভ,নোট\n');
    for (final o in orders) {
      b.writeln([
        '${o.date.year}-${o.date.month.toString().padLeft(2, '0')}-${o.date.day.toString().padLeft(2, '0')}',
        _cell(men[o.manId] ?? ''),
        _cell(o.place),
        _cell(o.pays.map((p) => p.restaurant).join('; ')),
        (o.collectionPoisha / 100).toStringAsFixed(2),
        (o.restaurantTotalPoisha / 100).toStringAsFixed(2),
        (o.chargePoisha / 100).toStringAsFixed(2),
        (o.profitPoisha / 100).toStringAsFixed(2),
        _cell(o.note),
      ].join(','));
    }
    return b.toString();
  }

  static Future<void> _share(String fileName, String text, String mime) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(Uint8List.fromList(utf8.encode(text)), mimeType: mime)
        ],
        fileNameOverrides: [fileName],
        subject: fileName,
      ),
    );
  }

  static Future<void> shareBackup() async => _share(
      '${AppConfig.packageName}-backup-${_stamp()}.json',
      await exportJson(),
      'application/json');

  static Future<void> shareTxCsv() async => _share(
      '${AppConfig.packageName}-hisab-${_stamp()}.csv',
      await exportTxCsv(),
      'text/csv');

  static Future<void> shareDeliveryCsv() async => _share(
      '${AppConfig.packageName}-delivery-${_stamp()}.csv',
      await exportDeliveryCsv(),
      'text/csv');

  static Future<bool> saveBackup() async {
    final uri = await FilePicker.saveFile(
      dialogTitle: 'ব্যাকআপ ফাইল সেভ করুন',
      fileName: '${AppConfig.packageName}-backup-${_stamp()}.json',
      bytes: Uint8List.fromList(utf8.encode(await exportJson())),
    );
    return uri != null;
  }

  static Future<bool> importFromFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['json', 'txt'],
    );
    if (file == null) return false;
    await importJson(utf8.decode(await file.readAsBytes()));
    return true;
  }
}
