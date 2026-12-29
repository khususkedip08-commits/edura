import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../admin/admin_dashboard_screen.dart';
import '../ai/ai_tutor_screen.dart';
import '../focus/music_screen.dart';
import '../learn/material_detail_screen.dart';
import '../learn/quiz_screen.dart';
import '../learn/video_learning_screen.dart';
import '../notes/notes_schedule_screen.dart';

class HomeScreen extends StatefulWidget {
  final ValueChanged<int> onNavigateTab;

  const HomeScreen({super.key, required this.onNavigateTab});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  DashboardStats? _stats;
  List<LearningMaterial> _recommended = [];
  bool _loading = true;
  String? _error;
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
    final profile = app.currentProfile;
    if (user == null || profile == null) return;

    setState(() {
      _loading = _stats == null;
      _error = null;
    });
    try {
      final stats = await app.repository.getDashboardStats(user.id);
      final rec = await app.repository.getMaterials(
        educationLevel: profile.educationLevel,
      );
      final fallback = rec.isEmpty ? await app.repository.getMaterials() : rec;
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _recommended = fallback.take(4).toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat ringkasan belajar: $e';
        _loading = false;
      });
    }
  }

  String _greetingText() {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'Selamat pagi';
    if (hour < 15) return 'Selamat siang';
    if (hour < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final profile = app.currentProfile;
    final theme = Theme.of(context);

    if (_loading) return const LoadingStateView(message: 'Menyiapkan dashboard...');
    if (_error != null) return ErrorStateView(message: _error!, onRetry: _load);

    final stats = _stats!;
    final goalMinutes = profile?.dailyStudyGoalMinutes ?? 60;
    final goalRatio = goalMinutes <= 0
        ? 0.0
        : (stats.todayStudyMinutes / goalMinutes).clamp(0.0, 1.0);
    final overallProgress = stats.totalMaterials == 0
        ? 0.0
        : (stats.materialsCompleted / stats.totalMaterials).clamp(0.0, 1.0);
    final dateLabel = DateFormat('EEEE, d MMMM y', 'id_ID').format(DateTime.now());

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // Top header
          Row(
            children: [
              const EduraLogoMark(size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_greetingText()}, ${profile?.fullName.split(' ').first ?? 'Pelajar'}',
                      style: theme.textTheme.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(dateLabel, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Catatan & Jadwal',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const NotesScheduleScreen()),
                ),
                icon: const Icon(Icons.event_note_outlined),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Navy hero daily target card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: EduraColors.navy,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        profile?.educationLevel ?? 'Umum',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${(goalRatio * 100).round()}% target hari ini',
                      style: TextStyle(
                        color: EduraColors.sky,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  '${stats.todayStudyMinutes} / $goalMinutes menit',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  stats.todayStudyMinutes == 0
                      ? 'Belum ada waktu belajar hari ini. Mulai sesi fokus atau buka materi.'
                      : 'Waktu belajar hari ini terhitung dari sesi fokus dan materi.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: goalRatio,
                    minHeight: 8,
                    backgroundColor: Colors.white.withValues(alpha: 0.15),
                    valueColor: const AlwaysStoppedAnimation(EduraColors.sky),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: EduraColors.blue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                        onPressed: () => widget.onNavigateTab(2),
                        icon: const Icon(Icons.timer_outlined, size: 18),
                        label: const Text('Mulai Fokus'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                        onPressed: () => widget.onNavigateTab(1),
                        icon: const Icon(Icons.menu_book_outlined, size: 18),
                        label: const Text('Buka Materi'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Summary stats grid
          Row(
            children: [
              Expanded(
                child: StatTile(
                  icon: Icons.schedule_rounded,
                  label: 'Total Waktu',
                  value: '${stats.totalStudyMinutes} mnt',
                  subtitle: '${stats.totalFocusSessions} sesi fokus',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatTile(
                  icon: Icons.task_alt_rounded,
                  label: 'Materi Selesai',
                  value: '${stats.materialsCompleted}/${stats.totalMaterials}',
                  subtitle: '${(overallProgress * 100).round()}% progres',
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
                  label: 'Rata-rata Kuis',
                  value: stats.quizAttemptsCount == 0 ? '-' : '${stats.averageQuizScore}%',
                  subtitle: '${stats.quizAttemptsCount} percobaan',
                  accent: EduraColors.warning,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatTile(
                  icon: Icons.style_outlined,
                  label: 'Kartu Jatuh Tempo',
                  value: '${stats.dueFlashcardsCount}',
                  subtitle: '${stats.flashcardReviewsCount} total ulasan',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Quick shortcuts
          const SectionHeader(title: 'Akses Cepat'),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.05,
            children: [
              _ShortcutTile(
                icon: Icons.play_circle_outline_rounded,
                label: 'Video',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const VideoLearningScreen()),
                ),
              ),
              _ShortcutTile(
                icon: Icons.fact_check_outlined,
                label: 'Smart Quiz',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const QuizHubScreen()),
                ),
              ),
              _ShortcutTile(
                icon: Icons.auto_awesome_outlined,
                label: 'AI Tutor',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AiTutorScreen()),
                ),
              ),
              _ShortcutTile(
                icon: Icons.headphones_outlined,
                label: 'Musik',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MusicScreen()),
                ),
              ),
              _ShortcutTile(
                icon: Icons.edit_note_rounded,
                label: 'Catatan',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const NotesScheduleScreen()),
                ),
              ),
              _ShortcutTile(
                icon: app.isAdmin
                    ? Icons.admin_panel_settings_outlined
                    : Icons.psychology_outlined,
                label: app.isAdmin ? 'Admin' : 'Ingatan',
                onTap: () {
                  if (app.isAdmin) {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AdminDashboardScreen()),
                    );
                  } else {
                    widget.onNavigateTab(3);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Last opened material
          const SectionHeader(title: 'Terakhir Dibuka'),
          const SizedBox(height: 8),
          if (stats.lastOpened == null)
            EduraCard(
              child: Row(
                children: [
                  Icon(Icons.history_edu_outlined, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Belum ada materi yang dibuka. Jelajahi menu Belajar untuk memulai.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            )
          else
            EduraCard(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => MaterialDetailScreen(materialId: stats.lastOpened!.materialId),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          stats.lastOpened!.materialTitle,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      EduraBadge(
                        label: stats.lastOpened!.completed
                            ? 'Selesai'
                            : '${stats.lastOpened!.progressPercent}%',
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(stats.lastOpened!.educationLevel, style: theme.textTheme.bodySmall),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: (stats.lastOpened!.progressPercent / 100).clamp(0.0, 1.0),
                      minHeight: 6,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),

          // Today's study schedule
          SectionHeader(
            title: 'Jadwal Hari Ini',
            actionLabel: 'Kelola',
            onAction: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const NotesScheduleScreen(initialTab: 2),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (stats.todaySchedules.isEmpty)
            EduraCard(
              child: Row(
                children: [
                  Icon(Icons.calendar_today_outlined, size: 20, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Tidak ada jadwal belajar untuk hari ini.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            )
          else
            ...stats.todaySchedules.map(
              (sch) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: EduraCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          sch.startTime,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(sch.subjectName, style: theme.textTheme.titleSmall),
                            Text(
                              '${sch.durationMinutes} menit${sch.note.isNotEmpty ? ' • ${sch.note}' : ''}',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      if (sch.reminderEnabled)
                        Icon(
                          Icons.notifications_active_outlined,
                          size: 18,
                          color: theme.colorScheme.secondary,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 20),

          // Recommended materials
          SectionHeader(
            title: 'Rekomendasi Materi',
            actionLabel: 'Lihat Semua',
            onAction: () => widget.onNavigateTab(1),
          ),
          const SizedBox(height: 8),
          if (_recommended.isEmpty)
            EduraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Belum ada materi di katalog', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(
                    app.isAdmin
                        ? 'Sebagai Administrator, Anda dapat menambahkan materi, video, dan kuis melalui Panel Admin.'
                        : 'Admin belum menambahkan materi pembelajaran pada perangkat ini.',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (app.isAdmin) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const AdminDashboardScreen()),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Tambah Materi di Admin'),
                    ),
                  ],
                ],
              ),
            )
          else
            ..._recommended.map(
              (m) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: EduraCard(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => MaterialDetailScreen(materialId: m.id),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          EduraBadge(label: m.educationLevel),
                          const SizedBox(width: 6),
                          EduraBadge(
                            label: m.difficulty,
                            backgroundColor: theme.colorScheme.surfaceContainerHighest,
                            textColor: theme.colorScheme.onSurfaceVariant,
                          ),
                          const Spacer(),
                          Text('${m.estimatedMinutes} mnt', style: theme.textTheme.bodySmall),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(m.title, style: theme.textTheme.titleMedium),
                      if (m.description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          m.description,
                          style: theme.textTheme.bodySmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ShortcutTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return EduraCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: theme.colorScheme.onSecondaryContainer),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurface),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
