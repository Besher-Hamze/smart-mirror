import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:share_plus/share_plus.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets/common.dart';

Route<void> resultRoute(AnalysisResult r, {Uint8List? photo, bool speak = false}) => PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (_, _, _) => ResultScreen(result: r, photo: photo, autoSpeak: speak),
      transitionsBuilder: (_, a, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: SlideTransition(
          position: Tween(begin: const Offset(0, .04), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
          child: child,
        ),
      ),
    );

class ResultScreen extends StatefulWidget {
  final AnalysisResult result;
  final Uint8List? photo;
  final bool autoSpeak;
  const ResultScreen({super.key, required this.result, this.photo, this.autoSpeak = false});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  final _tts = FlutterTts();
  bool _speaking = false;
  bool _showParts = true;

  AnalysisResult get r => widget.result;

  @override
  void initState() {
    super.initState();
    _tts.setCompletionHandler(() => mounted ? setState(() => _speaking = false) : null);
    _tts.setCancelHandler(() => mounted ? setState(() => _speaking = false) : null);
    if (widget.autoSpeak) Future.delayed(const Duration(milliseconds: 900), _toggleSpeak);
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  Future<void> _toggleSpeak() async {
    if (!mounted) return;
    if (_speaking) {
      await _tts.stop();
      setState(() => _speaking = false);
      return;
    }
    try {
      await _tts.setLanguage('ar');
      await _tts.setSpeechRate(.45);
      setState(() => _speaking = true);
      await _tts.speak(r.summary());
    } catch (_) {
      if (mounted) {
        setState(() => _speaking = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('القراءة الصوتية غير متاحة على هذا الجهاز.')));
      }
    }
  }

  void _share() {
    final o = occasionByName(r.occasion);
    final text = StringBuffer('$appName: نتيجتي ${r.total}/100 (${levelLabel(r.level)}) لمناسبة: ${o.label}\n');
    for (final t in r.tips.take(3)) {
      text.writeln('• $t');
    }
    SharePlus.instance.share(ShareParams(text: text.toString()));
  }

