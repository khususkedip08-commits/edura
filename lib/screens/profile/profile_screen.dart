import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../about/about_screen.dart';
import '../ai/ai_tutor_screen.dart';
import '../focus/music_screen.dart';
import '../mcp/mcp_sync_screen.dart';
import '../notes/notes_schedule_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  DashboardStats? _stats;
  List<UserProgressRecord> _history = [];
  bool _loading = true;
  int _seenRevision = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    if (_seenRevision != app.dataRevision) {
      _seenRevision = app.dataRevision;
      _load();
    }
  }

  Future<void> _load() async {
    final app = AppScope.of(context);
    final user = app.currentUser;
    if (user == null) return;
    final stats = await app.repository.getDashboardStats(user.id);
    final history = await app.repository.getLearningHistory(user.id);
    if (!mounted) return;
    setState(() {
      _stats = stats;
      _history = history;
      _loading = false;
    });
  }

  Future<void> _editProfileDialog() async {
    final app = AppScope.of(context);
    final profile = app.currentProfile;
    if (profile == null) return;

    final nameCtrl = TextEditingController(text: profile.fullName);
    final photoCtrl = TextEditingController(text: profile.photoUrl ?? '');
    final goalMinCtrl = TextEditingController(text: '${profile.dailyStudyGoalMinutes}');
    final goalFocusCtrl = TextEditingController(text: '${profile.dailyFocusGoalSessions}');
    String level = profile.educationLevel;
    final selectedInterests = profile.interestList.toSet();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          20,
          16,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: StatefulBuilder(
          builder: (ctx, setModalState) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Edit Profil', style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Lengkap'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: photoCtrl,
                  decoration: const InputDecoration(
                    labelText: 'URL Foto Profil (opsional)',
                    hintText: 'https://...',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: level,
                  decoration: const InputDecoration(labelText: 'Jenjang Pendidikan'),
                  items: EduraConstants.educationLevels
                      .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => level = v);
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: goalMinCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Target Belajar (mnt/hari)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: goalFocusCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Target Fokus (sesi/hari)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('Minat Belajar', style: Theme.of(ctx).textTheme.titleSmall),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: EduraConstants.defaultSubjects.map((s) {
                    final name = s['name']!;
                    final active = selectedInterests.contains(name);
                    return FilterChip(
                      label: Text(name, style: const TextStyle(fontSize: 12)),
                      selected: active,
                      onSelected: (v) {
                        setModalState(() {
                          if (v) {
                            selectedInterests.add(name);
                          } else {
                            selectedInterests.remove(name);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Simpan Perubahan'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved == true && nameCtrl.text.trim().isNotEmpty) {
      await app.updateProfile(
        UserProfile(
          userId: profile.userId,
          fullName: nameCtrl.text.trim(),
          photoUrl: photoCtrl.text.trim().isEmpty ? null : photoCtrl.text.trim(),
          educationLevel: level,
          interests: selectedInterests.join(', '),
          dailyStudyGoalMinutes: int.tryParse(goalMinCtrl.text) ?? 60,
          dailyFocusGoalSessions: int.tryParse(goalFocusCtrl.text) ?? 4,
          updatedAt: DateTime.now().toIso8601String(),
        ),
      );
      await _load();
    }
    nameCtrl.dispose();
    photoCtrl.dispose();
    goalMinCtrl.dispose();
    goalFocusCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final user = app.currentUser;
    final profile = app.currentProfile;
    final theme = Theme.of(context);

    if (_loading || user == null || profile == null) {
      return const LoadingStateView(message: 'Memuat profil...');
    }

    final stats = _stats!;
    final unlockedCount = stats.achievements.where((a) => a.unlocked).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil & Progres'),
        actions: [
          IconButton(
            tooltip: 'Edit Profil',
            onPressed: _editProfileDialog,
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            EduraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      EduraAvatar(name: profile.fullName, photoUrl: profile.photoUrl, radius: 28),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(profile.fullName, style: theme.textTheme.titleLarge),
                            Text(user.email, style: theme.textTheme.bodySmall),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              children: [
                                EduraBadge(label: profile.educationLevel),
                                EduraBadge(
                                  label: user.isAdmin ? 'Administrator' : 'Pelajar',
                                  backgroundColor: user.isAdmin
                                      ? EduraColors.blueSoft
                                      : theme.colorScheme.surfaceContainerHighest,
                                  textColor: user.isAdmin
                                      ? EduraColors.navy
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (profile.interestList.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: profile.interestList
                          .map((i) => EduraBadge(
                                label: i,
                                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                                textColor: theme.colorScheme.onSurfaceVariant,
                              ))
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Progress stats
            Row(
              children: [
                Expanded(
                  child: StatTile(
                    icon: Icons.schedule_rounded,
                    label: 'Total Belajar',
                    value: '${stats.totalStudyMinutes} mnt',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                    icon: Icons.task_alt_rounded,
                    label: 'Materi Selesai',
                    value: '${stats.materialsCompleted}',
                    accent: EduraColors.success,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: StatTile(
                    icon: Icons.quiz_outlined,
                    label: 'Kuis Terbaik',
                    value: stats.quizAttemptsCount == 0 ? '-' : '${stats.bestQuizScore}%',
                    subtitle: '${stats.quizAttemptsCount} percobaan',
                    accent: EduraColors.warning,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                    icon: Icons.emoji_events_outlined,
                    label: 'Pencapaian',
                    value: '$unlockedCount/${stats.achievements.length}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Theme selector
            const SectionHeader(title: 'Tampilan Tema'),
            const SizedBox(height: 8),
            EduraCard(
              padding: const EdgeInsets.all(12),
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto_outlined, size: 17),
                    label: Text('Sistem'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_outlined, size: 17),
                    label: Text('Terang'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_outlined, size: 17),
                    label: Text('Gelap'),
                  ),
                ],
                selected: {app.themeMode},
                showSelectedIcon: false,
                onSelectionChanged: (s) => app.setThemeMode(s.first),
              ),
            ),
            const SizedBox(height: 20),

            // Tools & Navigation
            const SectionHeader(title: 'Menu & Alat Bantu'),
            const SizedBox(height: 8),
            EduraCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.edit_note_rounded),
                    title: const Text('Catatan, Tugas & Jadwal'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const NotesScheduleScreen()),
                    ),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.auto_awesome_outlined),
                    title: const Text('EDURA AI Tutor'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AiTutorScreen()),
                    ),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.headphones_outlined),
                    title: const Text('EDURA Music (Spotify)'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const MusicScreen()),
                    ),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.sync_rounded),
                    title: const Text('Sinkronisasi MCP (Soal & Mapel)'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const McpSyncScreen()),
                    ),
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.info_outline_rounded),
                    title: const Text('Tentang EDURA & Owner'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AboutScreen()),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Achievements
            const SectionHeader(title: 'Pencapaian Belajar'),
            const SizedBox(height: 8),
            ...stats.achievements.map((a) {
              final ratio = a.threshold == 0 ? 0.0 : (a.currentValue / a.threshold).clamp(0.0, 1.0);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: EduraCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: a.unlocked
                              ? EduraColors.successSoft
                              : theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          a.unlocked ? Icons.workspace_premium_rounded : Icons.lock_outline_rounded,
                          size: 20,
                          color: a.unlocked
                              ? EduraColors.success
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(a.title, style: theme.textTheme.titleSmall),
                            Text(a.description, style: theme.textTheme.bodySmall),
                            const SizedBox(height: 6),
                            LinearProgressIndicator(value: ratio, minHeight: 5),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${a.currentValue}/${a.threshold}',
                        style: theme.textTheme.labelMedium,
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 20),

            // Learning history
            const SectionHeader(title: 'Riwayat Pembelajaran'),
            const SizedBox(height: 8),
            if (_history.isEmpty)
              EduraCard(
                child: Text(
                  'Belum ada riwayat materi yang dibuka.',
                  style: theme.textTheme.bodySmall,
                ),
              )
            else
              ..._history.take(8).map((h) {
                final dt = DateTime.tryParse(h.lastOpenedAt);
                final dateStr = dt == null ? '' : DateFormat('d MMM y', 'id_ID').format(dt);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: EduraCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(h.materialTitle, style: theme.textTheme.titleSmall),
                              Text('${h.educationLevel} • $dateStr', style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                        EduraBadge(label: h.completed ? 'Selesai' : '${h.progressPercent}%'),
                      ],
                    ),
                  ),
                );
              }),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: EduraColors.danger,
                side: const BorderSide(color: EduraColors.danger),
              ),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Keluar dari Akun?'),
                    content: const Text('Anda dapat masuk kembali kapan saja dengan email dan password.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: EduraColors.danger),
                        onPressed: () => Navigator.of(ctx).pop(true),
                        child: const Text('Keluar'),
                      ),
                    ],
                  ),
                );
                if (ok == true) {
                  await app.logout();
                }
              },
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Keluar (Logout)'),
            ),
          ],
        ),
      ),
    );
  }
}
