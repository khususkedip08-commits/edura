import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../core/security.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services/ambient_audio_service.dart';
import '../../state/app_controller.dart';
import '../memory/flashcards_screen.dart';
import '../learn/quiz_screen.dart';
import 'music_screen.dart';

/// Strict Focus Mode lockdown screen.
/// Prevents exiting (`PopScope(canPop: false)`) until the active focus task
/// and/or Pomodoro timer is completed. Includes built-in Musik, Card Memory, and Soal tabs.
class FocusLockdownScreen extends StatefulWidget {
  final String taskTitle;
  final int focusMinutes;
  final int breakMinutes;
  final String initialSound;

  const FocusLockdownScreen({
    super.key,
    required this.taskTitle,
    required this.focusMinutes,
    required this.breakMinutes,
    this.initialSound = 'none',
  });

  @override
  State<FocusLockdownScreen> createState() => _FocusLockdownScreenState();
}

class _FocusLockdownScreenState extends State<FocusLockdownScreen> {
  final AmbientAudioService _audio = AmbientAudioService();
  Timer? _timer;
  late int _remainingSeconds;
  late DateTime _startedAt;
  bool _isRunning = true;
  bool _timerCompleted = false;
  bool _taskCompleted = false;
  String _ambientSound = 'none';
  double _volume = 0.5;
  int _tabIndex = 0;

  List<FlashcardDeck> _decks = [];
  List<Quiz> _quizzes = [];

