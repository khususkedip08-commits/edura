import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../core/security.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';
import 'material_detail_screen.dart';

class QuizHubScreen extends StatefulWidget {
  const QuizHubScreen({super.key});

  @override
  State<QuizHubScreen> createState() => _QuizHubScreenState();
}

class _QuizHubScreenState extends State<QuizHubScreen> {
  List<Quiz> _quizzes = [];
  List<QuizAttempt> _attempts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final app = AppScope.of(context);
    final user = app.currentUser;
    if (user == null) return;
    final quizzes = await app.repository.getQuizzes();
    final attempts = await app.repository.getQuizAttempts(user.id);
    if (!mounted) return;
    setState(() {
      _quizzes = quizzes;
      _attempts = attempts;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Smart Quiz'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Daftar Kuis'),
              Tab(text: 'Riwayat Nilai'),
            ],
          ),
        ),
        body: _loading
            ? const LoadingStateView(message: 'Memuat kuis...')
            : TabBarView(
                children: [
                  _quizzes.isEmpty
                      ? const EmptyStateView(
                          icon: Icons.quiz_outlined,
                          title: 'Belum ada kuis tersedia',
                          message: 'Administrator dapat menambahkan kuis pilihan ganda maupun benar/salah melalui Panel Admin.',
                        )
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: _quizzes.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final quiz = _quizzes[index];
                              return EduraCard(
                                onTap: () async {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => QuizRunnerScreen(quiz: quiz),
                                    ),
                                  );
                                  _load();
                                },
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        EduraBadge(label: quiz.educationLevel),
                                        const SizedBox(width: 6),
                                        EduraBadge(
                                          label: quiz.difficulty,
                                          backgroundColor: theme.colorScheme.surfaceContainerHighest,
                                          textColor: theme.colorScheme.onSurfaceVariant,
                                        ),
                                        const Spacer(),
                                        if (quiz.timeLimitMinutes != null)
                                          Text(
                                            '${quiz.timeLimitMinutes} mnt',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Text(quiz.title, style: theme.textTheme.titleMedium),
                                    if (quiz.description.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(quiz.description, style: theme.textTheme.bodySmall),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                  _attempts.isEmpty
                      ? const EmptyStateView(
                          icon: Icons.history_rounded,
                          title: 'Belum ada riwayat nilai',
                          message: 'Selesaikan kuis untuk melihat hasil, akurasi, dan rekomendasi belajar.',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _attempts.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final a = _attempts[index];
                            final dt = DateTime.tryParse(a.completedAt);
                            final label = dt == null
                                ? a.completedAt
                                : DateFormat('d MMM y, HH:mm', 'id_ID').format(dt);
                            return EduraCard(
                              child: Row(
                                children: [
                                  Container(
                                    width: 52,
                                    height: 52,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: a.scorePercent >= 70
                                          ? EduraColors.successSoft
                                          : EduraColors.warningSoft,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      '${a.scorePercent}%',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: a.scorePercent >= 70
                                            ? EduraColors.success
                                            : EduraColors.warning,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(a.quizTitle, style: theme.textTheme.titleSmall),
                                        Text(
                                          '${a.correctCount}/${a.totalQuestions} benar • $label',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ],
              ),
      ),
    );
  }
}

class QuizRunnerScreen extends StatefulWidget {
  final Quiz quiz;

  const QuizRunnerScreen({super.key, required this.quiz});

  @override
  State<QuizRunnerScreen> createState() => _QuizRunnerScreenState();
}

class _QuizRunnerScreenState extends State<QuizRunnerScreen> {
  List<QuizQuestion> _questions = [];
  final Map<String, int> _answers = {};
  int _index = 0;
  bool _loading = true;
  bool _submitted = false;
  int _remainingSeconds = 0;
  Timer? _timer;
  late DateTime _startedAt;

  @override
  void initState() {
    super.initState();
    _startedAt = DateTime.now();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final app = AppScope.of(context);
    final questions = await app.repository.getQuizQuestions(widget.quiz.id);
    if (!mounted) return;
    setState(() {
      _questions = questions;
      _loading = false;
      if (widget.quiz.timeLimitMinutes != null && widget.quiz.timeLimitMinutes! > 0) {
        _remainingSeconds = widget.quiz.timeLimitMinutes! * 60;
        _startTimer();
      }
    });
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _submitted) {
        t.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        t.cancel();
        _finishQuiz();
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  Future<void> _finishQuiz() async {
    if (_submitted || _questions.isEmpty) return;
    _timer?.cancel();
    int correct = 0;
    final wrongIds = <String>[];
    for (final q in _questions) {
      if (_answers[q.id] == q.correctIndex) {
        correct++;
      } else {
        wrongIds.add(q.id);
      }
    }
    final pct = ((correct / _questions.length) * 100).round();
    final elapsed = DateTime.now().difference(_startedAt).inSeconds;
    final app = AppScope.of(context);
    final user = app.currentUser;
    if (user != null) {
      await app.repository.saveQuizAttempt(
        QuizAttempt(
          id: EduraSecurity.generateId('qat'),
          userId: user.id,
          quizId: widget.quiz.id,
          quizTitle: widget.quiz.title,
          scorePercent: pct,
          correctCount: correct,
          totalQuestions: _questions.length,
          durationSeconds: elapsed,
          wrongQuestionIds: wrongIds.join(','),
          completedAt: DateTime.now().toIso8601String(),
        ),
      );
      app.bumpDataRevision();
    }
    if (!mounted) return;
    setState(() => _submitted = true);
  }

  String _formatTime(int s) {
    final m = s ~/ 60;
    final rem = s % 60;
    return '${m.toString().padLeft(2, '0')}:${rem.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_loading) return const Scaffold(body: LoadingStateView(message: 'Menyiapkan soal...'));
    if (_questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.quiz.title)),
        body: const EmptyStateView(
          icon: Icons.help_outline_rounded,
          title: 'Belum ada soal di kuis ini',
          message: 'Administrator perlu menambahkan minimal 1 soal pada kuis ini.',
        ),
      );
    }

    if (_submitted) {
      int correct = 0;
      for (final q in _questions) {
        if (_answers[q.id] == q.correctIndex) correct++;
      }
      final pct = ((correct / _questions.length) * 100).round();
      final hasMistakes = correct < _questions.length;

      return Scaffold(
        appBar: AppBar(title: const Text('Hasil Kuis')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            EduraCard(
              color: EduraColors.navy,
              child: Column(
                children: [
                  Text(
                    '$pct%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 40,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$correct dari ${_questions.length} jawaban benar',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    pct >= 80
                        ? 'Pemahaman sangat baik. Pertahankan konsistensi Anda.'
                        : 'Tinjau kembali pembahasan soal di bawah untuk memperkuat pemahaman.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.72), fontSize: 12.5),
                  ),
                ],
              ),
            ),
            if (hasMistakes && widget.quiz.materialId != null && widget.quiz.materialId!.isNotEmpty) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => MaterialDetailScreen(materialId: widget.quiz.materialId!),
                  ),
                ),
                icon: const Icon(Icons.menu_book_outlined, size: 18),
                label: const Text('Rekomendasi: Pelajari Ulang Materi Terkait'),
              ),
            ],
            const SizedBox(height: 20),
            const SectionHeader(title: 'Pembahasan Jawaban'),
            const SizedBox(height: 10),
            ..._questions.asMap().entries.map((entry) {
              final i = entry.key;
              final q = entry.value;
              final picked = _answers[q.id];
              final isCorrect = picked == q.correctIndex;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: EduraCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          EduraBadge(
                            label: isCorrect ? 'Benar' : 'Salah',
                            backgroundColor:
                                isCorrect ? EduraColors.successSoft : EduraColors.dangerSoft,
                            textColor: isCorrect ? EduraColors.success : EduraColors.danger,
                          ),
                          const SizedBox(width: 8),
                          Text('Soal ${i + 1}', style: theme.textTheme.labelMedium),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(q.prompt, style: theme.textTheme.titleSmall),
                      const SizedBox(height: 6),
                      Text(
                        'Jawaban Anda: ${picked != null && picked < q.options.length ? q.options[picked] : 'Tidak dijawab'}',
                        style: theme.textTheme.bodySmall,
                      ),
                      Text(
                        'Kunci: ${q.correctIndex < q.options.length ? q.options[q.correctIndex] : '-'}',
                        style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (q.explanation.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(q.explanation, style: theme.textTheme.bodySmall),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Selesai & Kembali'),
            ),
          ],
        ),
      );
    }

    final q = _questions[_index];
    final selected = _answers[q.id];

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.quiz.title),
        actions: [
          if (_remainingSeconds > 0)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: EduraBadge(
                  icon: Icons.timer_outlined,
                  label: _formatTime(_remainingSeconds),
                  backgroundColor: _remainingSeconds < 60
                      ? EduraColors.dangerSoft
                      : theme.colorScheme.primaryContainer,
                  textColor: _remainingSeconds < 60
                      ? EduraColors.danger
                      : theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: (_index + 1) / _questions.length,
                minHeight: 7,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  'Pertanyaan ${_index + 1} dari ${_questions.length}',
                  style: theme.textTheme.labelMedium,
                ),
                const Spacer(),
                EduraBadge(
                  label: q.type == 'true_false' ? 'Benar / Salah' : 'Pilihan Ganda',
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView(
                children: [
                  EduraCard(
                    child: Text(q.prompt, style: theme.textTheme.titleMedium?.copyWith(height: 1.45)),
                  ),
                  const SizedBox(height: 14),
                  ...q.options.asMap().entries.map((entry) {
                    final optIdx = entry.key;
                    final optText = entry.value;
                    final isChosen = selected == optIdx;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: EduraCard(
                        onTap: () => setState(() => _answers[q.id] = optIdx),
                        color: isChosen ? theme.colorScheme.primaryContainer : null,
                        side: isChosen
                            ? BorderSide(color: theme.colorScheme.secondary, width: 1.5)
                            : null,
                        child: Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isChosen
                                    ? theme.colorScheme.secondary
                                    : theme.colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                String.fromCharCode(65 + optIdx),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                  color: isChosen
                                      ? Colors.white
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: Text(optText, style: theme.textTheme.bodyMedium)),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
            Row(
              children: [
                if (_index > 0) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() => _index--),
                      child: const Text('Sebelumnya'),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton(
                    onPressed: _index + 1 < _questions.length
                        ? () => setState(() => _index++)
                        : _finishQuiz,
                    child: Text(_index + 1 < _questions.length ? 'Selanjutnya' : 'Selesaikan Kuis'),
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
