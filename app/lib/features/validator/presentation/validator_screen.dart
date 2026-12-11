import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/compliance/disclaimer_banner.dart';
import '../../../core/network/api_error.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/design_tokens.dart';
import '../../../core/theme/point_status_tokens.dart';
import '../../about/presentation/state_placeholder_screens.dart';
import '../../auth/data/auth_providers.dart';
import '../../auth/domain/auth_models.dart';
import '../../points/data/points_providers.dart';
import '../../points/domain/assembly_point.dart';
import '../data/validator_providers.dart';
import '../domain/validator_models.dart';

/// Layar Validator (`07-Validator` & `Web-03-Validator`).
class ValidatorScreen extends ConsumerStatefulWidget {
  const ValidatorScreen({super.key});

  @override
  ConsumerState<ValidatorScreen> createState() => _ValidatorScreenState();
}

class _ValidatorScreenState extends ConsumerState<ValidatorScreen> {
  String? _selectedPointId;
  String? _reportStatusFilter;

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authSessionProvider);
    final user = auth.user;

    if (!auth.isAuthenticated || user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Panel Validator')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_outline, size: 52),
                  const SizedBox(height: AppSpacing.s3),
                  Text(
                    'Masuk Sebagai Validator',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  const Text(
                    'Halaman ini khusus untuk relawan validator dan admin yang terverifikasi.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  FilledButton(
                    onPressed: () => context.go(AppRoutes.auth),
                    child: const Text('Masuk ke Akun'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final isAuthorized =
        user.role == UserRole.validator || user.role == UserRole.admin;
    if (!isAuthorized) {
      return Scaffold(
        appBar: AppBar(title: const Text('Panel Validator')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.s5),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.verified_user_outlined, size: 52),
                      const SizedBox(height: AppSpacing.s3),
                      Text(
                        'Akses Khusus Validator',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.s2),
                      const Text(
                        'Akun Anda saat ini berperan sebagai Warga. '
                        'Jika Anda relawan lokal yang ingin memverifikasi titik kumpul, '
                        'ajukan permohonan peran validator melalui halaman akun.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      FilledButton.icon(
                        onPressed: () => context.go(AppRoutes.auth),
                        icon: const Icon(Icons.assignment_ind_outlined),
                        label: const Text('Ajukan Peran Validator'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Panel Validator'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.fact_check_outlined), text: 'Antrean'),
              Tab(icon: Icon(Icons.flag_outlined), text: 'Laporan'),
              Tab(icon: Icon(Icons.history), text: 'Audit'),
            ],
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s3,
                AppSpacing.s2,
                AppSpacing.s3,
                AppSpacing.s1,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const DisclaimerBanner(compact: true),
                  const SizedBox(height: AppSpacing.s2),
                  _ValidatorScopeBar(user: user),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _QueueTab(
                    selectedPointId: _selectedPointId,
                    onSelectPoint: (id) =>
                        setState(() => _selectedPointId = id),
                  ),
                  _ReportsTab(
                    statusFilter: _reportStatusFilter,
                    onStatusChanged: (val) =>
                        setState(() => _reportStatusFilter = val),
                  ),
                  const _AuditTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ValidatorScopeBar extends StatelessWidget {
  const _ValidatorScopeBar({required this.user});

  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final scopeText = user.role == UserRole.admin
        ? 'Cakupan: Seluruh Wilayah (Admin)'
        : user.scopes.isEmpty
            ? 'Cakupan wilayah belum ditetapkan'
            : 'Wilayah: ${user.scopes.map((s) => '${s.regionName} (${s.regionCode})').join(', ')}';

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s3,
          vertical: AppSpacing.s2,
        ),
        child: Row(
          children: [
            Icon(
              Icons.map_outlined,
              size: 18,
              color: scheme.onSecondaryContainer,
            ),
            const SizedBox(width: AppSpacing.s2),
            Expanded(
              child: Text(
                scopeText,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSecondaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QueueTab extends ConsumerWidget {
  const _QueueTab({
    required this.selectedPointId,
    required this.onSelectPoint,
  });

  final String? selectedPointId;
  final ValueChanged<String?> onSelectPoint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queueAsync = ref.watch(validatorQueueProvider);
    final isWide =
        MediaQuery.sizeOf(context).width >= AppBreakpoints.webDesktop;

    return queueAsync.when(
      loading: () => const SingleChildScrollView(
        padding: EdgeInsets.all(AppSpacing.s4),
        child: LoadingStateView(),
      ),
      error: (err, _) {
        final apiErr = ApiException.fromError(err);
        return Padding(
          padding: const EdgeInsets.all(AppSpacing.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ErrorStateView(
                message: apiErr.userFriendlyMessage,
                onRetry: () => ref.invalidate(validatorQueueProvider),
              ),
              if (apiErr.statusCode == 401) ...[
                const SizedBox(height: AppSpacing.s3),
                FilledButton(
                  onPressed: () => context.go(AppRoutes.auth),
                  child: const Text('Masuk Ulang'),
                ),
              ],
            ],
          ),
        );
      },
      data: (queue) {
        if (queue.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: EmptyStateView(
                title: 'Antrean verifikasi kosong',
                subtitle:
                    'Semua usulan titik kumpul di wilayah cakupan Anda sudah diproses.',
                onRetry: () => ref.invalidate(validatorQueueProvider),
              ),
            ),
          );
        }

        final selected = queue.firstWhere(
          (p) => p.id == selectedPointId,
          orElse: () => queue.first,
        );

        if (!isWide) {
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.s4),
            children: [
              Text(
                'Antrean Usulan (${queue.length})',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.s2),
              for (final point in queue)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s2),
                  child: _QueuePointTile(
                    point: point,
                    selected: point.id == selected.id,
                    onTap: () => onSelectPoint(point.id),
                  ),
                ),
              const SizedBox(height: AppSpacing.s3),
              _ValidationDetailCard(
                key: ValueKey(selected.id),
                point: selected,
              ),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 340,
              child: ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.s4),
                itemCount: queue.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.s2),
                itemBuilder: (context, index) {
                  final point = queue[index];
                  return _QueuePointTile(
                    point: point,
                    selected: point.id == selected.id,
                    onTap: () => onSelectPoint(point.id),
                  );
                },
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.s4),
                child: _ValidationDetailCard(
                  key: ValueKey(selected.id),
                  point: selected,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _QueuePointTile extends StatelessWidget {
  const _QueuePointTile({
    required this.point,
    required this.selected,
    required this.onTap,
  });

  final AssemblyPoint point;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: selected ? 2 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outlineVariant,
          width: selected ? 1.8 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PointStatusChip(status: point.status),
              const SizedBox(height: AppSpacing.s2),
              Text(point.name, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: AppSpacing.s1),
              Text(
                '${point.category} • Kapasitas ${point.capacity} • ${point.regionName ?? '-'}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ValidationDetailCard extends ConsumerStatefulWidget {
  const _ValidationDetailCard({
    required this.point,
    super.key,
  });

  final AssemblyPoint point;

  @override
  ConsumerState<_ValidationDetailCard> createState() =>
      _ValidationDetailCardState();
}

class _ValidationDetailCardState extends ConsumerState<_ValidationDetailCard> {
  bool _capacityOk = false;
  bool _waterOk = false;
  bool _toiletOk = false;
  bool _disabilityAccessOk = false;
  bool _fireProtectionOk = false;
  bool _hazardDistanceOk = false;
  final _notesController = TextEditingController();
  bool _submitting = false;
  String? _errorText;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  ValidatorApprovalChecklist get _checklist => ValidatorApprovalChecklist(
        capacityOk: _capacityOk,
        waterOk: _waterOk,
        toiletOk: _toiletOk,
        disabilityAccessOk: _disabilityAccessOk,
        fireProtectionOk: _fireProtectionOk,
        hazardDistanceOk: _hazardDistanceOk,
      );

  Future<void> _onApprove() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Konfirmasi Persetujuan'),
        content: Text(
          'Setujui "${widget.point.name}" menjadi status Terverifikasi Relawan?\n\n'
          'Catatan: Status ini menandakan verifikasi lapangan oleh relawan komunitas, '
          'bukan penetapan resmi pemerintah.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Ya, Setujui'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      await ref.read(validatorRepositoryProvider).approvePoint(
            widget.point.id,
            checklist: _checklist,
            notes: _notesController.text.trim().isEmpty
                ? null
                : _notesController.text.trim(),
          );
      ref.invalidate(validatorQueueProvider);
      ref.invalidate(validatorAuditProvider);
      ref.invalidate(assemblyPointsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '"${widget.point.name}" disetujui sebagai Terverifikasi Relawan.',
            ),
          ),
        );
      }
    } catch (err) {
      final apiErr = ApiException.fromError(err);
      if (mounted) {
        setState(() {
          _submitting = false;
          _errorText = apiErr.userFriendlyMessage;
        });
      }
    }
  }

  Future<void> _onReject() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => _RejectReasonDialog(pointName: widget.point.name),
    );
    if (reason == null || !mounted) return;

    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      await ref
          .read(validatorRepositoryProvider)
          .rejectPoint(widget.point.id, reason: reason);
      ref.invalidate(validatorQueueProvider);
      ref.invalidate(validatorAuditProvider);
      ref.invalidate(assemblyPointsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Usulan "${widget.point.name}" telah ditolak.'),
          ),
        );
      }
    } catch (err) {
      final apiErr = ApiException.fromError(err);
      if (mounted) {
        setState(() {
          _submitting = false;
          _errorText = apiErr.userFriendlyMessage;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final point = widget.point;
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PointStatusChip(status: point.status, showFullLabel: true),
            const SizedBox(height: AppSpacing.s2),
            Text(point.name, style: textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.s1),
            Text(
              '${point.category} • Kapasitas ${point.capacity} orang • '
              '${point.regionName ?? '-'} (${point.regionCode ?? '-'})',
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (point.address != null && point.address!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s1),
              Text('Alamat: ${point.address}'),
            ],
            if (point.description != null && point.description!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s1),
              Text('Catatan pengusul: ${point.description}'),
            ],
            const Divider(height: AppSpacing.s6),
            Text(
              'Checklist Verifikasi Fisik (6 Butir Wajib)',
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s1),
            Text(
              'Seluruh 6 butir dicatat ke log audit sebagai bukti pemeriksaan lapangan.',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.s2),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Kapasitas memadai (capacity_ok)'),
              subtitle: const Text('Luas area sesuai perkiraan daya tampung'),
              value: _capacityOk,
              onChanged: _submitting
                  ? null
                  : (v) => setState(() => _capacityOk = v ?? false),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Air bersih tersedia (water_ok)'),
              subtitle: const Text('Sumber air layak konsumsi/bersih tersedia'),
              value: _waterOk,
              onChanged: _submitting
                  ? null
                  : (v) => setState(() => _waterOk = v ?? false),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Sanitasi / MCK tersedia (toilet_ok)'),
              subtitle: const Text('Toilet bersih dan dapat diakses pengungsi'),
              value: _toiletOk,
              onChanged: _submitting
                  ? null
                  : (v) => setState(() => _toiletOk = v ?? false),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Akses disabilitas (disability_access_ok)'),
              subtitle: const Text('Jalur landai atau ramah kursi roda/lansia'),
              value: _disabilityAccessOk,
              onChanged: _submitting
                  ? null
                  : (v) => setState(() => _disabilityAccessOk = v ?? false),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Proteksi kebakaran (fire_protection_ok)'),
              subtitle: const Text('Tersedia APAR/akses pemadam & jalur bebas'),
              value: _fireProtectionOk,
              onChanged: _submitting
                  ? null
                  : (v) => setState(() => _fireProtectionOk = v ?? false),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Jarak aman dari bahaya (hazard_distance_ok)'),
              subtitle: const Text(
                'Penilaian manual relawan berdasarkan kondisi lapangan & jarak zona bahaya',
              ),
              value: _hazardDistanceOk,
              onChanged: _submitting
                  ? null
                  : (v) => setState(() => _hazardDistanceOk = v ?? false),
            ),
            const SizedBox(height: AppSpacing.s3),
            TextField(
              controller: _notesController,
              enabled: !_submitting,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Catatan verifikasi lapangan (opsional)',
                border: OutlineInputBorder(),
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: AppSpacing.s3),
              Text(
                _errorText!,
                style: TextStyle(color: scheme.error),
              ),
            ],
            const SizedBox(height: AppSpacing.s4),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _submitting ? null : _onReject,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(
                        AppSpacing.minTouchTarget,
                      ),
                    ),
                    icon: const Icon(Icons.close),
                    label: const Text('Tolak'),
                  ),
                ),
                const SizedBox(width: AppSpacing.s3),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _submitting ? null : _onApprove,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(
                        AppSpacing.minTouchTarget,
                      ),
                    ),
                    icon: _submitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.verified_user_outlined),
                    label: const Text('Setujui'),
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

