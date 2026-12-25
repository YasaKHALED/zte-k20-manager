import 'package:material_ui/material_ui.dart';
import '../models/app_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/device_card.dart';
import '../widgets/device_editor_sheet.dart';

class QuotasScreen extends StatelessWidget {
  const QuotasScreen({super.key, required this.controller});

  final AppController controller;

  Future<void> _confirmResetCycle(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('بدء دورة شهرية جديدة؟'),
        content: Text(
          'سيتم تصفير عداد الاستهلاك المسجّل لكل الأجهزة وبدء حساب جديد لدورة يوم ${controller.settings.renewalDay} في الشهر.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('تصفير وبدء جديد'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await controller.startNewCycle();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تصفير الدورة الشهرية بنجاح ✅')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final packageGb = controller.settings.packageGb;
    final activeDevices =
        controller.devices.where((d) => !d.isBlocked).toList();
    final allocated = controller.totalAllocatedQuotaGb;
    final unallocated = packageGb - allocated;
    final overAllocated = unallocated < 0;
    final trackedUsed = controller.totalTrackedMemberUsedGb;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        // Honest technical note
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: AppColors.cyan.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cyan.withValues(alpha: 0.3)),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded, color: AppColors.cyan, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'ملاحظة صريحة: راوتر ZTE K20 مبيحسبش سحب كل موبايل لوحده تلقائياً. الشاشة دي بتنظّم توزيع باقة الـ 225 جيجا على الأعضاء وتسمحلك تسجّل سحب كل واحد (مثلاً من إعدادات موبايله) وتعمله حظر بضغطة زر لو تجاوز حصته.',
                  style: TextStyle(fontSize: 12, height: 1.45),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Summary Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'توزيع الباقة الشهرية',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${allocated.toStringAsFixed(1)} / ${packageGb.toStringAsFixed(0)} جيجا',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: overAllocated
                            ? AppColors.crimson
                            : AppColors.emerald,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: (allocated / packageGb).clamp(0.0, 1.0),
                    minHeight: 11,
                    backgroundColor: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.07),
                    color: overAllocated
                        ? AppColors.crimson
                        : AppColors.emerald,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  overAllocated
                      ? '⚠️ مجموع الحصص أكبر من الباقة بـ ${(-unallocated).toStringAsFixed(1)} جيجا!'
                      : 'غير مخصص بعد: ${unallocated.toStringAsFixed(1)} جيجا • المسجّل للأعضاء: ${trackedUsed.toStringAsFixed(1)} جيجا',
                  style: TextStyle(
                    fontSize: 12,
                    color: overAllocated
                        ? AppColors.crimson
                        : (isDark ? Colors.white60 : const Color(0xFF64748B)),
                    fontWeight:
                        overAllocated ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: activeDevices.isEmpty
                            ? null
                            : () async {
                                await controller.distributeQuotasEqually();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'تم توزيع الباقة بالتساوي على الأجهزة النشطة.',
                                      ),
                                    ),
                                  );
                                }
                              },
                        icon: const Icon(Icons.balance_rounded, size: 18),
                        label: const Text('توزيع بالتساوي'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => _confirmResetCycle(context),
                      icon: const Icon(Icons.restart_alt_rounded, size: 18),
                      label: const Text('تصفير الدورة'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (activeDevices.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Text(
                    'مفيش أجهزة مضافة حالياً',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'اتصل بالراوتر أو أضف أجهزة الأشخاص عشان تحدد لكل واحد حصته من الـ 225 جيجا.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () {
                      DeviceEditorSheet.show(
                        context,
                        onSave: controller.upsertDevice,
                      );
                    },
                    icon: const Icon(Icons.person_add_alt_1_rounded),
                    label: const Text('إضافة مستخدم'),
                  ),
                ],
              ),
            ),
          )
        else
          ...activeDevices.map((device) {
            final color = device.isQuotaExceeded
                ? AppColors.crimson
                : device.isQuotaWarning
                    ? AppColors.amber
                    : AppColors.emerald;
            final maxSlider = packageGb.clamp(10.0, 500.0);

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            deviceTypeIcon(device.type),
                            color: color,
                            size: 22,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              device.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            'الحصة: ${device.quotaGb.toStringAsFixed(1)} ج',
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: device.quotaGb.clamp(0.0, maxSlider),
                        min: 0,
                        max: maxSlider,
                        divisions: (maxSlider * 2).round().clamp(10, 450),
                        activeColor: color,
                        onChanged: (val) {
                          final rounded = (val * 2).round() / 2;
                          controller.setMemberQuota(device.mac, rounded);
                        },
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'المستهلك المسجّل: ${formatGb(device.usedGb)} جيجا',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? Colors.white70
                                  : const Color(0xFF334155),
                            ),
                          ),
                          if (device.quotaGb > 0)
                            Text(
                              device.isQuotaExceeded
                                  ? 'تجاوز الحصة!'
                                  : 'متبقي ${formatGb(device.remainingQuotaGb)} ج',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: color,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ActionChip(
                            label: const Text('+0.5 ج'),
                            onPressed: () =>
                                controller.addMemberUsage(device.mac, 0.5),
                          ),
                          ActionChip(
                            label: const Text('+1 ج'),
                            onPressed: () =>
                                controller.addMemberUsage(device.mac, 1),
                          ),
                          ActionChip(
                            label: const Text('+5 ج'),
                            onPressed: () =>
                                controller.addMemberUsage(device.mac, 5),
                          ),
                          if (device.isQuotaExceeded)
                            ActionChip(
                              backgroundColor:
                                  AppColors.crimson.withValues(alpha: 0.16),
                              label: const Text(
                                'حظر الآن',
                                style: TextStyle(
                                  color: AppColors.crimson,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              avatar: const Icon(
                                Icons.block_rounded,
                                size: 16,
                                color: AppColors.crimson,
                              ),
                              onPressed: () async {
                                final res =
                                    await controller.toggleBlockDevice(device);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(res.message)),
                                  );
                                }
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}
