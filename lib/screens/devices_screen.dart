import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/app_models.dart';
import '../services/app_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/device_card.dart';
import '../widgets/device_editor_sheet.dart';

enum _DeviceFilter { all, online, blocked, unnamed }

class DevicesScreen extends StatefulWidget {
  const DevicesScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  _DeviceFilter _filter = _DeviceFilter.all;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<ManagedDevice> _filtered(List<ManagedDevice> all) {
    final q = _searchCtrl.text.trim().toLowerCase();
    return all.where((d) {
      if (_filter == _DeviceFilter.online && (!d.isOnline || d.isBlocked)) {
        return false;
      }
      if (_filter == _DeviceFilter.blocked && !d.isBlocked) return false;
      if (_filter == _DeviceFilter.unnamed && d.isNamed) return false;
      if (q.isEmpty) return true;
      return d.displayName.toLowerCase().contains(q) ||
          d.hostname.toLowerCase().contains(q) ||
          d.ip.toLowerCase().contains(q) ||
          d.mac.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _confirmToggleBlock(ManagedDevice device) async {
    final willBlock = !device.isBlocked;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(willBlock ? 'تأكيد حظر الجهاز' : 'تأكيد فك الحظر'),
        content: Text(
          willBlock
              ? 'هل تريد حظر "${device.displayName}" (${device.mac}) من الاتصال بالراوتر؟'
              : 'هل تريد فك الحظر عن "${device.displayName}" (${device.mac})؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor:
                  willBlock ? AppColors.crimson : AppColors.emerald,
              foregroundColor:
                  willBlock ? Colors.white : const Color(0xFF042117),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(willBlock ? 'حظر الآن' : 'فك الحظر'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final result = await widget.controller.toggleBlockDevice(device);
    if (!mounted) return;

    if (result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message)),
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('معلومة مهمة عن الحظر'),
        content: Text(result.message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('حسناً'),
          ),
          if (result.needsWebFallback)
            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: device.mac));
                final uri = Uri.parse(
                  widget.controller.settings.normalizedRouterUrl,
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              },
              icon: const Icon(Icons.open_in_browser_rounded, size: 18),
              label: const Text('نسخ MAC وفتح الراوتر'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.controller.devices;
    final list = _filtered(all);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return RefreshIndicator(
      color: AppColors.emerald,
      onRefresh: widget.controller.refreshRouter,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'ابحث بالاسم أو الـ IP أو الماك...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _searchCtrl.text.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() {});
                                  },
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: 'إضافة جهاز يدوي',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.emerald,
                        foregroundColor: const Color(0xFF042117),
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: () {
                        DeviceEditorSheet.show(
                          context,
                          onSave: widget.controller.upsertDevice,
                        );
                      },
                      icon: const Icon(Icons.person_add_alt_1_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterChip(
                        label: 'الكل (${all.length})',
                        selected: _filter == _DeviceFilter.all,
                        onTap: () => setState(() => _filter = _DeviceFilter.all),
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        label: 'متصل الآن (${widget.controller.onlineCount})',
                        selected: _filter == _DeviceFilter.online,
                        color: AppColors.emerald,
                        onTap: () =>
                            setState(() => _filter = _DeviceFilter.online),
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        label: 'محظور (${widget.controller.blockedCount})',
                        selected: _filter == _DeviceFilter.blocked,
                        color: AppColors.crimson,
                        onTap: () =>
                            setState(() => _filter = _DeviceFilter.blocked),
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        label:
                            'غير مسمّى (${all.where((d) => !d.isNamed).length})',
                        selected: _filter == _DeviceFilter.unnamed,
                        color: AppColors.amber,
                        onTap: () =>
                            setState(() => _filter = _DeviceFilter.unnamed),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(28),
                    children: [
                      const SizedBox(height: 40),
                      Icon(
                        Icons.devices_rounded,
                        size: 56,
                        color: isDark ? Colors.white24 : Colors.black26,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'مفيش أجهزة مطابقة للعرض دلوقتي',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.controller.status.isReachable
                            ? 'اسحب لتحديث قائمة الأجهزة من الراوتر أو أضف جهاز يدوياً.'
                            : 'اتصل بواي فاي راوتر K20 لسحب الأجهزة تلقائياً، أو جرّب الوضع التجريبي من الرئيسية.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: isDark
                              ? Colors.white60
                              : const Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Center(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            DeviceEditorSheet.show(
                              context,
                              onSave: widget.controller.upsertDevice,
                            );
                          },
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('إضافة جهاز بالماك يدوياً'),
                        ),
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, idx) {
                      final device = list[idx];
                      return DeviceCard(
                        device: device,
                        onToggleBlock: () => _confirmToggleBlock(device),
                        onEdit: () {
                          DeviceEditorSheet.show(
                            context,
                            existing: device,
                            onSave: widget.controller.upsertDevice,
                            onDelete: () =>
                                widget.controller.deleteDevice(device.mac),
                          );
                        },
                        onQuickAddUsage: (delta) {
                          widget.controller.addMemberUsage(device.mac, delta);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'تم تسجيل +$delta جيجا على ${device.displayName}',
                              ),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.color = AppColors.cyan,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ChoiceChip(
      selected: selected,
      onSelected: (_) => onTap(),
      label: Text(label),
      selectedColor: color.withValues(alpha: 0.2),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected
            ? color
            : (isDark ? Colors.white70 : const Color(0xFF334155)),
      ),
    );
  }
}
