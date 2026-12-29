import 'package:material_ui/material_ui.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../learn/quiz_screen.dart';
import '../mcp/mcp_sync_screen.dart';

/// Exam Prep Hub for SNBT, Prediksi SNBT, and Simulasi TKA.
/// Pulls real quizzes from SQLite (added via Admin or pushed via MCP server).
class ExamPrepScreen extends StatefulWidget {
  final int initialTab;

  const ExamPrepScreen({super.key, this.initialTab = 0});

  @override
  State<ExamPrepScreen> createState() => _ExamPrepScreenState();
}

class _ExamPrepScreenState extends State<ExamPrepScreen> {
  static const List<String> _snbtSubtests = [
    'Penalaran Umum',
    'Pengetahuan & Pemahaman Umum',
    'Pemahaman Bacaan & Menulis',
    'Pengetahuan Kuantitatif',
    'Literasi Bahasa Indonesia',
    'Literasi Bahasa Inggris',
    'Penalaran Matematika',
  ];

  List<Quiz> _quizzes = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final app = AppScope.of(context);
    final list = await app.repository.getQuizzes();
    if (!mounted) return;
    setState(() {
      _quizzes = list;
      _loading = false;
    });
  }

  List<Quiz> _filter(String mode) {
    return _quizzes.where((q) {
      final hay = '${q.title} ${q.description}'.toLowerCase();
      return switch (mode) {
        'prediksi' => hay.contains('prediksi') && hay.contains('snbt'),
        'tka' => hay.contains('tka'),
        _ => hay.contains('snbt') && !hay.contains('prediksi'),
      };
    }).toList();
  }

  Widget _quizList(List<Quiz> items, String emptyTitle, String emptyMessage) {
    final theme = Theme.of(context);
    if (_loading) return const LoadingStateView(message: 'Memuat paket ujian...');
    if (items.isEmpty) {
      return EmptyStateView(
        icon: Icons.assignment_outlined,
        title: emptyTitle,
        message: emptyMessage,
        actionLabel: 'Sinkronkan via MCP / JSON',
        onAction: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const McpSyncScreen()),
          );
          _load();
        },
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, idx) {
          final q = items[idx];
          return EduraCard(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => QuizRunnerScreen(quiz: q)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    EduraBadge(label: q.educationLevel),
                    const SizedBox(width: 6),
                    EduraBadge(
                      label: q.difficulty,
                      backgroundColor: theme.colorScheme.surfaceContainerHighest,
                      textColor: theme.colorScheme.onSurfaceVariant,
                    ),
                    const Spacer(),
                    if (q.timeLimitMinutes != null)
                      EduraBadge(
                        icon: Icons.timer_outlined,
                        label: '${q.timeLimitMinutes} mnt',
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(q.title, style: theme.textTheme.titleMedium),
                if (q.description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(q.description, style: theme.textTheme.bodySmall),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DefaultTabController(
      length: 3,
      initialIndex: widget.initialTab.clamp(0, 2),
      child: EduraGlassBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: const Text('SNBT & Simulasi TKA'),
            actions: [
              IconButton(
                tooltip: 'Sinkronkan Soal (MCP)',
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const McpSyncScreen()),
                  );
                  _load();
                },
                icon: const Icon(Icons.sync_rounded),
              ),
            ],
            bottom: const TabBar(
              tabs: [
                Tab(text: 'SNBT'),
                Tab(text: 'Prediksi SNBT'),
                Tab(text: 'Simulasi TKA'),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              // TAB 1: SNBT subtests + matching quizzes
              ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  const SectionHeader(title: 'Cakupan Subtes SNBT'),
                  const SizedBox(height: 8),
                  EduraCard(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _snbtSubtests
                          .map((s) => EduraBadge(
                                label: s,
                                backgroundColor: theme.colorScheme.secondaryContainer,
                                textColor: theme.colorScheme.onSecondaryContainer,
                              ))
                          .toList(),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const SectionHeader(title: 'Latihan Soal SNBT'),
                  const SizedBox(height: 8),
                  if (_filter('snbt').isEmpty)
                    EduraCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Belum ada paket soal SNBT', style: theme.textTheme.titleSmall),
                          const SizedBox(height: 4),
                          Text(
                            'Push paket soal SNBT melalui MCP Server atau tambahkan lewat Panel Admin dengan kata "SNBT" pada judul kuis.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    )
                  else
                    ..._filter('snbt').map(
                      (q) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: EduraCard(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => QuizRunnerScreen(quiz: q)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.school_outlined, color: EduraColors.blue),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(q.title, style: theme.textTheme.titleSmall),
                                    Text('${q.difficulty} • ${q.timeLimitMinutes ?? '-'} mnt', style: theme.textTheme.bodySmall),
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

              // TAB 2: Prediksi SNBT
              _quizList(
                _filter('prediksi'),
                'Belum ada Prediksi SNBT',
                'Push paket kuis dengan judul "Prediksi SNBT" melalui MCP Server atau Panel Admin untuk mulai berlatih.',
              ),

              // TAB 3: Simulasi TKA
              _quizList(
                _filter('tka'),
                'Belum ada Simulasi TKA',
                'Push paket kuis dengan kata "TKA" melalui MCP Server atau Panel Admin untuk memulai simulasi dengan timer.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
