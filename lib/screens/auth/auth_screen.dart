import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/repositories.dart';
import '../../state/app_controller.dart';

enum _AuthMode { login, register, forgot }

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  _AuthMode _mode = _AuthMode.login;
  bool _loading = false;
  bool _obscurePassword = true;
  bool _isFirstAccount = false;
  String? _error;
  String? _infoMessage;

  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _recoveryCtrl = TextEditingController();
  String _selectedLevel = 'SMA';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkFirstAccount());
  }

  Future<void> _checkFirstAccount() async {
    final app = AppScope.of(context);
    final count = await app.repository.getUserCount();
    if (!mounted) return;
    setState(() {
      _isFirstAccount = count == 0;
      if (_isFirstAccount) {
        _mode = _AuthMode.register;
      }
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _recoveryCtrl.dispose();
    super.dispose();
  }

  void _switchMode(_AuthMode mode) {
    setState(() {
      _mode = mode;
      _error = null;
      _infoMessage = null;
    });
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final app = AppScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
      _infoMessage = null;
    });

    try {
      if (_mode == _AuthMode.login) {
        await app.login(
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
        );
      } else if (_mode == _AuthMode.register) {
        final code = await app.register(
          fullName: _nameCtrl.text,
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
          educationLevel: _selectedLevel,
        );
        if (!mounted) return;
        await _showRecoveryCodeDialog(code, isAdmin: app.isAdmin);
      } else {
        await app.repository.resetPasswordWithRecoveryCode(
          email: _emailCtrl.text,
          recoveryCode: _recoveryCtrl.text,
          newPassword: _passwordCtrl.text,
        );
        if (!mounted) return;
        setState(() {
          _mode = _AuthMode.login;
          _passwordCtrl.clear();
          _recoveryCtrl.clear();
          _infoMessage = 'Password berhasil diperbarui. Silakan login.';
        });
      }
    } on EduraAuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Gagal memproses permintaan: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showRecoveryCodeDialog(String code, {required bool isAdmin}) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Simpan Kode Pemulihan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isAdmin
                  ? 'Akun Anda terdaftar sebagai Administrator pertama pada perangkat ini.'
                  : 'Akun Anda berhasil dibuat.',
              style: Theme.of(ctx).textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            Text(
              'Simpan kode pemulihan berikut. Kode ini digunakan jika Anda lupa password karena EDURA menyimpan autentikasi secara lokal dan aman.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Theme.of(ctx).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: SelectableText(
                code,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                  color: Theme.of(ctx).colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: code));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Kode pemulihan disalin.')),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Salin'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Saya Sudah Simpan'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const EduraLogoMark(size: 46),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              EduraConstants.appName,
                              style: theme.textTheme.headlineMedium?.copyWith(
                                letterSpacing: 1.0,
                              ),
                            ),
                            Text(
                              EduraConstants.tagline,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.secondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const EduraBadge(
                        label: 'Gratis',
                        icon: Icons.verified_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  EduraCard(
                    padding: const EdgeInsets.all(20),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SegmentedButton<_AuthMode>(
                            segments: const [
                              ButtonSegment(value: _AuthMode.login, label: Text('Masuk')),
                              ButtonSegment(value: _AuthMode.register, label: Text('Daftar')),
                            ],
                            selected: {_mode == _AuthMode.forgot ? _AuthMode.login : _mode},
                            onSelectionChanged: (s) => _switchMode(s.first),
                            showSelectedIcon: false,
                          ),
                          const SizedBox(height: 18),
                          Text(
                            switch (_mode) {
                              _AuthMode.login => 'Masuk ke akun EDURA Anda',
                              _AuthMode.register => 'Buat akun belajar baru',
                              _AuthMode.forgot => 'Reset password akun',
                            },
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            switch (_mode) {
                              _AuthMode.login => 'Lanjutkan progres belajar, catatan, dan sesi fokus Anda.',
                              _AuthMode.register => _isFirstAccount
                                  ? 'Akun pertama pada perangkat ini otomatis memiliki peran Administrator.'
                                  : 'Semua fitur EDURA gratis tanpa paket berlangganan.',
                              _AuthMode.forgot => 'Masukkan email dan kode pemulihan yang disimpan saat registrasi.',
                            },
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 18),
                          if (_error != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? EduraColors.danger.withValues(alpha: 0.16)
                                    : EduraColors.dangerSoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.error_outline_rounded, size: 18, color: EduraColors.danger),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _error!,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: isDark ? const Color(0xFFFCA5A5) : EduraColors.danger,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          if (_infoMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? EduraColors.success.withValues(alpha: 0.18)
                                    : EduraColors.successSoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                _infoMessage!,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isDark ? const Color(0xFF5EEAD4) : EduraColors.success,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          if (_mode == _AuthMode.register) ...[
                            TextFormField(
                              controller: _nameCtrl,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'Nama Lengkap',
                                prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().length < 2) ? 'Minimal 2 karakter' : null,
                            ),
                            const SizedBox(height: 12),
                          ],
                          TextFormField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon: Icon(Icons.mail_outline_rounded, size: 20),
                            ),
                            validator: (v) {
                              final t = v?.trim() ?? '';
                              if (!t.contains('@') || !t.contains('.')) {
                                return 'Masukkan email yang valid';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          if (_mode == _AuthMode.forgot) ...[
                            TextFormField(
                              controller: _recoveryCtrl,
                              textCapitalization: TextCapitalization.characters,
                              decoration: const InputDecoration(
                                labelText: 'Kode Pemulihan (XXXX-XXXX-XXXX)',
                                prefixIcon: Icon(Icons.key_outlined, size: 20),
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().length < 8) ? 'Masukkan kode pemulihan' : null,
                            ),
                            const SizedBox(height: 12),
                          ],
                          TextFormField(
                            controller: _passwordCtrl,
                            obscureText: _obscurePassword,
                            decoration: InputDecoration(
                              labelText: _mode == _AuthMode.forgot ? 'Password Baru' : 'Password',
                              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                              suffixIcon: IconButton(
                                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 20,
                                ),
                              ),
                            ),
                            validator: (v) =>
                                (v == null || v.length < 6) ? 'Minimal 6 karakter' : null,
                          ),
                          if (_mode == _AuthMode.register) ...[
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedLevel,
                              decoration: const InputDecoration(
                                labelText: 'Jenjang Pendidikan',
                                prefixIcon: Icon(Icons.school_outlined, size: 20),
                              ),
                              items: EduraConstants.educationLevels
                                  .map((lvl) => DropdownMenuItem(value: lvl, child: Text(lvl)))
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => _selectedLevel = v);
                              },
                            ),
                          ],
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: _loading ? null : _submit,
                            child: _loading
                                ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(switch (_mode) {
                                    _AuthMode.login => 'Masuk',
                                    _AuthMode.register => 'Buat Akun',
                                    _AuthMode.forgot => 'Simpan Password Baru',
                                  }),
                          ),
                          const SizedBox(height: 10),
                          if (_mode == _AuthMode.login)
                            TextButton(
                              onPressed: () => _switchMode(_AuthMode.forgot),
                              child: const Text('Lupa password?'),
                            )
                          else if (_mode == _AuthMode.forgot)
                            TextButton(
                              onPressed: () => _switchMode(_AuthMode.login),
                              child: const Text('Kembali ke halaman masuk'),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.shield_outlined, size: 15, color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Data tersimpan aman di database SQLite perangkat dengan hash password acak.',
                          style: theme.textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