  @override
  void initState() {
    super.initState();
    _remainingSeconds = widget.focusMinutes * 60;
    _startedAt = DateTime.now();
    _ambientSound = widget.initialSound;
    _startTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_ambientSound != 'none') {
        _audio.play(_ambientSound);
      }
      _loadResources();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _audio.dispose();
    super.dispose();
  }

  Future<void> _loadResources() async {
    final app = AppScope.of(context);
    final user = app.currentUser;
    if (user == null) return;
    final decks = await app.repository.getFlashcardDecks(user.id);
    final quizzes = await app.repository.getQuizzes();
    if (!mounted) return;
    setState(() {
      _decks = decks;
      _quizzes = quizzes;
    });
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (!_isRunning) return;
      if (_remainingSeconds <= 1) {
        t.cancel();
        _onTimerFinished();
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  Future<void> _onTimerFinished() async {
    await _audio.stop();
    if (!mounted) return;
    final app = AppScope.of(context);
    final user = app.currentUser;
    if (user != null) {
      await app.repository.saveFocusSession(
        FocusSession(
          id: EduraSecurity.generateId('fcs'),
          userId: user.id,
          durationMinutes: widget.focusMinutes,
          breakMinutes: widget.breakMinutes,
          ambientSound: _ambientSound,
          completed: 1,
          startedAt: _startedAt.toIso8601String(),
          completedAt: DateTime.now().toIso8601String(),
        ),
      );
      app.bumpDataRevision();
    }
    if (!mounted) return;
    setState(() {
      _remainingSeconds = 0;
      _isRunning = false;
      _timerCompleted = true;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Timer fokus selesai! Tandai tugas selesai untuk keluar.')),
    );
  }

  bool get _canExit => _taskCompleted || _timerCompleted;

  void _attemptExit() {
    if (_canExit) {
      Navigator.of(context).pop(true);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Mode Fokus terkunci! Selesaikan tugas atau tunggu timer selesai untuk keluar.',
        ),
      ),
    );
  }

  Future<void> _selectSound(String key) async {
    setState(() => _ambientSound = key);
    if (key == 'none') {
      await _audio.stop();
    } else {
      await _audio.play(key);
    }
  }

  String _formatClock(int sec) {
    final m = sec ~/ 60;
    final r = sec % 60;
    return '${m.toString().padLeft(2, '0')}:${r.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final total = (widget.focusMinutes * 60).clamp(1, 36000);
    final progress = (1 - (_remainingSeconds / total)).clamp(0.0, 1.0);
    final theme = Theme.of(context);

    return PopScope(
      canPop: _canExit,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _attemptExit();
        }
      },
      child: EduraGlassBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: Row(
              children: [
                Icon(
                  _canExit ? Icons.lock_open_rounded : Icons.lock_rounded,
                  size: 18,
                  color: _canExit ? EduraColors.success : EduraColors.blue,
                ),
                const SizedBox(width: 8),
                const Text('Mode Fokus Terkunci'),
              ],
            ),
            actions: [
              TextButton.icon(
                onPressed: _attemptExit,
                icon: Icon(_canExit ? Icons.exit_to_app_rounded : Icons.lock_outline_rounded, size: 18),
                label: Text(_canExit ? 'Selesai & Keluar' : 'Terkunci'),
              ),
            ],
          ),
          body: IndexedStack(
            index: _tabIndex,
            children: [
              // TAB 0: Timer & Task
              ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  EduraCard(
                    child: Column(
                      children: [
                        EduraBadge(
                          icon: Icons.flag_outlined,
                          label: widget.taskTitle,
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: 210,
                          height: 210,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox.expand(
                                child: CircularProgressIndicator(
                                  value: progress,
                                  strokeWidth: 10,
                                  backgroundColor: theme.colorScheme.outline.withValues(alpha: 0.35),
                                  valueColor: AlwaysStoppedAnimation(
                                    _timerCompleted ? EduraColors.success : EduraColors.blue,
                                  ),
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _formatClock(_remainingSeconds),
                                    style: theme.textTheme.headlineLarge?.copyWith(
                                      fontSize: 42,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                  Text(
                                    _timerCompleted
                                        ? 'Waktu selesai'
                                        : (_isRunning ? 'Fokus berjalan' : 'Dijeda'),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            FilledButton.icon(
                              onPressed: _timerCompleted
                                  ? null
                                  : () => setState(() => _isRunning = !_isRunning),
                              icon: Icon(_isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded),
                              label: Text(_isRunning ? 'Jeda' : 'Lanjut'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  EduraCard(
                    child: CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _taskCompleted,
                      title: Text(
                        'Tugas selesai: ${widget.taskTitle}',
                        style: theme.textTheme.titleSmall,
                      ),
                      subtitle: Text(
                        _canExit
                            ? 'Kunci sudah terbuka. Anda dapat keluar dari Mode Fokus.'
                            : 'Centang jika tugas sudah benar-benar Anda selesaikan untuk membuka kunci.',
                        style: theme.textTheme.bodySmall,
                      ),
                      onChanged: (v) async {
                        final done = v ?? false;
                        setState(() => _taskCompleted = done);
                        if (done && !_timerCompleted) {
                          final app = AppScope.of(context);
                          final user = app.currentUser;
                          final elapsedMin = DateTime.now()
                              .difference(_startedAt)
                              .inMinutes
                              .clamp(1, widget.focusMinutes);
                          if (user != null) {
                            await app.repository.saveFocusSession(
                              FocusSession(
                                id: EduraSecurity.generateId('fcs'),
                                userId: user.id,
                                durationMinutes: elapsedMin,
                                breakMinutes: widget.breakMinutes,
                                ambientSound: _ambientSound,
                                completed: 1,
                                startedAt: _startedAt.toIso8601String(),
                                completedAt: DateTime.now().toIso8601String(),
                              ),
                            );
                            app.bumpDataRevision();
                          }
                        }
                      },
                    ),
                  ),
                ],
              ),

              // TAB 1: Musik inside Focus Mode
              ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  const SectionHeader(title: 'Audio Fokus (Offline)'),
                  const SizedBox(height: 8),
                  EduraCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ('none', 'Mati', Icons.volume_off_outlined),
                            ('rain', 'Hujan', Icons.water_drop_outlined),
                            ('nature', 'Alam', Icons.park_outlined),
                            ('fan', 'Kipas', Icons.air_rounded),
                          ].map((item) {
                            return ChoiceChip(
                              avatar: Icon(item.$3, size: 16),
                              label: Text(item.$2),
                              selected: _ambientSound == item.$1,
                              onSelected: (_) => _selectSound(item.$1),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(Icons.volume_down_outlined, size: 18),
                            Expanded(
                              child: Slider(
                                value: _volume,
                                onChanged: (v) {
                                  setState(() => _volume = v);
                                  _audio.setVolume(v);
                                },
                              ),
                            ),
                            const Icon(Icons.volume_up_outlined, size: 18),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  EduraCard(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const MusicScreen()),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.headphones_outlined, color: EduraColors.blue),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Buka EDURA Music (Spotify)', style: theme.textTheme.titleSmall),
                              Text('Pilih playlist fokus resmi Anda tanpa keluar dari sesi.', style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
                ],
              ),

              // TAB 2: Card Memory inside Focus Mode
              ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  const SectionHeader(title: 'Card Memory (Latihan Daya Ingat)'),
                  const SizedBox(height: 8),
                  if (_decks.isEmpty)
                    const EmptyStateView(
                      icon: Icons.style_outlined,
                      title: 'Belum ada deck flashcard',
                      message: 'Buat deck di menu Ingatan agar dapat diulang langsung di dalam Mode Fokus.',
                    )
                  else
                    ..._decks.map(
                      (d) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: EduraCard(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => DeckDetailScreen(deck: d)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.style_outlined, color: EduraColors.blue),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(d.title, style: theme.textTheme.titleSmall),
                                    Text('${d.cardCount} kartu • ${d.dueCount} jatuh tempo', style: theme.textTheme.bodySmall),
                                  ],
                                ),
                              ),
                              const Icon(Icons.play_arrow_rounded),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),

              // TAB 3: Soal-soal inside Focus Mode
              ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  const SectionHeader(title: 'Latihan Soal Cepat'),
                  const SizedBox(height: 8),
                  if (_quizzes.isEmpty)
                    const EmptyStateView(
                      icon: Icons.quiz_outlined,
                      title: 'Belum ada soal tersedia',
                      message: 'Push soal melalui MCP Server atau tambahkan lewat Panel Admin.',
                    )
                  else
                    ..._quizzes.map(
                      (q) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: EduraCard(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => QuizRunnerScreen(quiz: q)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.fact_check_outlined, color: EduraColors.blue),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(q.title, style: theme.textTheme.titleSmall),
                                    Text('${q.educationLevel} • ${q.difficulty}', style: theme.textTheme.bodySmall),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tabIndex,
            onDestinationSelected: (i) => setState(() => _tabIndex = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.timer_outlined), label: 'Timer'),
              NavigationDestination(icon: Icon(Icons.music_note_outlined), label: 'Musik'),
              NavigationDestination(icon: Icon(Icons.style_outlined), label: 'Memory'),
              NavigationDestination(icon: Icon(Icons.quiz_outlined), label: 'Soal'),
            ],
          ),
        ),
      ),
    );
  }
}
