import 'package:flutter/material.dart';

import '../api.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'result.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final items = store.history;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Row(children: [
              Expanded(child: Text('سجل التحليلات', style: display(26, weight: FontWeight.w700))),
              if (items.isNotEmpty)
                TextButton.icon(
                  onPressed: () => _confirmClear(context),
                  icon: const Icon(Icons.delete_sweep_rounded, size: 20),
                  label: const Text('مسح الكل'),
                  style: TextButton.styleFrom(foregroundColor: AppColors.muted),
                ),
            ]),
            const SizedBox(height: 4),
            Text('آخر ${Store.maxHistory} تحليل محفوظين على جهازك', style: const TextStyle(color: AppColors.muted, fontSize: 14)),
            const SizedBox(height: 18),
            if (items.isEmpty)
              const _Empty()
            else ...[
              _TrendCard(scores: [for (final e in items.reversed) e.result.total]),
              const SizedBox(height: 16),
              for (final e in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Dismissible(
                    key: ValueKey(e.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: AlignmentDirectional.centerEnd,
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      decoration: BoxDecoration(color: AppColors.bad.withValues(alpha: .2), borderRadius: BorderRadius.circular(22)),
                      child: const Icon(Icons.delete_rounded, color: AppColors.bad),
                    ),
                    onDismissed: (_) => store.remove(e.id),
                    child: _HistoryTile(entry: e),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('مسح السجل؟'),
        content: const Text('رح تنحذف كل التحليلات المحفوظة.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('مسح', style: TextStyle(color: AppColors.bad))),
        ],
      ),
    );
    if (ok == true) await Store.instance.clear();
  }
}

String _fmt(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}/${two(d.month)}/${two(d.day)}  ${two(d.hour)}:${two(d.minute)}';
}

class _HistoryTile extends StatelessWidget {
  final HistoryEntry entry;
  const _HistoryTile({required this.entry});

  @override
  Widget build(BuildContext context) {
    final r = entry.result;
    final o = occasionByName(r.occasion);
    final color = levelColor(r.level);
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () => Navigator.of(context).push(resultRoute(r)),
      child: GlassCard(
        padding: const EdgeInsets.all(10),
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.memory(r.overlay, width: 62, height: 78, fit: BoxFit.cover, gaplessPlayback: true),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(o.icon, size: 16, color: AppColors.gold),
                const SizedBox(width: 6),
                Text(o.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
              ]),
              const SizedBox(height: 4),
              Text(levelLabel(r.level), style: TextStyle(color: color, fontSize: 13.5)),
              const SizedBox(height: 2),
              Text(_fmt(entry.date), textDirection: TextDirection.ltr, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
            ]),
          ),
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: color, width: 2.5), color: color.withValues(alpha: .1)),
            child: Text('${r.total}', style: display(19, color: color)),
          ),
        ]),
      ),
    );
  }
}

/// أعمدة صغيرة بتوضح تطور النتائج من الأقدم للأحدث.
class _TrendCard extends StatelessWidget {
  final List<int> scores;
  const _TrendCard({required this.scores});

  @override
  Widget build(BuildContext context) {
    final last = scores.length > 10 ? scores.sublist(scores.length - 10) : scores;
    final avg = scores.reduce((a, b) => a + b) / scores.length;
    final best = scores.reduce((a, b) => a > b ? a : b);
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _Stat(label: 'المعدل', value: avg.round().toString()),
          const SizedBox(width: 24),
          _Stat(label: 'أعلى نتيجة', value: '$best'),
          const SizedBox(width: 24),
          _Stat(label: 'عدد التحليلات', value: '${scores.length}'),
        ]),
        const SizedBox(height: 16),
        SizedBox(
          height: 70,
          child: Row(
            textDirection: TextDirection.ltr,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, s) in last.indexed)
                SizedBox(
                  width: 26,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: s / 100),
                      duration: Duration(milliseconds: 600 + i * 60),
                      curve: Curves.easeOutCubic,
                      builder: (context, v, _) => FractionallySizedBox(
                        heightFactor: v.clamp(.04, 1),
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            color: i == last.length - 1 ? AppColors.gold : AppColors.teal.withValues(alpha: .55),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        const Text('آخر التحليلات، والذهبي هو الأحدث', style: TextStyle(color: AppColors.muted, fontSize: 12)),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label, value;
  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: display(22, weight: FontWeight.w700)),
        Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
      ]);
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 80),
        child: Column(children: [
          Icon(Icons.history_rounded, size: 64, color: AppColors.gold.withValues(alpha: .6)),
          const SizedBox(height: 14),
          Text('لسا ما في تحليلات', style: display(18)),
          const SizedBox(height: 6),
          const Text('أول ما تحلل مظهرك، رح تلاقي النتيجة هون.', style: TextStyle(color: AppColors.muted)),
        ]),
      );
}
