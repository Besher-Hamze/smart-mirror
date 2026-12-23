import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

class HistoryEntry {
  final String id;
  final DateTime date;
  final AnalysisResult result;
  HistoryEntry(this.id, this.date, this.result);

  Map<String, dynamic> toJson() => {'id': id, 'date': date.toIso8601String(), 'result': result.raw};
  factory HistoryEntry.fromJson(Map<String, dynamic> j) =>
      HistoryEntry(j['id'] as String, DateTime.parse(j['date'] as String), AnalysisResult(j['result'] as Map<String, dynamic>));
}

/// الإعدادات وسجل التحليلات، محفوظين على الجهاز.
class Store extends ChangeNotifier {
  Store._();
  static final instance = Store._();
  static const maxHistory = 15;

  SharedPreferences? _prefs;
  String serverUrl = kIsWeb ? 'http://127.0.0.1:8000' : 'http://10.0.2.2:8000';
  bool autoSpeak = false;
  List<HistoryEntry> history = [];

  Future<void> load() async {
    try {
      final p = _prefs = await SharedPreferences.getInstance();
      serverUrl = p.getString('server_url') ?? serverUrl;
      autoSpeak = p.getBool('auto_speak') ?? autoSpeak;
      final raw = p.getString('history');
      if (raw != null) {
        history = [for (final e in jsonDecode(raw) as List) HistoryEntry.fromJson(e as Map<String, dynamic>)];
      }
    } catch (_) {
      // إذا التخزين مو متاح، بيشتغل التطبيق بالقيم الافتراضية.
    }
  }

  Future<void> setServerUrl(String v) async {
    serverUrl = v.trim();
    notifyListeners();
    await _prefs?.setString('server_url', serverUrl);
  }

  Future<void> setAutoSpeak(bool v) async {
    autoSpeak = v;
    notifyListeners();
    await _prefs?.setBool('auto_speak', v);
  }

  Future<void> add(AnalysisResult r) async {
    final now = DateTime.now();
    history.insert(0, HistoryEntry(now.microsecondsSinceEpoch.toString(), now, r));
    if (history.length > maxHistory) history = history.sublist(0, maxHistory);
    notifyListeners();
    await _saveHistory();
  }

  Future<void> remove(String id) async {
    history.removeWhere((e) => e.id == id);
    notifyListeners();
    await _saveHistory();
  }

  Future<void> clear() async {
    history = [];
    notifyListeners();
    await _saveHistory();
  }

  Future<void> _saveHistory() async {
    try {
      await _prefs?.setString('history', jsonEncode([for (final e in history) e.toJson()]));
    } catch (_) {}
  }
}
