import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/compliance/disclaimer_banner.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/design_tokens.dart';
import '../../about/presentation/state_placeholder_screens.dart';
import '../../points/data/points_providers.dart';
import '../data/posko_providers.dart';
import '../domain/posko_models.dart';

/// Layar Posko: Logistik dan Jadwal Piket (`08-Posko`).
class PoskoScreen extends ConsumerStatefulWidget {
  const PoskoScreen({super.key});

  @override
  ConsumerState<PoskoScreen> createState() => _PoskoScreenState();
}

class _PoskoScreenState extends ConsumerState<PoskoScreen> {
  String _selectedPoskoId = kDefaultPoskoId;

  @override
  Widget build(BuildContext context) {
    final pointsAsync = ref.watch(assemblyPointsProvider);
    final points = pointsAsync.value?.items ?? const [];

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Posko & Logistik'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.inventory_2_outlined), text: 'Logistik'),
              Tab(icon: Icon(Icons.schedule_outlined), text: 'Jadwal Piket'),
            ],
          ),
        ),
        body: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.s3,
                AppSpacing.s2,
                AppSpacing.s3,
                AppSpacing.s1,
              ),
              child: DisclaimerBanner(compact: true),
            ),
            if (points.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s4,
                  vertical: AppSpacing.s1,
                ),
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: points.any((p) => p.id == _selectedPoskoId)
                      ? _selectedPoskoId
                      : points.first.id,
                  decoration: const InputDecoration(
                    labelText: 'Pilih Posko / Titik Kumpul',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: points
                      .map(
                        (p) => DropdownMenuItem(
                          value: p.id,
                          child: Text(p.name),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedPoskoId = val);
                  },
                ),
              ),
            Expanded(
              child: TabBarView(
                children: [
                  _LogisticsTab(poskoId: _selectedPoskoId),
                  _ShiftsTab(poskoId: _selectedPoskoId),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LogisticsTab extends ConsumerStatefulWidget {
  const _LogisticsTab({required this.poskoId});

  final String poskoId;

  @override
  ConsumerState<_LogisticsTab> createState() => _LogisticsTabState();
}

class _LogisticsTabState extends ConsumerState<_LogisticsTab> {
  bool _saving = false;

  Future<void> _saveItems(List<PoskoLogisticItem> updated) async {
    setState(() => _saving = true);
    try {
      await ref
          .read(poskoRepositoryProvider)
          .updateLogistics(widget.poskoId, updated);
      ref.invalidate(poskoLogisticsProvider(widget.poskoId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data logistik posko berhasil disimpan.')),
        );
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiException.fromError(err).userFriendlyMessage)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openItemDialog(
    List<PoskoLogisticItem> current, {
    int? editIndex,
  }) async {
    final existing = editIndex != null ? current[editIndex] : null;
    final result = await showDialog<PoskoLogisticItem>(
      context: context,
      builder: (context) => _LogisticItemDialog(existing: existing),
    );
    if (result == null) return;
    final next = List<PoskoLogisticItem>.from(current);
    if (editIndex != null) {
      next[editIndex] = result;
    } else {
      next.add(result);
    }
    await _saveItems(next);
  }

  @override
  Widget build(BuildContext context) {
    final logisticsAsync = ref.watch(poskoLogisticsProvider(widget.poskoId));

    return logisticsAsync.when(
      loading: () => const SingleChildScrollView(
        padding: EdgeInsets.all(AppSpacing.s4),
        child: LoadingStateView(),
      ),
      error: (err, _) => Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: ErrorStateView(
          message: ApiException.fromError(err).userFriendlyMessage,
          onRetry: () => ref.invalidate(poskoLogisticsProvider(widget.poskoId)),
        ),
      ),
      data: (items) {
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.s4),
          children: [
            Wrap(
              spacing: AppSpacing.s2,
              runSpacing: AppSpacing.s2,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Stok Logistik Posko (${items.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                FilledButton.icon(
                  onPressed: _saving ? null : () => _openItemDialog(items),
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah Logistik'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s3),
            if (items.isEmpty)
              EmptyStateView(
                title: 'Belum ada data logistik',
                subtitle: 'Tambahkan stok masker, air bersih, obat, atau HT secara manual.',
                onSecondaryAction: () => _openItemDialog(items),
                secondaryLabel: 'Tambah Logistik',
              )
            else
              for (var i = 0; i < items.length; i++)
                Card(
                  margin: const EdgeInsets.only(bottom: AppSpacing.s2),
                  child: ListTile(
                    title: Text(items[i].itemName),
                    subtitle: Text(
                      'Jumlah: ${items[i].quantity} ${items[i].unit} • Kategori: ${items[i].category}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Chip(
                          label: Text(_stockStatusLabel(items[i].stockStatus)),
                        ),
                        IconButton(
                          tooltip: 'Ubah logistik',
                          onPressed: _saving
                              ? null
                              : () => _openItemDialog(items, editIndex: i),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}

class _ShiftsTab extends ConsumerStatefulWidget {
  const _ShiftsTab({required this.poskoId});

  final String poskoId;

  @override
  ConsumerState<_ShiftsTab> createState() => _ShiftsTabState();
}

class _ShiftsTabState extends ConsumerState<_ShiftsTab> {
  bool _saving = false;

  Future<void> _saveShifts(List<PoskoShiftItem> updated) async {
    setState(() => _saving = true);
    try {
      await ref
          .read(poskoRepositoryProvider)
          .updateShifts(widget.poskoId, updated);
      ref.invalidate(poskoShiftsProvider(widget.poskoId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Jadwal piket posko berhasil disimpan.')),
        );
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiException.fromError(err).userFriendlyMessage)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openAddShiftDialog(List<PoskoShiftItem> current) async {
    final created = await showDialog<PoskoShiftItem>(
      context: context,
      builder: (context) => const _AddShiftDialog(),
    );
    if (created == null) return;
    await _saveShifts([...current, created]);
  }

  @override
  Widget build(BuildContext context) {
    final shiftsAsync = ref.watch(poskoShiftsProvider(widget.poskoId));

    return shiftsAsync.when(
      loading: () => const SingleChildScrollView(
        padding: EdgeInsets.all(AppSpacing.s4),
        child: LoadingStateView(),
      ),
      error: (err, _) => Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: ErrorStateView(
          message: ApiException.fromError(err).userFriendlyMessage,
          onRetry: () => ref.invalidate(poskoShiftsProvider(widget.poskoId)),
        ),
      ),
      data: (shifts) {
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.s4),
          children: [
            Wrap(
              spacing: AppSpacing.s2,
              runSpacing: AppSpacing.s2,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Daftar Piket Relawan (${shifts.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                FilledButton.icon(
                  onPressed: _saving ? null : () => _openAddShiftDialog(shifts),
                  icon: const Icon(Icons.person_add_alt_1_outlined),
                  label: const Text('Tambah Piket'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s3),
            if (shifts.isEmpty)
              EmptyStateView(
                title: 'Belum ada jadwal piket',
                subtitle: 'Tambahkan jadwal piket relawan posko secara manual.',
                onSecondaryAction: () => _openAddShiftDialog(shifts),
                secondaryLabel: 'Tambah Piket',
              )
            else
              for (var i = 0; i < shifts.length; i++)
                Card(
                  margin: const EdgeInsets.only(bottom: AppSpacing.s2),
                  child: ListTile(
                    leading: const Icon(Icons.badge_outlined),
                    title: Text('${shifts[i].shiftName} — ${shifts[i].volunteerName}'),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Peran: ${shifts[i].roleLabel}'),
                        if (shifts[i].contactPhone != null)
                          Text('Kontak: ${shifts[i].contactPhone}'),
                        if (shifts[i].notes != null)
                          Text('Catatan: ${shifts[i].notes}'),
                      ],
                    ),
                    trailing: IconButton(
                      tooltip: 'Hapus piket',
                      onPressed: _saving
                          ? null
                          : () {
                              final next = List<PoskoShiftItem>.from(shifts)
                                ..removeAt(i);
                              _saveShifts(next);
                            },
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}

String _stockStatusLabel(String status) {
  return switch (status) {
    'aman' => 'Aman',
    'menipis' => 'Menipis',
    'habis' => 'Habis',
    _ => status,
  };
}

class _LogisticItemDialog extends StatefulWidget {
  const _LogisticItemDialog({this.existing});

  final PoskoLogisticItem? existing;

  @override
  State<_LogisticItemDialog> createState() => _LogisticItemDialogState();
}

class _LogisticItemDialogState extends State<_LogisticItemDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _unitCtrl;
  late String _stockStatus;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.itemName ?? '');
    _qtyCtrl = TextEditingController(
      text: widget.existing != null ? widget.existing!.quantity.toString() : '10',
    );
    _unitCtrl = TextEditingController(text: widget.existing?.unit ?? 'pcs');
    _stockStatus = widget.existing?.stockStatus ?? 'aman';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _qtyCtrl.dispose();
    _unitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Tambah Logistik' : 'Ubah Logistik'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Nama Barang (mis. Masker, Air, Obat)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
            TextField(
              controller: _qtyCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Jumlah',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
            TextField(
              controller: _unitCtrl,
              decoration: const InputDecoration(
                labelText: 'Satuan (pcs, galon, paket, unit)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
            DropdownButtonFormField<String>(
              initialValue: _stockStatus,
              decoration: const InputDecoration(
                labelText: 'Status Stok',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'aman', child: Text('Aman')),
                DropdownMenuItem(value: 'menipis', child: Text('Menipis')),
                DropdownMenuItem(value: 'habis', child: Text('Habis')),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _stockStatus = val);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            final name = _nameCtrl.text.trim();
            final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 0;
            final unit = _unitCtrl.text.trim();
            if (name.isEmpty || unit.isEmpty || qty < 0) return;
            final code = widget.existing?.itemCode ??
                name
                    .toLowerCase()
                    .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
                    .replaceAll(RegExp(r'^_|_$'), '');
            Navigator.of(context).pop(
              PoskoLogisticItem(
                itemCode: code.isEmpty ? 'item_baru' : code,
                itemName: name,
                category: widget.existing?.category ?? 'umum',
                quantity: qty,
                unit: unit,
                stockStatus: _stockStatus,
              ),
            );
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _AddShiftDialog extends StatefulWidget {
  const _AddShiftDialog();

  @override
  State<_AddShiftDialog> createState() => _AddShiftDialogState();
}

class _AddShiftDialogState extends State<_AddShiftDialog> {
  final _shiftCtrl = TextEditingController(text: 'Piket Malam');
  final _volunteerCtrl = TextEditingController();
  final _roleCtrl = TextEditingController(text: 'Relawan Jaga');
  final _phoneCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  @override
  void dispose() {
    _shiftCtrl.dispose();
    _volunteerCtrl.dispose();
    _roleCtrl.dispose();
    _phoneCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tambah Jadwal Piket'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _shiftCtrl,
              decoration: const InputDecoration(
                labelText: 'Nama Shift (mis. Piket Pagi/Malam)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
            TextField(
              controller: _volunteerCtrl,
              decoration: const InputDecoration(
                labelText: 'Nama Relawan',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
            TextField(
              controller: _roleCtrl,
              decoration: const InputDecoration(
                labelText: 'Peran / Tugas',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
            TextField(
              controller: _phoneCtrl,
              decoration: const InputDecoration(
                labelText: 'Kontak (opsional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(
                labelText: 'Catatan (opsional)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            final shiftName = _shiftCtrl.text.trim();
            final volunteerName = _volunteerCtrl.text.trim();
            final roleLabel = _roleCtrl.text.trim();
            if (shiftName.isEmpty ||
                volunteerName.isEmpty ||
                roleLabel.isEmpty) {
              return;
            }
            final now = DateTime.now().toUtc();
            Navigator.of(context).pop(
              PoskoShiftItem(
                shiftName: shiftName,
                volunteerName: volunteerName,
                roleLabel: roleLabel,
                contactPhone: _phoneCtrl.text.trim().isEmpty
                    ? null
                    : _phoneCtrl.text.trim(),
                startsAt: now,
                endsAt: now.add(const Duration(hours: 8)),
                notes: _notesCtrl.text.trim().isEmpty
                    ? null
                    : _notesCtrl.text.trim(),
              ),
            );
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
