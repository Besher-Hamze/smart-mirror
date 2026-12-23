import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_mirror/api.dart';

void main() {
  test('AnalysisResult reads the server JSON', () {
    final r = AnalysisResult({
      'occasion': 'مناسبة رسمية (عرس/حفلة)',
      'total': 84,
      'verdict': 'كتير منيح 👌',
      'level': 'very_good',
      'harmony': 100,
      'skin': {'tone': 'حنطي فاتح', 'undertone': 'دافئ', 'hex': '#c29a7b'},
      'parts': [
        {'key': 'top', 'label': 'القميص / التيشرت', 'name': 'كحلي', 'hex': '#3c3f76'},
      ],
      'hair': {'text': 'مو ظاهر بالصورة', 'neat': null, 'covered': false},
      'shoe': null,
      'style': {
        'key': 'smart',
        'label': 'نص رسمي (Smart Casual)',
        'fit': 0.668,
        'probs': [
          {'key': 'formal', 'label': 'رسمي', 'p': 0.268},
          {'key': 'smart', 'label': 'نص رسمي (Smart Casual)', 'p': 0.566},
        ],
      },
      'notes': [
        {'ok': true, 'text': 'ألوان هادئة ومتوازنة'},
      ],
      'tips': ['فكرة: بدلة', 'ما ظهر بالصورة: الحذاء'],
      'missing': ['الحذاء'],
      'overlay_jpg': base64Encode([1, 2, 3]),
    });
    expect(r.total, 84);
    expect(r.parts.single.name, 'كحلي');
    expect(r.styleProbs.first.label, 'نص رسمي (Smart Casual)');
    expect(r.overlay, [1, 2, 3]);
    expect(occasionByName(r.occasion).label, 'مناسبة رسمية');
    expect(r.summary(), contains('84'));
    expect(r.summary(), isNot(contains('فكرة')));
  });
}
