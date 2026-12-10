import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/compliance/compliance_constants.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_error.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/theme/design_tokens.dart';
import '../data/auth_providers.dart';
import '../domain/auth_models.dart';

enum _AuthTab { login, register }

/// Layar 06 — Login / Daftar (serta profil, cakupan wilayah validator, dan pengajuan validator).
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  _AuthTab _tab = _AuthTab.login;
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  // Form pengajuan validator (khusus akun Warga yang sudah masuk)
  final _validatorFormKey = GlobalKey<FormState>();
  final _regionCodeController = TextEditingController(text: '34.04');
  final _regionNameController =
      TextEditingController(text: 'Kabupaten Sleman, DI Yogyakarta');
  final _organizationController = TextEditingController();
  final _docProofController = TextEditingController();
  final _notesController = TextEditingController();

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _regionCodeController.dispose();
    _regionNameController.dispose();
    _organizationController.dispose();
    _docProofController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submitAuth() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final controller = ref.read(authSessionProvider.notifier);
      if (_tab == _AuthTab.login) {
        await controller.login(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      } else {
        await controller.register(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          fullName: _fullNameController.text.trim(),
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _tab == _AuthTab.login
                ? 'Berhasil masuk ke SIGAP-Posko.'
                : 'Akun Warga berhasil didaftarkan.',
          ),
        ),
      );
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        if (router.canPop()) {
          router.pop();
        } else {
          router.go(AppRoutes.beranda);
        }
      }
    } catch (error) {
      final apiErr = ApiException.fromError(error);
      setState(() => _errorMessage = apiErr.userFriendlyMessage);
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _submitValidatorRequest() async {
    if (!(_validatorFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await ref.read(authSessionProvider.notifier).submitValidatorRequest(
            regionCode: _regionCodeController.text.trim(),
            regionName: _regionNameController.text.trim(),
            organization: _organizationController.text.trim(),
            documentProofUrl: _docProofController.text.trim(),
            notes: _notesController.text.trim(),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Pengajuan relawan validator terkirim (menunggu tinjauan admin).',
          ),
        ),
      );
    } catch (error) {
      final apiErr = ApiException.fromError(error);
      setState(() => _errorMessage = apiErr.userFriendlyMessage);
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authSessionProvider);
    final config = ref.watch(appConfigProvider);
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          authState.isAuthenticated ? 'Akun & Peran' : 'Masuk / Daftar',
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.s4),
            children: [
              Card(
                color: scheme.surfaceContainerLow,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.s3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ComplianceConstants.appName,
                        style: textTheme.titleMedium?.copyWith(
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s1),
                      Text(
                        ComplianceConstants.independentIdentityNote,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s4),
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.s3),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onErrorContainer,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.s3),
              ],
              if (authState.isAuthenticated)
                _AuthenticatedProfileView(
                  user: authState.user!,
                  latestRequest: authState.latestValidatorRequest,
                  validatorFormKey: _validatorFormKey,
                  regionCodeController: _regionCodeController,
                  regionNameController: _regionNameController,
                  organizationController: _organizationController,
                  docProofController: _docProofController,
                  notesController: _notesController,
                  isSubmitting: _isSubmitting,
                  onSubmitValidatorRequest: _submitValidatorRequest,
                  onLogout: () async {
                    await ref.read(authSessionProvider.notifier).logout();
                  },
                )
              else ...[
                SegmentedButton<_AuthTab>(
                  segments: const <ButtonSegment<_AuthTab>>[
                    ButtonSegment(
                      value: _AuthTab.login,
                      label: Text('Masuk'),
                    ),
                    ButtonSegment(
                      value: _AuthTab.register,
                      label: Text('Daftar Akun'),
                    ),
                  ],
                  selected: <_AuthTab>{_tab},
                  onSelectionChanged: (selected) {
                    setState(() {
                      _tab = selected.first;
                      _errorMessage = null;
                    });
                  },
                ),
                const SizedBox(height: AppSpacing.s4),
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_tab == _AuthTab.register) ...[
                        TextFormField(
                          controller: _fullNameController,
                          decoration: const InputDecoration(
                            labelText: 'Nama Lengkap',
                            hintText: 'Contoh: Budi Santoso',
                          ),
                          textInputAction: TextInputAction.next,
                          validator: (v) {
                            if (v == null || v.trim().length < 2) {
                              return 'Nama minimal 2 karakter.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.s3),
                      ],
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          hintText: 'warga@sigap-posko.org',
                        ),
                        textInputAction: TextInputAction.next,
                        validator: (v) {
                          if (v == null || !v.contains('@')) {
                            return 'Masukkan alamat email yang valid.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.s3),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Kata Sandi',
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) {
                            return 'Kata sandi wajib diisi.';
                          }
                          if (_tab == _AuthTab.register && v.length < 8) {
                            return 'Kata sandi minimal 8 karakter.';
                          }
                          return null;
                        },
                      ),
                      if (_tab == _AuthTab.register) ...[
                        const SizedBox(height: AppSpacing.s2),
                        Text(
                          'Registrasi publik membuat akun Warga. '
                          'Pengajuan peran Relawan Validator dapat dilakukan setelah masuk.',
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.s4),
                      FilledButton(
                        onPressed: _isSubmitting ? null : _submitAuth,
                        child: Text(
                          _isSubmitting
                              ? 'Memproses...'
                              : _tab == _AuthTab.login
                                  ? 'Masuk'
                                  : 'Daftar sebagai Warga',
                        ),
                      ),
                      if (config.useMock && _tab == _AuthTab.login) ...[
                        const SizedBox(height: AppSpacing.s2),
                        Text(
                          'Mode Mock: gunakan warga@sigap-posko.org atau '
                          'validator@sigap-posko.org (kata sandi bebas).',
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.s3),
                      OutlinedButton(
                        onPressed: _isSubmitting
                            ? null
                            : () {
                                ref
                                    .read(authSessionProvider.notifier)
                                    .continueWithoutLogin();
                                context.go(AppRoutes.beranda);
                              },
                        child: const Text('Lanjut Tanpa Masuk (Mode Warga)'),
                      ),
                      const SizedBox(height: AppSpacing.s1),
                      Text(
                        'Mode tanpa masuk hanya dapat membaca data. '
                        'Usulan titik kumpul dan laporan kondisi memerlukan akun.',
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AuthenticatedProfileView extends StatelessWidget {
  const _AuthenticatedProfileView({
    required this.user,
    required this.latestRequest,
    required this.validatorFormKey,
    required this.regionCodeController,
    required this.regionNameController,
    required this.organizationController,
    required this.docProofController,
    required this.notesController,
    required this.isSubmitting,
    required this.onSubmitValidatorRequest,
    required this.onLogout,
  });

  final UserProfile user;
  final ValidatorRequest? latestRequest;
  final GlobalKey<FormState> validatorFormKey;
  final TextEditingController regionCodeController;
  final TextEditingController regionNameController;
  final TextEditingController organizationController;
  final TextEditingController docProofController;
  final TextEditingController notesController;
  final bool isSubmitting;
  final VoidCallback onSubmitValidatorRequest;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user.fullName, style: textTheme.titleLarge),
                const SizedBox(height: AppSpacing.s1),
                Text(user.email, style: textTheme.bodyMedium),
                const SizedBox(height: AppSpacing.s2),
                Chip(label: Text('Peran: ${user.role.label}')),
                if (user.scopes.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.s3),
                  Text('Cakupan Wilayah Validator:', style: textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.s1),
                  for (final scope in user.scopes)
                    Text(
                      '• ${scope.regionName} (${scope.regionCode})',
                      style: textTheme.bodySmall,
                    ),
                ],
              ],
            ),
          ),
        ),
        if (user.role == UserRole.warga) ...[
          const SizedBox(height: AppSpacing.s4),
          Text(
            'Ajukan Menjadi Relawan Validator',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.s2),
          if (latestRequest != null)
            Card(
              color: scheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.s3),
                child: Text(
                  'Pengajuan terkirim untuk ${latestRequest!.regionName} '
                  '(Status: ${latestRequest!.status.name}).',
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),
            )
          else
            Form(
              key: validatorFormKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: regionCodeController,
                    decoration: const InputDecoration(
                      labelText: 'Kode Wilayah (contoh: 34.04)',
                    ),
                    validator: (v) => (v == null || v.trim().length < 2)
                        ? 'Kode wilayah wajib diisi.'
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  TextFormField(
                    controller: regionNameController,
                    decoration: const InputDecoration(
                      labelText: 'Nama Wilayah',
                    ),
                    validator: (v) => (v == null || v.trim().length < 2)
                        ? 'Nama wilayah wajib diisi.'
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  TextFormField(
                    controller: organizationController,
                    decoration: const InputDecoration(
                      labelText: 'Organisasi / Komunitas Relawan',
                      hintText: 'Contoh: FPRB Pakembinangun',
                    ),
                    validator: (v) => (v == null || v.trim().length < 2)
                        ? 'Organisasi wajib diisi.'
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  TextFormField(
                    controller: docProofController,
                    decoration: const InputDecoration(
                      labelText: 'Tautan Bukti Surat Tugas / Dokumen',
                      hintText: 'https://...',
                    ),
                    validator: (v) => (v == null || v.trim().length < 5)
                        ? 'Bukti dokumen wajib diisi.'
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.s2),
                  TextFormField(
                    controller: notesController,
                    decoration: const InputDecoration(
                      labelText: 'Catatan (opsional)',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s3),
                  FilledButton(
                    onPressed: isSubmitting ? null : onSubmitValidatorRequest,
                    child: Text(
                      isSubmitting ? 'Mengirim...' : 'Kirim Pengajuan Validator',
                    ),
                  ),
                ],
              ),
            ),
        ],
        const SizedBox(height: AppSpacing.s4),
        OutlinedButton.icon(
          onPressed: onLogout,
          icon: const Icon(Icons.logout),
          label: const Text('Keluar'),
        ),
      ],
    );
  }
}
