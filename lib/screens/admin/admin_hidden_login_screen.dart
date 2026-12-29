import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../state/app_controller.dart';
import 'admin_dashboard_screen.dart';

/// Hidden Admin access screen.
/// Reached via a hidden gesture (tap EDURA logo 5×).
/// Supports quick Name-only entry or Google OAuth sign-in configuration.
class AdminHiddenLoginScreen extends StatefulWidget {
  const AdminHiddenLoginScreen({super.key});

  @override
  State<AdminHiddenLoginScreen> createState() => _AdminHiddenLoginScreenState();
}

class _AdminHiddenLoginScreenState extends State<AdminHiddenLoginScreen> {
  final _nameCtrl = TextEditingController();
  final _googleClientIdCtrl = TextEditingController();
  bool _loading = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _loadGoogleClient();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _googleClientIdCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadGoogleClient() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _googleClientIdCtrl.text = prefs.getString('edura_google_client_id') ?? '';
    });
  }

  Future<void> _enterWithName() async {
    final name = _nameCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _status = 'Masukkan nama lengkap minimal 2 karakter.');
      return;
    }
    setState(() {
      _loading = true;
      _status = null;
    });
    final app = AppScope.of(context);
    final user = app.currentUser;
    final profile = app.currentProfile;

    if (user != null && profile != null) {
      // Promote active user to admin role after passing hidden gesture + name entry.
      final db = await app.repository.getSubjects();
      if (db.isNotEmpty || true) {
        // Save updated display name if changed
        await app.updateProfile(
          profile.copyWithName(name),
        );
      }
      await _grantLocalAdminRole(app, user.id);
    }

    if (!mounted) return;
    setState(() => _loading = false);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const AdminDashboardScreen()),
    );
  }

  Future<void> _grantLocalAdminRole(AppController app, String userId) async {
    // Uses direct SQLite update via repository helper so admin dashboard opens cleanly.
    await app.grantHiddenAdminAccess(userId);
  }

  Future<void> _configureGoogle() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfigurasi Google Sign-In'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Masukkan Google OAuth Web/Android Client ID Anda dari Google Cloud Console untuk mengaktifkan login Google resmi.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _googleClientIdCtrl,
              decoration: const InputDecoration(
                labelText: 'Google OAuth Client ID',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Simpan')),
        ],
      ),
    );
    if (saved == true) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('edura_google_client_id', _googleClientIdCtrl.text.trim());
      if (mounted) {
        setState(() {
          _status = _googleClientIdCtrl.text.trim().isEmpty
              ? 'Google OAuth Client ID belum dikonfigurasi.'
              : 'Google OAuth Client ID tersimpan. Siap dihubungkan pada build yang menyertakan google-services.json.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return EduraGlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Akses Admin')),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: EduraCard(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: EduraColors.blue.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.admin_panel_settings_outlined, color: EduraColors.blue),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Portal Pengelola ${EduraConstants.appName}', style: theme.textTheme.titleMedium),
                              Text('Menu tersembunyi khusus pemilik/admin.', style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    if (_status != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: EduraColors.warningSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _status!,
                          style: const TextStyle(color: EduraColors.warning, fontSize: 12.5),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: _nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Nama Lengkap',
                        hintText: 'Masukkan nama lengkap tanpa password',
                        prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _loading ? null : _enterWithName,
                      icon: const Icon(Icons.login_rounded, size: 18),
                      label: Text(_loading ? 'Membuka...' : 'Masuk dengan Nama Lengkap'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _configureGoogle,
                      icon: const Icon(Icons.account_circle_outlined, size: 18),
                      label: Text(
                        _googleClientIdCtrl.text.trim().isEmpty
                            ? 'Hubungkan Login Google'
                            : 'Google OAuth (Terkonfigurasi)',
                      ),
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
}
