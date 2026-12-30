import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'result.dart';

const _steps = ['جارٍ تقسيم الجسم والملابس', 'جارٍ تحليل الألوان والبشرة', 'جارٍ فحص الشعر والحذاء', 'جارٍ حساب الدرجة'];

const _dailyTips = [
  'لون قوي واحد مع ألوان هادئة هو أسهل توازن: جرّب الكحلي أو البيج مع قطعة ملونة واحدة.',
  'الحذاء الحيادي (أسود، أبيض، بني) يناسب معظم الإطلالات.',
  'إذا كانت القطعتان العلوية والسفلية باللون نفسه، فاكسر اللون بسترة أو حزام.',
  'الألوان المتجاورة على دائرة الألوان، مثل الأزرق والسماوي، متناسقة دائماً.',
  'للحصول على صورة أوضح: قف في إضاءة طبيعية واحرص على ظهور جسمك كاملاً من الرأس إلى القدمين.',
  'للعمل والاجتماعات: قميص بلون هادئ مع بنطال قماشي كحلي أو رمادي.',
];

class HomeScreen extends StatefulWidget {
  final VoidCallback onOpenSettings;
  const HomeScreen({super.key, required this.onOpenSettings});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _store = Store.instance;
  Uint8List? _photo;
  String _occasion = occasions.first.name;
  String _hijab = 'auto';
  bool _busy = false;
  int _step = 0;
  Timer? _stepTimer;
  bool? _online;

  @override
  void initState() {
    super.initState();
    _checkServer();
    _store.addListener(_onStore);
  }

  @override
  void dispose() {
    _stepTimer?.cancel();
    _store.removeListener(_onStore);
    super.dispose();
  }

  String _lastUrl = '';
  void _onStore() {
    if (_store.serverUrl != _lastUrl) _checkServer();
  }

  Future<void> _checkServer() async {
    _lastUrl = _store.serverUrl;
    setState(() => _online = null);
    final ok = await Api.health(_store.serverUrl);
    if (mounted) setState(() => _online = ok);
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final x = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 88,
        preferredCameraDevice: CameraDevice.front,
      );
      if (x == null) return;
      final bytes = await x.readAsBytes();
      setState(() => _photo = bytes);
    } catch (_) {
      _snack('تعذّر فتح ${source == ImageSource.camera ? 'الكاميرا' : 'المعرض'}. تحقق من الأذونات.');
    }
  }

  Future<void> _useSample() async {
    final data = await rootBundle.load('assets/sample.jpg');
    setState(() => _photo = data.buffer.asUint8List());
  }

  Future<void> _analyze() async {
    final photo = _photo;
    if (photo == null) return;
    setState(() {
      _busy = true;
      _step = 0;
    });
    _stepTimer = Timer.periodic(const Duration(milliseconds: 1800), (_) {
      if (mounted) setState(() => _step = (_step + 1) % _steps.length);
    });
    try {
      final r = await Api.analyze(base: _store.serverUrl, image: photo, occasion: _occasion, hijab: _hijab);
      await _store.add(r);
      if (!mounted) return;
      setState(() => _online = true);
      await Navigator.of(context).push(resultRoute(r, photo: photo, speak: _store.autoSpeak));
    } on ApiException catch (e) {
      if (e.noPerson) {
        _stepTimer?.cancel();
        setState(() => _busy = false);
        await _showNoPerson(e.message);
      } else {
        _snack(e.message, settings: true);
        _checkServer();
      }
    } finally {
      _stepTimer?.cancel();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showNoPerson(String msg) => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          icon: const Icon(Icons.person_off_rounded, size: 46, color: AppColors.rose),
          title: Text(msg, textAlign: TextAlign.center, style: display(19)),
          content: const Text(
            'تأكد من وقوف الشخص أمام الكاميرا وظهور جسمه بوضوح، ثم حاول مرة أخرى.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, height: 1.6),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(c),
              style: FilledButton.styleFrom(backgroundColor: AppColors.wine, foregroundColor: Colors.white),
              child: const Text('حسناً'),
            ),
          ],
        ),
      );

  void _snack(String msg, {bool settings = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      action: settings ? SnackBarAction(label: 'الإعدادات', textColor: AppColors.rose, onPressed: widget.onOpenSettings) : null,
    ));
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'صباح الخير';
    if (h < 18) return 'طاب يومك';
    return 'مساء الخير';
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final frameW = (w - 40).clamp(220.0, 300.0);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_greeting, style: const TextStyle(color: AppColors.muted, fontSize: 14)),
              ShaderMask(
                shaderCallback: (r) => const LinearGradient(colors: [AppColors.rose, AppColors.champagne]).createShader(r),
                child: Text(appName, style: display(32, weight: FontWeight.w700, color: Colors.white, height: 1.25)),
              ),
              Text(appTagline, style: const TextStyle(color: AppColors.muted, fontSize: 13.5)),
            ]),
          ),
          _ServerPill(online: _online, onTap: widget.onOpenSettings, onRetry: _checkServer),
        ]),
        const SizedBox(height: 22),
        Center(
          child: Hero(
            tag: 'mirror',
            child: MirrorFrame(
              width: frameW,
              height: frameW * 1.36,
              child: Stack(fit: StackFit.expand, children: [
                if (_photo != null) Image.memory(_photo!, fit: BoxFit.cover) else const _EmptyMirror(),
                if (_busy) const ScanOverlay(),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: _busy
              ? Row(
                  key: ValueKey(_step),
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.auto_awesome_rounded, size: 18, color: AppColors.champagne),
                    const SizedBox(width: 8),
                    Text('${_steps[_step]}...', style: const TextStyle(color: AppColors.champagne, fontSize: 15)),
                  ],
                )
              : Row(key: const ValueKey('btns'), children: [
                  Expanded(child: _SourceButton(icon: Icons.photo_camera_rounded, label: 'الكاميرا', onTap: () => _pick(ImageSource.camera))),
                  const SizedBox(width: 10),
                  Expanded(child: _SourceButton(icon: Icons.photo_library_rounded, label: 'المعرض', onTap: () => _pick(ImageSource.gallery))),
                ]),
        ),
        if (!_busy)
          Center(
            child: TextButton.icon(
              onPressed: _useSample,
              icon: const Icon(Icons.image_outlined, size: 18),
              label: const Text('جرّب بصورة نموذجية'),
              style: TextButton.styleFrom(foregroundColor: AppColors.muted),
            ),
          ),
        const SectionTitle('إلى أين تذهب؟', Icons.place_rounded),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.05,
          children: [
            for (final o in occasions)
              _OccasionTile(occasion: o, selected: o.name == _occasion, onTap: _busy ? null : () => setState(() => _occasion = o.name)),
          ],
        ),
        const SectionTitle('هل يوجد حجاب؟', Icons.face_retouching_natural_rounded),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'auto', label: Text('تلقائي'), icon: Icon(Icons.auto_mode_rounded)),
            ButtonSegment(value: 'yes', label: Text('نعم')),
            ButtonSegment(value: 'no', label: Text('لا')),
          ],
          selected: {_hijab},
          showSelectedIcon: false,
          onSelectionChanged: _busy ? null : (s) => setState(() => _hijab = s.first),
          style: SegmentedButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: .04),
            foregroundColor: AppColors.muted,
            selectedBackgroundColor: AppColors.wine.withValues(alpha: .55),
            selectedForegroundColor: Colors.white,
            side: const BorderSide(color: AppColors.line),
            minimumSize: const Size.fromHeight(48),
          ),
        ),
        const SizedBox(height: 26),
        PrimaryButton(
          label: _photo == null ? 'اختر صورة أولاً' : 'حلّل مظهري',
          icon: Icons.auto_awesome_rounded,
          busy: _busy,
          onPressed: _photo == null ? null : _analyze,
        ),
        const SizedBox(height: 22),
        GlassCard(
          tint: AppColors.rose,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.lightbulb_rounded, color: AppColors.rose),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('نصيحة اليوم', style: display(15, color: AppColors.rose)),
                const SizedBox(height: 4),
                Text(_dailyTips[DateTime.now().difference(DateTime(2026)).inDays % _dailyTips.length],
                    style: const TextStyle(height: 1.6, fontSize: 14.5)),
              ]),
            ),
          ]),
        ),
      ],
    );
  }
}