  @override
  Widget build(BuildContext context) {
    final color = levelColor(r.level);
    final occ = occasionByName(r.occasion);
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
              child: Row(children: [
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_forward_rounded), tooltip: 'رجوع'),
                Expanded(child: Text('نتيجتك', style: display(20), textAlign: TextAlign.center)),
                IconButton(onPressed: _share, icon: const Icon(Icons.ios_share_rounded), tooltip: 'مشاركة'),
              ]),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  Center(child: ScoreRing(score: r.total, color: color)),
                  const SizedBox(height: 14),
                  Center(child: Text(levelLabel(r.level), style: display(24, color: color))),
                  const SizedBox(height: 10),
                  Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                    _Chip(icon: occ.icon, text: occ.label),
                    _Chip(icon: Icons.palette_rounded, text: 'تناسق الألوان ${r.harmony}/100'),
                  ]),
                  const SizedBox(height: 22),
                  _photoCard(),
                  const SectionTitle('ما رصده النظام', Icons.visibility_rounded),
                  _detected(),
                  const SectionTitle('نمط اللباس', Icons.checkroom_rounded),
                  GlassCard(
                    child: Column(children: [
                      for (final (i, p) in r.styleProbs.indexed) _ProbBar(label: p.label, value: p.p, highlight: i == 0, delay: i * 120),
                    ]),
                  ),
                  const SectionTitle('تناسق الألوان', Icons.palette_rounded),
                  GlassCard(
                    child: Column(children: [
                      for (final n in r.notes)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Icon(n.ok ? Icons.check_circle_rounded : Icons.cancel_rounded, color: n.ok ? AppColors.good : AppColors.bad, size: 22),
                            const SizedBox(width: 10),
                            Expanded(child: Text(n.text, style: const TextStyle(height: 1.5, fontSize: 15))),
                          ]),
                        ),
                    ]),
                  ),
                  const SectionTitle('اقتراحات', Icons.tips_and_updates_rounded),
                  for (final (i, t) in r.tips.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GlassCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.rose.withValues(alpha: .18)),
                            child: Text('${i + 1}', style: display(14, color: AppColors.rose)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Text(t, style: const TextStyle(height: 1.55, fontSize: 15))),
                        ]),
                      ),
                    ),
                  const SizedBox(height: 8),
                  const Text(
                    'النتائج تقديرية وتتأثر بالإضاءة وجودة الكاميرا. إذا لم يُكتشف الحجاب بشكل صحيح، فاختر «نعم» يدوياً.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.6),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              decoration: BoxDecoration(color: AppColors.bg.withValues(alpha: .9), border: const Border(top: BorderSide(color: AppColors.line))),
              child: Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _toggleSpeak,
                    icon: Icon(_speaking ? Icons.stop_rounded : Icons.volume_up_rounded),
                    label: Text(_speaking ? 'إيقاف' : 'استمع إلى النتيجة'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.champagne,
                      side: BorderSide(color: AppColors.champagne.withValues(alpha: .5)),
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: PrimaryButton(label: 'تحليل جديد', icon: Icons.refresh_rounded, onPressed: () => Navigator.pop(context))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _photoCard() {
    final hasPhoto = widget.photo != null;
    return GlassCard(
      padding: const EdgeInsets.all(10),
      child: Column(children: [
        if (hasPhoto)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('تقسيم الأجزاء')),
                ButtonSegment(value: false, label: Text('الصورة الأصلية')),
              ],
              selected: {_showParts},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _showParts = s.first),
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: AppColors.wine.withValues(alpha: .55),
                selectedForegroundColor: Colors.white,
                foregroundColor: AppColors.muted,
                side: const BorderSide(color: AppColors.line),
              ),
            ),
          ),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 440),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: Image.memory(
                (!_showParts && hasPhoto) ? widget.photo! : r.overlay,
                key: ValueKey(_showParts),
                fit: BoxFit.contain,
                gaplessPlayback: true,
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _detected() {
    final tiles = <Widget>[];
    final skin = r.skin;
    if (skin != null) {
      tiles.add(_DetectTile(
        title: 'البشرة',
        value: skin['tone'] as String,
        sub: 'الطابع: ${skin['undertone']}',
        swatch: hexColor(skin['hex'] as String),
      ));
    }
    for (final p in r.parts) {
      tiles.add(_DetectTile(title: p.label, value: p.name, swatch: hexColor(p.hex)));
    }
    tiles.add(_DetectTile(
      title: 'الشعر',
      value: r.hairText.replaceAll(RegExp(r'[✅⚠️️]'), '').trim(),
      icon: Icons.face_rounded,
      state: r.hairNeat,
    ));
    final shoe = r.shoe;
    tiles.add(_DetectTile(
      title: 'الحذاء',
      value: shoe == null ? 'لا يظهر في الصورة' : shoe['label'] as String,
      sub: shoe == null ? null : (shoe['ok'] == true ? 'مناسب للمناسبة' : 'ليس الخيار الأنسب'),
      icon: Icons.ice_skating_rounded,
      state: shoe == null ? null : shoe['ok'] as bool,
    ));
    tiles.add(_DetectTile(title: 'النمط', value: r.styleLabel.replaceAll(RegExp(r'\s*\(.*\)'), ''), icon: Icons.style_rounded));

    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - 10) / 2;
      return Wrap(spacing: 10, runSpacing: 10, children: [for (final t in tiles) SizedBox(width: w, child: t)]);
    });
  }
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Chip({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          color: Colors.white.withValues(alpha: .06),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: AppColors.rose),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(fontSize: 13.5)),
        ]),
      );
}

class _DetectTile extends StatelessWidget {
  final String title, value;
  final String? sub;
  final Color? swatch;
  final IconData? icon;
  final bool? state;
  const _DetectTile({required this.title, required this.value, this.sub, this.swatch, this.icon, this.state});

  @override
  Widget build(BuildContext context) {
    final stateColor = state == null ? null : (state! ? AppColors.good : AppColors.bad);
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: swatch ?? (stateColor ?? AppColors.rose).withValues(alpha: .15),
            border: Border.all(color: Colors.white.withValues(alpha: .18)),
          ),
          child: swatch == null ? Icon(icon, color: stateColor ?? AppColors.rose, size: 22) : null,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, height: 1.35), maxLines: 2, overflow: TextOverflow.ellipsis),
            if (sub != null) Text(sub!, style: TextStyle(color: stateColor ?? AppColors.muted, fontSize: 12)),
          ]),
        ),
      ]),
    );
  }
}

class _ProbBar extends StatelessWidget {
  final String label;
  final double value;
  final bool highlight;
  final int delay;
  const _ProbBar({required this.label, required this.value, required this.highlight, required this.delay});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(label, style: TextStyle(fontSize: 14.5, fontWeight: highlight ? FontWeight.w600 : FontWeight.w400))),
            Text('${(value * 100).toStringAsFixed(1)}%', style: TextStyle(color: highlight ? AppColors.champagne : AppColors.muted, fontSize: 14)),
          ]),
          const SizedBox(height: 6),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value),
            duration: Duration(milliseconds: 900 + delay),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: v,
                minHeight: 9,
                backgroundColor: Colors.white.withValues(alpha: .07),
                color: highlight ? AppColors.champagne : AppColors.champagne.withValues(alpha: .45),
              ),
            ),
          ),
        ]),
      );
}
