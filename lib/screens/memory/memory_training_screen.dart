import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../core/security.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';

class MemoryTrainingTabView extends StatefulWidget {
  const MemoryTrainingTabView({super.key});

  @override
  State<MemoryTrainingTabView> createState() => _MemoryTrainingTabViewState();
}

class _MemoryTrainingTabViewState extends State<MemoryTrainingTabView> {
  List<MemoryScore> _scores = [];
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
    final list = await app.repository.getMemoryScores(user.id, limit: 15);
    if (!mounted) return;
    setState(() {
      _scores = list;
      _loading = false;
    });
  }

  String _gameLabel(String key) => switch (key) {
        'pairs' => 'Mencocokkan Pasangan',
        'sequence' => 'Mengingat Urutan',
        'concentration' => 'Latihan Konsentrasi',
        _ => key,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        _GameCard(
          icon: Icons.grid_view_rounded,
          title: 'Mencocokkan Pasangan',
          subtitle: 'Latih memori visual dengan mencocokkan simbol yang sama. Tersedia 3 tingkat kesulitan.',
          onPlay: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PairsMemoryGameScreen()),
            );
            _load();
          },
        ),
        const SizedBox(height: 10),
        _GameCard(
          icon: Icons.format_list_numbered_rounded,
          title: 'Mengingat Urutan',
          subtitle: 'Perhatikan urutan kotak yang menyala lalu ulangi kembali dengan tepat. Level meningkat otomatis.',
          onPlay: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SequenceMemoryGameScreen()),
            );
            _load();
          },
        ),
        const SizedBox(height: 10),
        _GameCard(
          icon: Icons.center_focus_weak_rounded,
          title: 'Latihan Konsentrasi',
          subtitle: 'Urutkan angka acak dari terkecil ke terbesar secepat mungkin untuk melatih fokus visual.',
          onPlay: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ConcentrationGameScreen()),
            );
            _load();
          },
        ),
        const SizedBox(height: 22),
        const SectionHeader(title: 'Statistik Perkembangan'),
        const SizedBox(height: 8),
        if (_loading)
          const LoadingStateView(message: 'Memuat riwayat skor...')
        else if (_scores.isEmpty)
          EduraCard(
            child: Text(
              'Belum ada sesi latihan memori. Mainkan salah satu permainan di atas untuk mulai mencatat perkembangan Anda.',
              style: theme.textTheme.bodySmall,
            ),
          )
        else
          ..._scores.take(10).map((s) {
            final dt = DateTime.tryParse(s.playedAt);
            final dateStr = dt == null ? '' : DateFormat('d MMM, HH:mm', 'id_ID').format(dt);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: EduraCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${s.score}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_gameLabel(s.gameType), style: theme.textTheme.titleSmall),
                          Text(
                            'Level ${s.difficultyLevel} • ${s.durationSeconds} dtk • $dateStr',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _GameCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onPlay;

  const _GameCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return EduraCard(
      onTap: onPlay,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: theme.colorScheme.onSecondaryContainer, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(subtitle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}

// ==================== GAME 1: PAIRS MEMORY ====================
class PairsMemoryGameScreen extends StatefulWidget {
  const PairsMemoryGameScreen({super.key});

  @override
  State<PairsMemoryGameScreen> createState() => _PairsMemoryGameScreenState();
}

class _PairsMemoryGameScreenState extends State<PairsMemoryGameScreen> {
  static const List<IconData> _iconPool = [
    Icons.science_outlined,
    Icons.calculate_outlined,
    Icons.auto_stories_outlined,
    Icons.public_outlined,
    Icons.memory_rounded,
    Icons.lightbulb_outline_rounded,
    Icons.bolt_rounded,
    Icons.architecture_rounded,
    Icons.biotech_outlined,
    Icons.analytics_outlined,
  ];

  int _level = 1; // 1=4 pairs, 2=6 pairs, 3=8 pairs
  List<IconData> _cards = [];
  Set<int> _matched = {};
  List<int> _flipped = [];
  int _moves = 0;
  bool _busy = false;
  late DateTime _startedAt;

  @override
  void initState() {
    super.initState();
    _setupLevel(1);
  }

  void _setupLevel(int level) {
    final pairCount = switch (level) {
      1 => 4,
      2 => 6,
      _ => 8,
    };
    final selected = _iconPool.take(pairCount).toList();
    final deck = [...selected, ...selected]..shuffle(Random());
    setState(() {
      _level = level;
      _cards = deck;
      _matched = {};
      _flipped = [];
      _moves = 0;
      _busy = false;
      _startedAt = DateTime.now();
    });
  }

  Future<void> _onTapCard(int idx) async {
    if (_busy || _matched.contains(idx) || _flipped.contains(idx)) return;
    setState(() => _flipped.add(idx));
    if (_flipped.length == 2) {
      _moves++;
      final a = _flipped[0];
      final b = _flipped[1];
      if (_cards[a] == _cards[b]) {
        setState(() {
          _matched.addAll([a, b]);
          _flipped.clear();
        });
        if (_matched.length == _cards.length) {
          final elapsed = DateTime.now().difference(_startedAt).inSeconds.clamp(1, 3600);
          final score = max(20, (_level * 120) - (_moves * 4));
          final app = AppScope.of(context);
          final user = app.currentUser;
          if (user != null) {
            await app.repository.saveMemoryScore(
              MemoryScore(
                id: EduraSecurity.generateId('msc'),
                userId: user.id,
                gameType: 'pairs',
                difficultyLevel: _level,
                score: score,
                durationSeconds: elapsed,
                playedAt: DateTime.now().toIso8601String(),
              ),
            );
            app.bumpDataRevision();
          }
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Level $_level selesai! Skor: $score ($_moves langkah)')),
          );
        }
      } else {
        setState(() => _busy = true);
        await Future.delayed(const Duration(milliseconds: 650));
        if (!mounted) return;
        setState(() {
          _flipped.clear();
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final crossAxis = _level == 1 ? 2 : 4;
    final done = _matched.length == _cards.length && _cards.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Mencocokkan Pasangan')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 1, label: Text('Level 1')),
                ButtonSegment(value: 2, label: Text('Level 2')),
                ButtonSegment(value: 3, label: Text('Level 3')),
              ],
              selected: {_level},
              showSelectedIcon: false,
              onSelectionChanged: (s) => _setupLevel(s.first),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Langkah: $_moves', style: theme.textTheme.titleSmall),
                Text('Cocok: ${_matched.length ~/ 2}/${_cards.length ~/ 2}', style: theme.textTheme.titleSmall),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: GridView.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxis,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                itemCount: _cards.length,
                itemBuilder: (context, idx) {
                  final open = _flipped.contains(idx) || _matched.contains(idx);
                  final isMatch = _matched.contains(idx);
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _onTapCard(idx),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      decoration: BoxDecoration(
                        color: isMatch
                            ? EduraColors.successSoft
                            : (open ? theme.colorScheme.primaryContainer : EduraColors.navy),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isMatch ? EduraColors.success : theme.colorScheme.outline,
                        ),
                      ),
                      child: Icon(
                        open ? _cards[idx] : Icons.question_mark_rounded,
                        size: 32,
                        color: isMatch
                            ? EduraColors.success
                            : (open ? EduraColors.navy : Colors.white70),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (done)
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => _setupLevel(_level < 3 ? _level + 1 : 1),
                icon: const Icon(Icons.replay_rounded),
                label: Text(_level < 3 ? 'Lanjut ke Level ${_level + 1}' : 'Main Ulang'),
              ),
          ],
        ),
      ),
    );
  }
}

// ==================== GAME 2: SEQUENCE MEMORY ====================
class SequenceMemoryGameScreen extends StatefulWidget {
  const SequenceMemoryGameScreen({super.key});

  @override
  State<SequenceMemoryGameScreen> createState() => _SequenceMemoryGameScreenState();
}

class _SequenceMemoryGameScreenState extends State<SequenceMemoryGameScreen> {
  final Random _rng = Random();
  List<int> _sequence = [];
  int _inputIndex = 0;
  int _activeTile = -1;
  bool _showing = false;
  bool _playing = false;
  bool _gameOver = false;
  int _level = 0;
  late DateTime _startedAt;

  Future<void> _startNewGame() async {
    _startedAt = DateTime.now();
    _sequence = [];
    _level = 0;
    _gameOver = false;
    await _nextRound();
  }

  Future<void> _nextRound() async {
    setState(() {
      _level++;
      _sequence.add(_rng.nextInt(9));
      _inputIndex = 0;
      _playing = true;
      _showing = true;
    });
    await Future.delayed(const Duration(milliseconds: 500));
    for (final tile in _sequence) {
      if (!mounted) return;
      setState(() => _activeTile = tile);
      await Future.delayed(const Duration(milliseconds: 480));
      if (!mounted) return;
      setState(() => _activeTile = -1);
      await Future.delayed(const Duration(milliseconds: 180));
    }
    if (!mounted) return;
    setState(() => _showing = false);
  }

  Future<void> _onTileTap(int idx) async {
    if (!_playing || _showing || _gameOver) return;
    setState(() => _activeTile = idx);
    Future.delayed(const Duration(milliseconds: 180), () {
      if (mounted) setState(() => _activeTile = -1);
    });

    if (idx == _sequence[_inputIndex]) {
      _inputIndex++;
      if (_inputIndex >= _sequence.length) {
        await Future.delayed(const Duration(milliseconds: 400));
        await _nextRound();
      }
    } else {
      final elapsed = DateTime.now().difference(_startedAt).inSeconds.clamp(1, 3600);
      final achieved = max(0, _level - 1);
      final score = achieved * 25;
      setState(() {
        _playing = false;
        _gameOver = true;
      });
      if (achieved > 0) {
        final app = AppScope.of(context);
        final user = app.currentUser;
        if (user != null) {
          await app.repository.saveMemoryScore(
            MemoryScore(
              id: EduraSecurity.generateId('msc'),
              userId: user.id,
              gameType: 'sequence',
              difficultyLevel: achieved,
              score: score,
              durationSeconds: elapsed,
              playedAt: DateTime.now().toIso8601String(),
            ),
          );
          app.bumpDataRevision();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Mengingat Urutan')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              _gameOver
                  ? 'Urutan keliru di Level $_level'
                  : (!_playing
                      ? 'Tekan Mulai untuk melihat urutan kotak'
                      : (_showing ? 'Perhatikan urutan yang menyala...' : 'Ulangi urutan (${_inputIndex + 1}/${_sequence.length})')),
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            EduraBadge(label: 'Level $_level'),
            const SizedBox(height: 24),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: 9,
                    itemBuilder: (context, idx) {
                      final lit = _activeTile == idx;
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _onTileTap(idx),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          decoration: BoxDecoration(
                            color: lit ? EduraColors.blue : theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: lit ? EduraColors.sky : theme.colorScheme.outline,
                              width: lit ? 2 : 1,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: _showing ? null : _startNewGame,
              child: Text(_gameOver ? 'Main Lagi' : (_playing ? 'Ulangi dari Awal' : 'Mulai')),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== GAME 3: CONCENTRATION (SCHULTE TABLE) ====================
class ConcentrationGameScreen extends StatefulWidget {
  const ConcentrationGameScreen({super.key});

  @override
  State<ConcentrationGameScreen> createState() => _ConcentrationGameScreenState();
}

class _ConcentrationGameScreenState extends State<ConcentrationGameScreen> {
  int _gridSize = 4; // 4x4=16, 5x5=25
  List<int> _numbers = [];
  int _expected = 1;
  bool _completed = false;
  int _elapsedSeconds = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _setup(4);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _setup(int size) {
    _timer?.cancel();
    final nums = List.generate(size * size, (i) => i + 1)..shuffle(Random());
    setState(() {
      _gridSize = size;
      _numbers = nums;
      _expected = 1;
      _completed = false;
      _elapsedSeconds = 0;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_completed) {
        setState(() => _elapsedSeconds++);
      }
    });
  }

  Future<void> _tapNumber(int n) async {
    if (_completed || n != _expected) return;
    if (_expected == _numbers.length) {
      _timer?.cancel();
      final score = max(30, (_gridSize * 60) - _elapsedSeconds);
      setState(() => _completed = true);
      final app = AppScope.of(context);
      final user = app.currentUser;
      if (user != null) {
        await app.repository.saveMemoryScore(
          MemoryScore(
            id: EduraSecurity.generateId('msc'),
            userId: user.id,
            gameType: 'concentration',
            difficultyLevel: _gridSize - 3,
            score: score,
            durationSeconds: max(1, _elapsedSeconds),
            playedAt: DateTime.now().toIso8601String(),
          ),
        );
        app.bumpDataRevision();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Selesai dalam $_elapsedSeconds detik! Skor: $score')),
      );
    } else {
      setState(() => _expected++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Latihan Konsentrasi')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 4, label: Text('4 × 4 (Dasar)')),
                ButtonSegment(value: 5, label: Text('5 × 5 (Tantangan)')),
              ],
              selected: {_gridSize},
              showSelectedIcon: false,
              onSelectionChanged: (s) => _setup(s.first),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _completed ? 'Selesai!' : 'Cari angka: $_expected',
                  style: theme.textTheme.titleMedium,
                ),
                EduraBadge(icon: Icons.timer_outlined, label: '$_elapsedSeconds dtk'),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: _gridSize,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: _numbers.length,
                    itemBuilder: (context, idx) {
                      final n = _numbers[idx];
                      final found = n < _expected || _completed;
                      return InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _tapNumber(n),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: found
                                ? theme.colorScheme.surfaceContainerHighest
                                : theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: theme.colorScheme.outline),
                          ),
                          child: Text(
                            '$n',
                            style: TextStyle(
                              fontSize: _gridSize == 4 ? 20 : 16,
                              fontWeight: FontWeight.w700,
                              color: found
                                  ? theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.45)
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: () => _setup(_gridSize),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Acak Ulang'),
            ),
          ],
        ),
      ),
    );
  }
}