class _EmptyMirror extends StatelessWidget {
  const _EmptyMirror();
  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned(
          top: 60,
          right: 50,
          child: Transform.rotate(
            angle: .32,
            child: Container(width: 26, height: 150, decoration: BoxDecoration(color: Colors.white.withValues(alpha: .06), borderRadius: BorderRadius.circular(14))),
          ),
        ),
        Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.accessibility_new_rounded, size: 64, color: AppColors.rose.withValues(alpha: .7)),
            const SizedBox(height: 12),
            Text('التقط صورة كاملة من الرأس إلى القدمين', textAlign: TextAlign.center, style: display(15.5)),
            const SizedBox(height: 4),
            const Text('أو اختر صورة من المعرض', style: TextStyle(color: AppColors.muted, fontSize: 13.5)),
          ]),
        ),
      ]);
}

class _SourceButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _SourceButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 20),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.text,
          side: const BorderSide(color: AppColors.line),
          backgroundColor: Colors.white.withValues(alpha: .04),
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      );
}

class _OccasionTile extends StatelessWidget {
  final Occasion occasion;
  final bool selected;
  final VoidCallback? onTap;
  const _OccasionTile({required this.occasion, required this.selected, this.onTap});

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: selected ? AppColors.wine.withValues(alpha: .45) : Colors.white.withValues(alpha: .04),
          border: Border.all(color: selected ? AppColors.rose : AppColors.line, width: selected ? 1.6 : 1),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(occasion.icon, color: selected ? AppColors.rose : AppColors.muted, size: 28),
              const SizedBox(height: 8),
              Text(occasion.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.5, fontWeight: selected ? FontWeight.w600 : FontWeight.w400, color: selected ? AppColors.text : AppColors.muted)),
            ]),
          ),
        ),
      );
}

class _ServerPill extends StatelessWidget {
  final bool? online;
  final VoidCallback onTap, onRetry;
  const _ServerPill({required this.online, required this.onTap, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final (color, text) = switch (online) {
      null => (AppColors.muted, 'جارٍ الاتصال'),
      true => (AppColors.good, 'متصل'),
      false => (AppColors.bad, 'غير متصل'),
    };
    return InkWell(
      borderRadius: BorderRadius.circular(99),
      onTap: online == false ? onTap : onRetry,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          color: color.withValues(alpha: .12),
          border: Border.all(color: color.withValues(alpha: .4)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
          const SizedBox(width: 7),
          Text(text, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}