class _ReportsTab extends ConsumerWidget {
  const _ReportsTab({
    required this.statusFilter,
    required this.onStatusChanged,
  });

  final String? statusFilter;
  final ValueChanged<String?> onStatusChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportsAsync = ref.watch(validatorReportsProvider(statusFilter));

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s4,
            vertical: AppSpacing.s2,
          ),
          child: Row(
            children: [
              FilterChip(
                label: const Text('Semua'),
                selected: statusFilter == null,
                onSelected: (_) => onStatusChanged(null),
              ),
              const SizedBox(width: AppSpacing.s2),
              FilterChip(
                label: const Text('Terbuka'),
                selected: statusFilter == 'open',
                onSelected: (_) => onStatusChanged('open'),
              ),
              const SizedBox(width: AppSpacing.s2),
              FilterChip(
                label: const Text('Selesai'),
                selected: statusFilter == 'resolved',
                onSelected: (_) => onStatusChanged('resolved'),
              ),
            ],
          ),
        ),
        Expanded(
          child: reportsAsync.when(
            loading: () => const SingleChildScrollView(
              padding: EdgeInsets.all(AppSpacing.s4),
              child: LoadingStateView(),
            ),
            error: (err, _) => Padding(
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: ErrorStateView(
                message: ApiException.fromError(err).userFriendlyMessage,
                onRetry: () =>
                    ref.invalidate(validatorReportsProvider(statusFilter)),
              ),
            ),
            data: (reports) {
              if (reports.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.s4),
                    child: EmptyStateView(
                      title: 'Belum ada laporan kondisi',
                      subtitle:
                          'Belum ada laporan kondisi titik pada filter ini.',
                      onRetry: () => ref
                          .invalidate(validatorReportsProvider(statusFilter)),
                    ),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.s4),
                itemCount: reports.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.s2),
                itemBuilder: (context, index) {
                  final report = reports[index];
                  final isOpen = report.status == 'open';
                  return Card(
                    child: ListTile(
                      leading: Icon(
                        isOpen ? Icons.flag_outlined : Icons.check_circle_outline,
                      ),
                      title: Text(report.type.label),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (report.note != null && report.note!.isNotEmpty)
                            Text(report.note!),
                          const SizedBox(height: AppSpacing.s1),
                          Text(
                            'Titik: ${report.pointId} • ${_formatTime(report.createdAt)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      trailing: Chip(
                        label: Text(isOpen ? 'Terbuka' : 'Selesai'),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _AuditTab extends ConsumerWidget {
  const _AuditTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auditAsync = ref.watch(validatorAuditProvider);

    return auditAsync.when(
      loading: () => const SingleChildScrollView(
        padding: EdgeInsets.all(AppSpacing.s4),
        child: LoadingStateView(),
      ),
      error: (err, _) => Padding(
        padding: const EdgeInsets.all(AppSpacing.s4),
        child: ErrorStateView(
          message: ApiException.fromError(err).userFriendlyMessage,
          onRetry: () => ref.invalidate(validatorAuditProvider),
        ),
      ),
      data: (logs) {
        if (logs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s4),
              child: EmptyStateView(
                title: 'Belum ada riwayat audit',
                subtitle: 'Keputusan persetujuan dan penolakan akan tercatat di sini.',
                onRetry: () => ref.invalidate(validatorAuditProvider),
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.s4),
          itemCount: logs.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.s2),
          itemBuilder: (context, index) {
            final log = logs[index];
            final approved = log.action == 'approve';
            final snapshot = log.checklistSnapshot;

            return Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.s3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          approved
                              ? Icons.verified_user_outlined
                              : Icons.cancel_outlined,
                          size: 18,
                        ),
                        const SizedBox(width: AppSpacing.s2),
                        Expanded(
                          child: Text(
                            approved ? 'Disetujui Relawan' : 'Ditolak',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        Text(
                          _formatTime(log.createdAt),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s1),
                    Text(
                      'Titik: ${log.pointId} (${log.previousStatus} → ${log.newStatus})',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (log.reason != null && log.reason!.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.s1),
                      Text('Catatan: ${log.reason}'),
                    ],
                    if (snapshot != null && snapshot.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.s2),
                      Wrap(
                        spacing: AppSpacing.s1,
                        runSpacing: AppSpacing.s1,
                        children: snapshot.entries
                            .map(
                              (e) => Chip(
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  '${e.key}: ${e.value ? "OK" : "Belum"}',
                                ),
                              ),
                            )
                            .toList(growable: false),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

String _formatTime(DateTime dt) {
  final local = dt.toLocal();
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '${local.day}/${local.month}/${local.year} $hh:$mm';
}

class _RejectReasonDialog extends StatefulWidget {
  const _RejectReasonDialog({required this.pointName});

  final String pointName;

  @override
  State<_RejectReasonDialog> createState() => _RejectReasonDialogState();
}

class _RejectReasonDialogState extends State<_RejectReasonDialog> {
  final _reasonController = TextEditingController();
  String? _dialogError;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tolak Usulan Titik'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.pointName),
          const SizedBox(height: AppSpacing.s3),
          TextField(
            controller: _reasonController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Alasan penolakan (wajib, min. 5 karakter)',
              hintText:
                  'Contoh: Lokasi berada di jalur aliran lahar atau akses jalan tidak aman',
              border: OutlineInputBorder(),
            ),
          ),
          if (_dialogError != null) ...[
            const SizedBox(height: AppSpacing.s2),
            Text(
              _dialogError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            final text = _reasonController.text.trim();
            if (text.length < 5) {
              setState(
                () => _dialogError = 'Alasan penolakan minimal 5 karakter.',
              );
              return;
            }
            Navigator.of(context).pop(text);
          },
          child: const Text('Kirim Penolakan'),
        ),
      ],
    );
  }
}
