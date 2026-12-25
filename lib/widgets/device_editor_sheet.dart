import 'package:material_ui/material_ui.dart';
import '../models/app_models.dart';
import '../theme/app_theme.dart';
import 'device_card.dart';

class DeviceEditorSheet extends StatefulWidget {
  const DeviceEditorSheet({
    super.key,
    this.existing,
    required this.onSave,
    this.onDelete,
  });

  final ManagedDevice? existing;
  final ValueChanged<ManagedDevice> onSave;
  final VoidCallback? onDelete;

  static Future<void> show(
    BuildContext context, {
    ManagedDevice? existing,
    required ValueChanged<ManagedDevice> onSave,
    VoidCallback? onDelete,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => DeviceEditorSheet(
        existing: existing,
        onSave: onSave,
        onDelete: onDelete,
      ),
    );
  }

  @override
  State<DeviceEditorSheet> createState() => _DeviceEditorSheetState();
}

class _DeviceEditorSheetState extends State<DeviceEditorSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _macCtrl;
  late final TextEditingController _quotaCtrl;
  late final TextEditingController _usedCtrl;
  late final TextEditingController _notesCtrl;
  late DeviceType _type;
  late bool _isBlocked;
  String? _macError;

  bool get _isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.customName ?? '');
    _macCtrl = TextEditingController(text: e?.mac ?? '');
    _quotaCtrl = TextEditingController(
      text: e != null && e.quotaGb > 0 ? e.quotaGb.toStringAsFixed(1) : '',
    );
    _usedCtrl = TextEditingController(
      text: e != null && e.usedGb > 0 ? e.usedGb.toStringAsFixed(1) : '',
    );
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _type = e?.type ?? DeviceType.phone;
    _isBlocked = e?.isBlocked ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _macCtrl.dispose();
    _quotaCtrl.dispose();
    _usedCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _addUsed(double delta) {
    final current = double.tryParse(_usedCtrl.text.trim()) ?? 0.0;
    final next = (current + delta).clamp(0.0, 9999.0);
    setState(() {
      _usedCtrl.text = next == 0 ? '' : next.toStringAsFixed(1);
    });
  }

  void _save() {
    final rawMac = ManagedDevice.normalizeMac(_macCtrl.text);
    final macValid = RegExp(r'^([0-9A-F]{2}:){5}[0-9A-F]{2}$').hasMatch(rawMac);
    if (!macValid) {
      setState(() {
        _macError = 'اكتب عنوان MAC صحيح مثل: AA:BB:CC:11:22:33';
      });
      return;
    }

    final quota = (double.tryParse(_quotaCtrl.text.trim()) ?? 0.0).clamp(0.0, 5000.0);
    final used = (double.tryParse(_usedCtrl.text.trim()) ?? 0.0).clamp(0.0, 5000.0);

    final result = (widget.existing ?? ManagedDevice(mac: rawMac, isManual: true))
        .copyWith(
      mac: rawMac,
      customName: _nameCtrl.text.trim(),
      type: _type,
      quotaGb: quota,
      usedGb: used,
      notes: _notesCtrl.text.trim(),
      isBlocked: _isBlocked,
    );

    widget.onSave(result);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 12, 18, bottomInset + 18),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  _isNew ? 'إضافة جهاز جديد' : 'تعديل بيانات وحصة الجهاز',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                if (!_isNew && widget.onDelete != null)
                  IconButton(
                    tooltip: 'حذف الجهاز من القائمة',
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onDelete!();
                    },
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.crimson,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'اسم المستخدم أو الجهاز',
                hintText: 'مثلاً: تليفون أحمد / شاشة الصالة',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _macCtrl,
              enabled: _isNew,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                labelText: 'عنوان الماك (MAC Address)',
                hintText: 'AA:BB:CC:11:22:33',
                errorText: _macError,
                prefixIcon: const Icon(Icons.memory_rounded),
              ),
              onChanged: (_) {
                if (_macError != null) setState(() => _macError = null);
              },
            ),
            const SizedBox(height: 14),
            const Text(
              'نوع الجهاز',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: DeviceType.values.map((t) {
                final selected = _type == t;
                return ChoiceChip(
                  selected: selected,
                  label: Text(t.labelAr),
                  avatar: Icon(deviceTypeIcon(t), size: 17),
                  onSelected: (_) => setState(() => _type = t),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _quotaCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'الحصة الشهرية (جيجا)',
                      hintText: 'مثلاً 40',
                      prefixIcon: Icon(Icons.pie_chart_outline_rounded),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _usedCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'المستهلك المسجّل (جيجا)',
                      hintText: 'مثلاً 12.5',
                      prefixIcon: Icon(Icons.data_usage_rounded),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ActionChip(
                  label: const Text('+0.5 GB'),
                  onPressed: () => _addUsed(0.5),
                ),
                ActionChip(
                  label: const Text('+1 GB'),
                  onPressed: () => _addUsed(1),
                ),
                ActionChip(
                  label: const Text('+5 GB'),
                  onPressed: () => _addUsed(5),
                ),
                ActionChip(
                  label: const Text('تصفير'),
                  onPressed: () => setState(() => _usedCtrl.text = ''),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'ملاحظات (اختياري)',
                hintText: 'مثلاً: ميعاد الفصل بعد الساعة 12 بالليل',
                prefixIcon: Icon(Icons.notes_rounded),
              ),
            ),
            const SizedBox(height: 10),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('قائمة الحظر'),
              subtitle: const Text('تحديد الجهاز كمحظور في القائمة المحلية'),
              value: _isBlocked,
              onChanged: (v) => setState(() => _isBlocked = v),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check_rounded),
              label: const Text('حفظ التغييرات'),
            ),
          ],
        ),
      ),
    );
  }
}
