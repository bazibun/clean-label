import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/scan.dart';

class ScanHistoryStore {
  static const String _key = 'scan_history_v1';
  static const int _limit = 60;

  Future<List<ScanRecord>> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return <ScanRecord>[];
    try {
      final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((dynamic e) => ScanRecord.fromJson(e as Map<String, dynamic>))
          .toList(growable: false);
    } catch (_) {
      return <ScanRecord>[];
    }
  }

  Future<void> save(List<ScanRecord> records) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<ScanRecord> trimmed = records.length > _limit
        ? records.sublist(0, _limit)
        : records;
    await prefs.setString(
      _key,
      jsonEncode(trimmed.map((ScanRecord r) => r.toJson()).toList()),
    );
  }

  Future<void> clear() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
