import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/app_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _urlCtrl;
  late final TextEditingController _passCtrl;
  late final TextEditingController _pkgCtrl;
  bool _obscurePass = true;
  bool _testingLogin = false;
  bool _runningDiag = false;
  String? _diagReport;

  @override
  void initState() {
    super.initState();
    final s = widget.controller.settings;
    _urlCtrl = TextEditingController(text: s.routerUrl);
    _passCtrl = TextEditingController(text: s.routerPassword);
    _pkgCtrl = TextEditingController(text: s.packageGb.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _passCtrl.dispose();
    _pkgCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveRouterSettings() async {
    final pkg = (double.tryParse(_pkgCtrl.text.trim()) ?? 225.0)
        .clamp(1.0, 5000.0);
    await widget.controller.updateSettings(
      widget.controller.settings.copyWith(
        routerUrl: _urlCtrl.text.trim(),
        routerPassword: _passCtrl.text,
        packageGb: pkg,
      ),
      refresh: true,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حفظ الإعدادات وتحديث الحالة ✅')),
    );
  }

  Future<void> _testLogin() async {
    await _saveRouterSettings();
    setState(() => _testingLogin = true);
    try {
      final res = await widget.controller.testLogin();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.message),
          duration: const Duration(seconds: 4),
          backgroundColor: res.success ? AppColors.emeraldDark : AppColors.crimson,
        ),
      );
    } finally {
      if (mounted) setState(() => _testingLogin = false);
    }
  }

  Future<void> _runDiagnostics() async {
    setState(() => _runningDiag = true);
    try {
      final report = await widget.controller.runDiagnostics();
      if (!mounted) return;
      setState(() => _diagReport = report);
    } finally {
      if (mounted) setState(() => _runningDiag = false);
    }
  }

  Future<void> _confirmReboot() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إعادة تشغيل الراوتر؟'),
        content: const Text(
          'هيفصل الإنترنت عن كل الأجهزة لمدة دقيقة تقريباً لحد ما راوتر ZTE K20 يفتح تاني.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.crimson,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('إعادة التشغيل'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final res = await widget.controller.rebootRouter();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(res.message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.controller.settings;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        // Package Settings Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SectionHeader(
                  icon: Icons.data_saver_on_rounded,
                  title: 'إعدادات الباقة ودورة التجديد',
                  color: AppColors.emerald,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _pkgCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'سعة الباقة (جيجا)',
                          hintText: '225',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: s.renewalDay.clamp(1, 28),
                        decoration: const InputDecoration(
                          labelText: 'يوم التجديد شهرياً',
                        ),
                        items: List.generate(
                          28,
                          (i) => DropdownMenuItem(
                            value: i + 1,
                            child: Text('يوم ${i + 1}'),
                          ),
                        ),
                        onChanged: (day) {
                          if (day == null) return;
                          widget.controller.updateSettings(
                            s.copyWith(renewalDay: day),
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'تنبيه قرب انتهاء الباقة عند: ${s.alertPercent}%',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                Slider(
                  value: s.alertPercent.toDouble(),
                  min: 50,
                  max: 95,
                  divisions: 9,
                  label: '${s.alertPercent}%',
                  onChanged: (v) {
                    widget.controller.updateSettings(
                      s.copyWith(alertPercent: v.round()),
                    );
                  },
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('حساب عشري (مثل اتصالات)'),
                  subtitle: const Text(
                    '1 جيجا = 1000 ميجا لتقليل الفرق مع أبلكيشن My e&',
                    style: TextStyle(fontSize: 11.5),
                  ),
                  value: s.useDecimalGb,
                  onChanged: (v) => widget.controller.updateSettings(
                    s.copyWith(useDecimalGb: v),
                  ),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تصفير تلقائي يوم التجديد'),
                  subtitle: Text(
                    'تصفير العداد تلقائياً عند دخول يوم ${s.renewalDay} من كل شهر',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  value: s.autoResetOnRenewal,
                  onChanged: (v) => widget.controller.updateSettings(
                    s.copyWith(autoResetOnRenewal: v),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Router Connection Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SectionHeader(
                  icon: Icons.router_rounded,
                  title: 'اتصال راوتر ZTE K20',
                  color: AppColors.cyan,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _urlCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'عنوان صفحة الراوتر',
                    hintText: 'http://192.168.0.1',
                    prefixIcon: Icon(Icons.link_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _passCtrl,
                  obscureText: _obscurePass,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: 'باسورد إعدادات الراوتر (الأدمن)',
                    hintText: 'المكتوب على الاستيكر لو ما غيرتوش',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePass
                            ? Icons.visibility_rounded
                            : Icons.visibility_off_rounded,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePass = !_obscurePass),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<AuthMode>(
                  initialValue: s.authMode,
                  decoration: const InputDecoration(
                    labelText: 'نمط تشفير تسجيل الدخول',
                  ),
                  items: AuthMode.values
                      .map((m) => DropdownMenuItem(
                            value: m,
                            child: Text(m.labelAr),
                          ))
                      .toList(),
                  onChanged: (m) {
                    if (m == null) return;
                    widget.controller.updateSettings(s.copyWith(authMode: m));
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  'ملاحظة أمان: يُحفظ الباسورد على موبايلك فقط. راوترات ZTE بتقفل الدخول 5 دقائق بعد 5 محاولات خاطئة.',
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark ? Colors.white54 : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _saveRouterSettings,
                        icon: const Icon(Icons.save_rounded, size: 18),
                        label: const Text('حفظ واتصال'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _testingLogin ? null : _testLogin,
                      icon: _testingLogin
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.verified_user_outlined, size: 18),
                      label: const Text('اختبار الدخول'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final uri = Uri.parse(s.normalizedRouterUrl);
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        },
                        icon: const Icon(Icons.open_in_browser_rounded, size: 18),
                        label: const Text('فتح صفحة الراوتر'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.crimson,
                      ),
                      onPressed: _confirmReboot,
                      icon: const Icon(Icons.power_settings_new_rounded, size: 18),
                      label: const Text('إعادة تشغيل'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Diagnostics Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SectionHeader(
                  icon: Icons.troubleshoot_rounded,
                  title: 'أداة فحص توافق سوفتوير الراوتر',
                  color: AppColors.amber,
                ),
                const SizedBox(height: 6),
                Text(
                  'لو الحظر التلقائي أو عداد الراوتر احتاج تظبيط لنسخة سوفتوير اتصالات على راوترك، اضغط فحص وانسخ التقرير (بدون باسورد) وابعتهولي.',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white60 : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.amber,
                          foregroundColor: const Color(0xFF1F1602),
                        ),
                        onPressed: _runningDiag ? null : _runDiagnostics,
                        icon: _runningDiag
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.radar_rounded, size: 18),
                        label: const Text('فحص الراوتر الآن'),
                      ),
                    ),
                    if (_diagReport != null) ...[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: _diagReport!));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('تم نسخ تقرير الفحص ✅'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: const Text('نسخ'),
                      ),
                    ],
                  ],
                ),
                if (_diagReport != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(maxHeight: 220),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        _diagReport!,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Appearance & Demo Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  secondary: Icon(
                    s.isDarkMode
                        ? Icons.dark_mode_rounded
                        : Icons.light_mode_rounded,
                    color: AppColors.violet,
                  ),
                  title: const Text('المظهر الداكن'),
                  value: s.isDarkMode,
                  onChanged: (v) => widget.controller.updateSettings(
                    s.copyWith(isDarkMode: v),
                  ),
                ),
                const Divider(),
                SwitchListTile.adaptive(
                  secondary: const Icon(
                    Icons.science_rounded,
                    color: AppColors.cyan,
                  ),
                  title: const Text('الوضع التجريبي (معاينة البيانات)'),
                  subtitle: const Text(
                    'يعرض أرقام وأجهزة تجريبية لو مش متصل بالراوتر الآن',
                    style: TextStyle(fontSize: 11.5),
                  ),
                  value: s.demoMode,
                  onChanged: (v) => widget.controller.toggleDemoMode(v),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            'راوتر K20 — متحكم الباقة • الإصدار 1.0.0',
            style: TextStyle(
              fontSize: 11.5,
              color: isDark ? Colors.white38 : const Color(0xFF94A3B8),
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.color,
  });

  final IconData icon;
  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 19),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}
