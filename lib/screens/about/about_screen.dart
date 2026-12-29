import 'package:material_ui/material_ui.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../admin/admin_hidden_login_screen.dart';
import '../mcp/mcp_sync_screen.dart';

/// About page with Owner Profile in iOS Liquid Glass style.
/// Tapping the EDURA logo 5 times reveals the hidden Admin portal.
class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  int _logoTapCount = 0;
  DateTime? _lastTap;

  void _handleSecretTap() {
    final now = DateTime.now();
    if (_lastTap == null || now.difference(_lastTap!) > const Duration(seconds: 2)) {
      _logoTapCount = 1;
    } else {
      _logoTapCount++;
    }
    _lastTap = now;

    if (_logoTapCount >= 5) {
      _logoTapCount = 0;
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const AdminHiddenLoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return EduraGlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Tentang EDURA')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            EduraCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  GestureDetector(
                    onTap: _handleSecretTap,
                    child: const EduraLogoMark(size: 76),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    EduraConstants.appName,
                    style: theme.textTheme.headlineMedium?.copyWith(letterSpacing: 1.2),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    EduraConstants.tagline,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.secondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  EduraBadge(label: 'Versi ${EduraConstants.version} • Gratis'),
                  const SizedBox(height: 14),
                  Text(
                    'Platform pendidikan digital modern untuk SD, SMP, SMA/SMK, Perguruan Tinggi, dan Pembelajaran Umum — dilengkapi Focus Mode terkunci, Smart Flashcard, Memory Training, SNBT/TKA, serta integrasi MCP.',
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const SectionHeader(title: 'Profil Owner'),
            const SizedBox(height: 8),
            EduraCard(
              child: Row(
                children: [
                  const EduraAvatar(name: 'Owner EDURA', radius: 30),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Owner & Founder EDURA', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          'Pengembang platform belajar digital gratis untuk pelajar Indonesia.',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: const [
                            EduraBadge(label: 'EdTech'),
                            EduraBadge(label: 'Flutter'),
                            EduraBadge(label: 'Open Education'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const SectionHeader(title: 'Pengaturan Konten'),
            const SizedBox(height: 8),
            EduraCard(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const McpSyncScreen()),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: EduraColors.blue.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.sync_rounded, color: EduraColors.blue),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Sinkronisasi MCP', style: theme.textTheme.titleSmall),
                        Text('Tarik pembaruan soal, mapel & paket SNBT/TKA.', style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
