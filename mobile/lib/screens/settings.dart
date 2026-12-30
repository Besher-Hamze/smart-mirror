import 'package:flutter/material.dart';

import '../api.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _store = Store.instance;
  late final _url = TextEditingController(text: _store.serverUrl);
  bool? _test;
  bool _testing = false;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    await _store.setServerUrl(_url.text);
    setState(() {
      _testing = true;
      _test = null;
    });
    final ok = await Api.health(_store.serverUrl);
    if (mounted) {
      setState(() {
        _testing = false;
        _test = ok;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Text('الإعدادات', style: display(26, weight: FontWeight.w700)),
          const SectionTitle('عنوان الخادم', Icons.dns_rounded),
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                controller: _url,
                textDirection: TextDirection.ltr,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(hintText: 'http://192.168.1.5:8000', prefixIcon: Icon(Icons.link_rounded)),
                onSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _testing ? null : _save,
                    icon: _testing
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.wifi_tethering_rounded),
                    label: const Text('حفظ واختبار الاتصال'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  ),
                ),
              ]),
              if (_test != null) ...[
                const SizedBox(height: 10),
                Row(children: [
                  Icon(_test! ? Icons.check_circle_rounded : Icons.error_rounded, color: _test! ? AppColors.good : AppColors.bad, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_test! ? 'تم الاتصال بالخادم' : 'لا يوجد اتصال. تأكد من تشغيل الخادم ومن اتصال الجهازين بالشبكة نفسها.',
                        style: TextStyle(color: _test! ? AppColors.good : AppColors.bad, fontSize: 14)),
                  ),
                ]),
              ],
              const SizedBox(height: 14),
              const _Help('١. شغّل على الحاسوب:', 'python server.py'),
              const _Help('٢. انسخ العنوان الذي يظهر وضعه في الحقل أعلاه. يجب أن يكون الهاتف والحاسوب على شبكة الواي فاي نفسها.', null),
              const _Help('على محاكي أندرويد:', 'http://10.0.2.2:8000'),
            ]),
          ),
          const SectionTitle('الصوت', Icons.record_voice_over_rounded),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: SwitchListTile(
              value: _store.autoSpeak,
              onChanged: _store.setAutoSpeak,
              activeThumbColor: Colors.white,
              activeTrackColor: AppColors.wine,
              title: const Text('قراءة النتيجة صوتياً تلقائياً'),
              subtitle: const Text('تنبيه صوتي بالنتيجة وأهم الاقتراحات قبل الخروج', style: TextStyle(color: AppColors.muted, fontSize: 13)),
            ),
          ),
          const SectionTitle('عن المشروع', Icons.info_rounded),
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$appName – $appTagline', style: display(16, height: 1.5)),
              const SizedBox(height: 4),
              const Text('نظام ذكي لفحص المظهر والتنبيه قبل مغادرة المنزل', style: TextStyle(color: AppColors.muted, fontSize: 13.5)),
              const SizedBox(height: 10),
              const _Info('الجامعة', 'جامعة إيبلا الخاصة · قسم المعلوماتية والاتصالات'),
              const _Info('إعداد', 'سعاد علي حاج حسين · ميس الريم أحمد المحمد'),
              const _Info('إشراف', 'د. يحيى فريد · د. فاطمة قداد'),
              const _Info('النماذج', 'SegFormer-B2 · CLIP ViT-B/32'),
            ]),
          ),
        ],
      ),
    );
  }
}

class _Help extends StatelessWidget {
  final String text;
  final String? code;
  const _Help(this.text, this.code);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(text, style: const TextStyle(color: AppColors.muted, fontSize: 13, height: 1.6)),
          if (code != null)
            Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .06), borderRadius: BorderRadius.circular(8)),
              child: Text(code!, textDirection: TextDirection.ltr, style: const TextStyle(fontFamily: 'monospace', fontSize: 13, color: AppColors.champagne)),
            ),
        ]),
      );
}

class _Info extends StatelessWidget {
  final String k, v;
  const _Info(this.k, this.v);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 72, child: Text(k, style: const TextStyle(color: AppColors.muted, fontSize: 13.5))),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 14, height: 1.5))),
        ]),
      );
}
