import 'package:material_ui/material_ui.dart';
import '../models/app_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/quota_ring.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.controller,
    required this.onNavigateToTab,
  });

  final AppController controller;
  final ValueChanged<int> onNavigateToTab;

  Future<void> _showCalibrateDialog(BuildContext context) async {
    final info = controller.cycleInfo;
    final valueCtrl = TextEditingController(
      text: info.remainingGb.toStringAsFixed(1),
    );
    bool isRemaining = true;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setState) {
            return AlertDialog(
              title: const Text('مزامنة الباقة مع اتصالات (My e&)'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'اكتب الرقم الظاهر حالياً في تطبيق My e& عشان التطبيق يضبط العداد بالظبط ويحسب السحب الجديد من الراوتر تلقائياً.',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 14),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('المتبقي الآن')),
                      ButtonSegment(value: false, label: Text('المستهلك الآن')),
                    ],
                    selected: {isRemaining},
                    onSelectionChanged: (sel) {
                      setState(() {
                        isRemaining = sel.first;
                        valueCtrl.text = (isRemaining
                                ? info.remainingGb
                                : info.usedGb)
                            .toStringAsFixed(1);
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: valueCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: isRemaining
                          ? 'المتبقي بالجيجا (من ${info.packageGb.toStringAsFixed(0)})'
                          : 'المستهلك بالجيجا',
                      suffixText: 'جيجا',
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  onPressed: () async {
                    final parsed = double.tryParse(valueCtrl.text.trim());
                    if (parsed == null || parsed < 0) return;
                    Navigator.of(ctx).pop();
                    await controller.calibrateWithCarrier(
                      valueGb: parsed,
                      isRemainingValue: isRemaining,
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('تمت مزامنة رصيد الباقة بنجاح ✅'),
                        ),
                      );
                    }
                  },
                  child: const Text('حفظ المزامنة'),
                ),
              ],
            );
          },
        );
      },
    );
    valueCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final status = controller.status;
    final info = controller.cycleInfo;
    final settings = controller.settings;
    final allocated = controller.totalAllocatedQuotaGb;

    return RefreshIndicator(
      color: AppColors.emerald,
      onRefresh: controller.refreshRouter,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          if (controller.cycleChangedPendingPrompt)
            _CycleRolloverBanner(controller: controller),
          _ConnectionBanner(
            status: status,
            isRefreshing: controller.isRefreshing,
            routerUrl: settings.normalizedRouterUrl,
            onRefresh: controller.refreshRouter,
            onEnableDemo: () => controller.toggleDemoMode(true),
            onDisableDemo: () => controller.clearDemoDevicesAndReload(),
          ),
          const SizedBox(height: 14),
          // Hero Package Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'باقة ${info.packageGb.toStringAsFixed(0)} جيجا',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'الدورة: ${formatArabicDate(info.cycleStart)} ← ${formatArabicDate(info.cycleEnd)} (يوم ${settings.renewalDay})',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? Colors.white60
                                  : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.emerald.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'باقي ${info.daysRemaining} يوم',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.emerald,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  QuotaRing(
                    ratioUsed: info.usageRatio,
                    remainingGb: info.remainingGb,
                    packageGb: info.packageGb,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _MiniStatTile(
                        label: 'المستهلك',
                        value: '${formatGb(info.usedGb)} ج',
                        color: AppColors.cyan,
                      ),
                      const SizedBox(width: 8),
                      _MiniStatTile(
                        label: 'المسموح يومياً',
                        value: '${formatGb(info.dailyBudgetRemaining)} ج',
                        color: AppColors.emerald,
                      ),
                      const SizedBox(width: 8),
                      _MiniStatTile(
                        label: 'معدلك اليومي',
                        value: '${formatGb(info.currentDailyAvg)} ج',
                        color: info.isOverPace
                            ? AppColors.amber
                            : AppColors.violet,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _showCalibrateDialog(context),
                          icon: const Icon(Icons.sync_alt_rounded, size: 18),
                          label: const Text('مزامنة مع My e&'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: controller.isRefreshing
                            ? null
                            : controller.refreshRouter,
                        icon: controller.isRefreshing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('تحديث'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Smart Alert Banner
          if (info.isCritical || info.isAlert || info.isOverPace)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _AlertBox(
                color: info.isCritical ? AppColors.crimson : AppColors.amber,
                icon: info.isCritical
                    ? Icons.warning_amber_rounded
                    : Icons.speed_rounded,
                title: info.isCritical
                    ? 'تنبيه عاجل: الباقة قربت تخلص!'
                    : info.isAlert
                        ? 'عدّيت نسبة التنبيه (${settings.alertPercent}%)'
                        : 'معدل السحب أعلى من الطبيعي',
                subtitle: info.projectedDaysUntilEmpty != null &&
                        info.projectedDaysUntilEmpty! < info.daysRemaining
                    ? 'بالاستهلاك الحالي ممكن تخلص خلال حوالي ${info.projectedDaysUntilEmpty} يوم (قبل التجديد يوم ${settings.renewalDay}).'
                    : 'حافظ على معدل ~${formatGb(info.dailyBudgetRemaining)} جيجا في اليوم عشان تكفي لحد يوم ${settings.renewalDay}.',
              ),
            ),
          if (controller.quotaWarningCount > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _AlertBox(
                color: AppColors.amber,
                icon: Icons.person_off_rounded,
                title:
                    'فيه ${controller.quotaWarningCount} جهاز قرب يخلص أو خلّص حصته',
                subtitle: 'اضغط هنا لمراجعة الأجهزة وحظر أي جهاز تجاوز حصته.',
                onTap: () => onNavigateToTab(1),
              ),
            ),
          // Quick Grid Stats
          Row(
            children: [
              Expanded(
                child: _ActionStatCard(
                  icon: Icons.wifi_rounded,
                  color: AppColors.emerald,
                  title: 'أجهزة متصلة',
                  value: '${controller.onlineCount}',
                  subtitle: 'عرض والتحكم',
                  onTap: () => onNavigateToTab(1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionStatCard(
                  icon: Icons.block_rounded,
                  color: AppColors.crimson,
                  title: 'أجهزة محظورة',
                  value: '${controller.blockedCount}',
                  subtitle: 'إدارة الحظر',
                  onTap: () => onNavigateToTab(1),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _ActionStatCard(
                  icon: Icons.pie_chart_rounded,
                  color: AppColors.cyan,
                  title: 'الحصص الموزعة',
                  value: '${allocated.toStringAsFixed(0)} ج',
                  subtitle: 'من ${info.packageGb.toStringAsFixed(0)} جيجا',
                  onTap: () => onNavigateToTab(2),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionStatCard(
                  icon: Icons.calendar_month_rounded,
                  color: AppColors.violet,
                  title: 'يوم التجديد',
                  value: 'يوم ${settings.renewalDay}',
                  subtitle: 'تغيير الإعدادات',
                  onTap: () => onNavigateToTab(3),
                ),
              ),
            ],
          ),
          if (status.isReachable) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.router_rounded,
                            color: AppColors.cyan, size: 19),
                        const SizedBox(width: 8),
                        Text(
                          'حالة راوتر ${status.modelName}',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _MiniStatTile(
                          label: 'التحميل الآن',
                          value: formatSpeed(status.realtimeRxBps),
                          color: AppColors.emerald,
                        ),
                        const SizedBox(width: 8),
                        _MiniStatTile(
                          label: 'الرفع الآن',
                          value: formatSpeed(status.realtimeTxBps),
                          color: AppColors.cyan,
                        ),
                        const SizedBox(width: 8),
                        _MiniStatTile(
                          label: 'الإشارة',
                          value: status.networkType.isEmpty
                              ? '${status.signalBars}/5'
                              : '${status.networkType} • ${status.signalBars}/5',
                          color: AppColors.amber,
                        ),
                      ],
                    ),
                    if (status.totalRouterBytes > 0) ...[
                      const SizedBox(height: 10),
                      Text(
                        'قراءة عداد الراوتر الخام: ${formatGb(status.totalRouterBytes / settings.bytesPerGb)} جيجا '
                        '(${settings.useDecimalGb ? "حساب عشري مثل اتصالات" : "حساب ثنائي GiB"})',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isDark
                              ? Colors.white54
                              : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CycleRolloverBanner extends StatelessWidget {
  const _CycleRolloverBanner({required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.emerald.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.emerald.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '🎉 بدأ شهر جديد (يوم ${controller.settings.renewalDay})',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14.5,
              color: AppColors.emerald,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'تحب نصفّر عداد الباقة واستهلاك المستخدمين لبدء دورة جديدة؟',
            style: TextStyle(fontSize: 12.5),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              FilledButton(
                onPressed: () => controller.startNewCycle(),
                child: const Text('تصفير وبدء دورة جديدة'),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: controller.dismissCyclePrompt,
                child: const Text('لاحقاً'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ConnectionBanner extends StatelessWidget {
  const _ConnectionBanner({
    required this.status,
    required this.isRefreshing,
    required this.routerUrl,
    required this.onRefresh,
    required this.onEnableDemo,
    required this.onDisableDemo,
  });

  final RouterStatus status;
  final bool isRefreshing;
  final String routerUrl;
  final VoidCallback onRefresh;
  final VoidCallback onEnableDemo;
  final VoidCallback onDisableDemo;

  @override
  Widget build(BuildContext context) {
    if (status.isDemo) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.violet.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.violet.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            const Icon(Icons.science_rounded, color: AppColors.violet, size: 20),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'أنت الآن في الوضع التجريبي (بيانات توضيحية).',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              onPressed: onDisableDemo,
              child: const Text('اتصال حقيقي'),
            ),
          ],
        ),
      );
    }

    final connected = status.isReachable;
    final color = connected ? AppColors.emerald : AppColors.amber;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                connected ? Icons.check_circle_rounded : Icons.wifi_off_rounded,
                color: color,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  connected
                      ? 'متصل براوتر ZTE K20 ($routerUrl)'
                      : 'غير متصل بالراوتر حالياً',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
              if (isRefreshing)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          if (!connected) ...[
            const SizedBox(height: 5),
            Text(
              status.errorMessage.isNotEmpty
                  ? status.errorMessage
                  : 'اتصل بشبكة واي فاي الراوتر عشان تقرأ العداد وتتحكم في الأجهزة، أو جرّب الوضع التجريبي.',
              style: const TextStyle(fontSize: 11.5),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton.icon(
                  onPressed: onRefresh,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('إعادة المحاولة'),
                ),
                TextButton.icon(
                  onPressed: onEnableDemo,
                  icon: const Icon(Icons.visibility_rounded, size: 16),
                  label: const Text('عرض تجربة'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniStatTile extends StatelessWidget {
  const _MiniStatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurfaceAlt : AppColors.lightSurfaceAlt,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                color: isDark ? Colors.white60 : const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionStatCard extends StatelessWidget {
  const _ActionStatCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String value;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? Colors.white60 : const Color(0xFF64748B),
                      ),
                    ),
                    Text(
                      value,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AlertBox extends StatelessWidget {
  const _AlertBox({
    required this.color,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final Color color;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(Icons.chevron_left_rounded, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
