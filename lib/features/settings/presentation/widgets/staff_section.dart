import 'package:pos_app/features/staff/presentation/owner_pin_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/features/products/domain/products_provider.dart'
    show currencyFormatterProvider;
import 'package:pos_app/l10n/pos_locale.dart';
import 'package:pos_app/features/staff/domain/staff_service.dart';
import 'package:pos_app/shared/widgets/app_dialog.dart';

/// BLP-16 in Settings: the approval threshold (default 100 000, changeable)
/// and the staff list whose owner PIN gates a void or refund above it.
class StaffSection extends ConsumerStatefulWidget {
  const StaffSection({super.key});

  @override
  ConsumerState<StaffSection> createState() => _StaffSectionState();
}

class _StaffSectionState extends ConsumerState<StaffSection> {
  List<StaffData> _people = const [];
  double? _threshold;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = ref.read(databaseProvider);
    final people = await StaffService(db).all();
    final threshold = await ApprovalThreshold.read(db);
    if (!mounted) return;
    setState(() {
      _people = people;
      _threshold = threshold;
      _loading = false;
    });
  }

  Future<void> _editThreshold() async {
    if (!await authorizeSettings(context, ref.read(databaseProvider)) ||
        !mounted) {
      return;
    }
    final fmt = ref.read(currencyFormatterProvider);
    final ctrl = TextEditingController(
        text: (_threshold ?? kDefaultApprovalThreshold).toStringAsFixed(0));
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AppDialog(
        title: Text(posStrings.approvalThreshold),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(posStrings.approvalThresholdHelp),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('threshold-field'),
              controller: ctrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                prefixText: 'Rp ',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(posStrings.cancel)),
          FilledButton(
            key: const ValueKey('threshold-save'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(posStrings.save),
          ),
        ],
      ),
    );
    if (saved != true) return;
    final value = double.tryParse(ctrl.text.trim());
    if (!mounted || value == null || !value.isFinite || value < 0) return;
    final db = ref.read(databaseProvider);
    await ApprovalThreshold.write(db, value);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text('${posStrings.approvalThreshold}: ${fmt.format(value)}')));
      await _load();
    }
  }

  Future<void> _addPerson() async {
    final first = !_people.any((p) => p.isActive && p.role == kRoleOwner);
    final db = ref.read(databaseProvider);
    if (!await authorizeSettings(context, db, initialSetup: first) || !mounted) {
      return;
    }
    final nameCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    var role = first ? kRoleOwner : kRoleStaff;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AppDialog(
          title: Text(posStrings.addStaff),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const ValueKey('staff-name-field'),
                controller: nameCtrl,
                decoration: InputDecoration(
                    labelText: posStrings.name,
                    border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('staff-pin-field'),
                controller: pinCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(8),
                ],
                decoration: const InputDecoration(
                    labelText: 'PIN (4-8 angka)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              if (first)
                const Text(
                    'Akun pertama adalah pemilik. Simpan PIN dengan aman.')
              else
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                        value: kRoleStaff, label: Text(posStrings.staff)),
                    ButtonSegment(
                        value: kRoleOwner, label: Text(posStrings.owner)),
                  ],
                  selected: {role},
                  onSelectionChanged: (s) => setLocal(() => role = s.first),
                ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(posStrings.cancel)),
            FilledButton(
              key: const ValueKey('staff-save'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(posStrings.save),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    try {
      if (first && await StaffService(db).hasOwner()) return;
      await StaffService(db).add(
        name: nameCtrl.text,
        pin: pinCtrl.text,
        role: role,
      );
    } on ArgumentError catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('${e.message ?? e}')));
      }
      return;
    }
    await _load();
  }

  Future<void> _remove(StaffData person) async {
    if (person.role == kRoleOwner &&
        person.isActive &&
        _people.where((p) => p.isActive && p.role == kRoleOwner).length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Tambahkan pemilik lain sebelum menghapus pemilik terakhir.')));
      return;
    }
    if (!await authorizeSettings(context, ref.read(databaseProvider)) ||
        !mounted) {
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AppDialog(
        title: Text(posStrings.removeStaff),
        content: Text(person.name),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(posStrings.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(posStrings.delete439)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await StaffService(ref.read(databaseProvider)).remove(person.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final fmt = ref.watch(currencyFormatterProvider);
    final cs = Theme.of(context).colorScheme;
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          ListTile(
            key: const ValueKey('threshold-tile'),
            leading: const Icon(Icons.verified_user_outlined),
            title: Text(posStrings.approvalThreshold),
            subtitle: Text(fmt.format(_threshold ?? kDefaultApprovalThreshold)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: _editThreshold,
          ),
          const Divider(height: 1),
          for (final p in _people)
            ListTile(
              leading: Icon(p.role == kRoleOwner
                  ? Icons.shield_rounded
                  : Icons.person_outline_rounded),
              title: Text(p.name),
              subtitle: Text(
                  p.role == kRoleOwner ? posStrings.owner : posStrings.staff),
              trailing: IconButton(
                tooltip: posStrings.removeStaff,
                icon: Icon(Icons.delete_outline_rounded, color: cs.error),
                onPressed: () => _remove(p),
              ),
            ),
          ListTile(
            key: const ValueKey('staff-add-tile'),
            leading: const Icon(Icons.person_add_alt_1_rounded),
            title: Text(posStrings.addStaff),
            trailing: const Icon(Icons.add_rounded),
            onTap: _addPerson,
          ),
        ],
      ),
    );
  }
}
