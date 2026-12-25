import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/app_models.dart';
import '../theme/app_theme.dart';

IconData deviceTypeIcon(DeviceType type) {
  switch (type) {
    case DeviceType.phone:
      return Icons.smartphone_rounded;
    case DeviceType.tv:
      return Icons.tv_rounded;
    case DeviceType.laptop:
      return Icons.laptop_mac_rounded;
    case DeviceType.tablet:
      return Icons.tablet_mac_rounded;
    case DeviceType.camera:
      return Icons.videocam_rounded;
    case DeviceType.other:
      return Icons.devices_other_rounded;
  }
}

class DeviceCard extends StatelessWidget {
  const DeviceCard({
    super.key,
    required this.device,
    required this.onToggleBlock,
    required this.onEdit,
    required this.onQuickAddUsage,
  });

  final ManagedDevice device;
  final VoidCallback onToggleBlock;
  final VoidCallback onEdit;
  final ValueChanged<double> onQuickAddUsage;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final statusColor = device.isBlocked
        ? AppColors.crimson
        : device.isOnline
            ? AppColors.emerald
            : (isDark ? Colors.white38 : const Color(0xFF94A3B8));
    final statusLabel = device.isBlocked
        ? 'محظور'
        : device.isOnline
            ? 'متصل الآن'
            : 'غير متصل';

    final quotaColor = device.isQuotaExceeded
        ? AppColors.crimson
        : device.isQuotaWarning
            ? AppColors.amber
            : AppColors.cyan;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Stack(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        deviceTypeIcon(device.type),
                        color: statusColor,
                        size: 24,
                      ),
                    ),
                    Positioned(
                      bottom: 2,
                      left: 2,
                      child: Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDark ? AppColors.darkSurface : Colors.white,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              device.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              statusLabel,
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 10,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (device.ip.isNotEmpty)
                            Text(
                              device.ip,
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isDark
                                    ? Colors.white60
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          InkWell(
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: device.mac));
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('تم نسخ الماك: ${device.mac}'),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            },
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 1),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    device.mac,
                                    textDirection: TextDirection.ltr,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontFamily: 'monospace',
                                      color: isDark
                                          ? Colors.white54
                                          : const Color(0xFF64748B),
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  Icon(
                                    Icons.copy_rounded,
                                    size: 12,
                                    color: isDark
                                        ? Colors.white38
                                        : const Color(0xFF94A3B8),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (device.quotaGb > 0 || device.usedGb > 0) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    device.quotaGb > 0
                        ? 'الحصة (متابعة يدوية): ${formatGb(device.usedGb)} / ${formatGb(device.quotaGb)} جيجا'
                        : 'استهلاك مسجّل: ${formatGb(device.usedGb)} جيجا',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: device.isQuotaExceeded
                          ? AppColors.crimson
                          : (isDark ? Colors.white70 : const Color(0xFF334155)),
                    ),
                  ),
                  if (device.quotaGb > 0)
                    Text(
                      device.isQuotaExceeded
                          ? 'تجاوز الحصة!'
                          : 'باقي ${formatGb(device.remainingQuotaGb)} جيجا',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: quotaColor,
                      ),
                    ),
                ],
              ),
              if (device.quotaGb > 0) ...[
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: device.quotaRatio.clamp(0.0, 1.0),
                    minHeight: 7,
                    backgroundColor: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.07),
                    color: quotaColor,
                  ),
                ),
              ],
            ],
            if (device.notes.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                device.notes,
                style: TextStyle(
                  fontSize: 11.5,
                  color: isDark ? Colors.white54 : const Color(0xFF64748B),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onToggleBlock,
                    style: FilledButton.styleFrom(
                      backgroundColor: device.isBlocked
                          ? AppColors.emerald
                          : AppColors.crimson.withValues(alpha: 0.16),
                      foregroundColor: device.isBlocked
                          ? const Color(0xFF042117)
                          : AppColors.crimson,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                    ),
                    icon: Icon(
                      device.isBlocked
                          ? Icons.lock_open_rounded
                          : Icons.block_rounded,
                      size: 17,
                    ),
                    label: Text(device.isBlocked ? 'فك الحظر' : 'حظر الجهاز'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: onEdit,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                  ),
                  icon: const Icon(Icons.edit_rounded, size: 17),
                  label: const Text('تعديل وحصة'),
                ),
                const SizedBox(width: 6),
                PopupMenuButton<double>(
                  tooltip: 'تسجيل استهلاك سريع',
                  onSelected: onQuickAddUsage,
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 0.5, child: Text('+ 0.5 جيجا')),
                    PopupMenuItem(value: 1, child: Text('+ 1 جيجا')),
                    PopupMenuItem(value: 2, child: Text('+ 2 جيجا')),
                    PopupMenuItem(value: 5, child: Text('+ 5 جيجا')),
                  ],
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder,
                      ),
                    ),
                    child: const Icon(Icons.add_chart_rounded, size: 18),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
