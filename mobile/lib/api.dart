import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'theme.dart';

/// المناسبات يجب أن تطابق أسماء OCCASIONS في app.py حرفياً.
class Occasion {
  final String name;
  final String label;
  final IconData icon;
  const Occasion(this.name, this.label, this.icon);
}

const occasions = [
  Occasion('الجامعة', 'الجامعة', Icons.school_rounded),
  Occasion('اجتماع / عمل', 'العمل', Icons.work_rounded),
  Occasion('مع الأصدقاء', 'الأصدقاء', Icons.groups_rounded),
  Occasion('موعد', 'موعد', Icons.favorite_rounded),
  Occasion('مناسبة رسمية (عرس/حفلة)', 'مناسبة رسمية', Icons.celebration_rounded),
  Occasion('رياضة', 'رياضة', Icons.fitness_center_rounded),
];

Occasion occasionByName(String name) =>
    occasions.firstWhere((o) => o.name == name, orElse: () => Occasion(name, name, Icons.event_rounded));

class ApiException implements Exception {
  final String message;
  final int? status;
  const ApiException(this.message, [this.status]);

  /// الخادم ما لقى شخص بالصورة.
  bool get noPerson => status == 422;
  @override
  String toString() => message;
}

class Part {
  final String label, name, hex;
  const Part(this.label, this.name, this.hex);
}

class StyleProb {
  final String label;
  final double p;
  const StyleProb(this.label, this.p);
}

class Note {
  final bool ok;
  final String text;
  const Note(this.ok, this.text);
}

/// نتيجة التحليل كما يرجعها السيرفر (/analyze). نحتفظ بالـ JSON كاملاً لنخزنه بالسجل.
class AnalysisResult {
  final Map<String, dynamic> raw;
  AnalysisResult(this.raw);

  String get occasion => raw['occasion'] as String;
  int get total => (raw['total'] as num).toInt();
  String get level => raw['level'] as String;
  int get harmony => (raw['harmony'] as num).toInt();
  Map<String, dynamic>? get skin => raw['skin'] as Map<String, dynamic>?;
  List<Part> get parts => [
        for (final p in raw['parts'] as List) Part(p['label'] as String, p['name'] as String, p['hex'] as String),
      ];
  String get hairText => (raw['hair'] as Map)['text'] as String;
  bool? get hairNeat => (raw['hair'] as Map)['neat'] as bool?;
  Map<String, dynamic>? get shoe => raw['shoe'] as Map<String, dynamic>?;
  String get styleLabel => (raw['style'] as Map)['label'] as String;
  List<StyleProb> get styleProbs {
    final list = [
      for (final p in (raw['style'] as Map)['probs'] as List) StyleProb(p['label'] as String, (p['p'] as num).toDouble()),
    ];
    list.sort((a, b) => b.p.compareTo(a.p));
    return list;
  }

  List<Note> get notes => [for (final n in raw['notes'] as List) Note(n['ok'] as bool, n['text'] as String)];
  List<String> get tips => [for (final t in raw['tips'] as List) t as String];

  late final Uint8List overlay = base64Decode(raw['overlay_jpg'] as String);

  /// نص قصير للقراءة بالصوت وللمشاركة.
  String summary({int tipCount = 2}) {
    final b = StringBuffer('نتيجتك $total من مئة، ${levelLabel(level)}. ');
    for (final t in tips.where((t) => !t.startsWith('فكرة')).take(tipCount)) {
      b.write('$t. ');
    }
    return b.toString();
  }
}

class Api {
  static String _clean(String base) => base.trim().replaceAll(RegExp(r'/+$'), '');

  static Future<bool> health(String base) async {
    try {
      final r = await http.get(Uri.parse('${_clean(base)}/health')).timeout(const Duration(seconds: 4));
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<AnalysisResult> analyze({
    required String base,
    required Uint8List image,
    required String occasion,
    required String hijab,
  }) async {
    final req = http.MultipartRequest('POST', Uri.parse('${_clean(base)}/analyze'))
      ..fields['occasion'] = occasion
      ..fields['hijab'] = hijab
      ..files.add(http.MultipartFile.fromBytes('image', image, filename: 'photo.jpg'));
    final http.Response res;
    try {
      res = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 150)));
    } on TimeoutException {
      throw const ApiException('استغرق التحليل وقتاً طويلاً. حاول مرة أخرى.');
    } catch (_) {
      throw const ApiException('تعذّر الاتصال بالخادم. تأكد من تشغيله ومن صحة العنوان في الإعدادات.');
    }
    final body = jsonDecode(utf8.decode(res.bodyBytes));
    if (res.statusCode != 200) {
      throw ApiException(
          body is Map && body['detail'] is String ? body['detail'] as String : 'حدث خطأ في الخادم (${res.statusCode}).', res.statusCode);
    }
    return AnalysisResult(body as Map<String, dynamic>);
  }
}
