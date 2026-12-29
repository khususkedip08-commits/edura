import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../core/constants.dart';
import '../../core/security.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';

class FlashcardsTabView extends StatefulWidget {
  const FlashcardsTabView({super.key});

  @override
  State<FlashcardsTabView> createState() => _FlashcardsTabViewState();
}

class _FlashcardsTabViewState extends State<FlashcardsTabView> {
  List<FlashcardDeck> _decks = [];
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
    final decks = await app.repository.getFlashcardDecks(user.id);
    if (!mounted) return;
    setState(() {
      _decks = decks;
      _loading = false;
    });
  }

  Future<void> _createDeckDialog() async {
    final app = AppScope.of(context);
    final user = app.currentUser;
    if (user == null) return;
    final subjects = await app.repository.getSubjects();
    if (!mounted) return;

    final titleCtrl = TextEditingController();
    final categoryCtrl = TextEditingController(text: 'Konsep Inti');
    String? subjectId = subjects.isNotEmpty ? subjects.first.id : null;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Deck Flashcard Baru'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Deck'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: categoryCtrl,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: subjectId,
                  decoration: const InputDecoration(labelText: 'Mata Pelajaran'),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('Umum')),
                    ...subjects.map(
                      (s) => DropdownMenuItem<String?>(value: s.id, child: Text(s.name)),
                    ),
                  ],
                  onChanged: (v) => setModalState(() => subjectId = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Buat Deck')),
          ],
        ),
      ),
    );

    if (saved == true && titleCtrl.text.trim().isNotEmpty) {
      await app.repository.createFlashcardDeck(
        FlashcardDeck(
          id: EduraSecurity.generateId('dck'),
          userId: user.id,
          subjectId: subjectId,
          title: titleCtrl.text.trim(),
          category: categoryCtrl.text.trim().isEmpty ? 'Umum' : categoryCtrl.text.trim(),
          createdAt: DateTime.now().toIso8601String(),
        ),
      );
      await _load();
    }
    titleCtrl.dispose();
    categoryCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_deck',
        onPressed: _createDeckDialog,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Deck Baru'),
      ),
      body: _loading
          ? const LoadingStateView(message: 'Memuat deck flashcard...')
          : _decks.isEmpty
              ? EmptyStateView(
                  icon: Icons.style_outlined,
                  title: 'Belum ada deck flashcard',
                  message: 'Buat deck berdasarkan mata pelajaran lalu ulangi kartu dengan algoritma Spaced Repetition (SM-2).',
                  actionLabel: 'Buat Deck Pertama',
                  onAction: _createDeckDialog,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                    itemCount: _decks.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final d = _decks[index];
                      final pct = d.cardCount == 0 ? 0.0 : (d.masteredCount / d.cardCount).clamp(0.0, 1.0);
                      return EduraCard(
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => DeckDetailScreen(deck: d),
                            ),
                          );
                          _load();
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                EduraBadge(label: d.category),
                                const SizedBox(width: 6),
                                if (d.dueCount > 0)
                                  EduraBadge(
                                    label: '${d.dueCount} jatuh tempo',
                                    backgroundColor: EduraColors.warningSoft,
                                    textColor: EduraColors.warning,
                                  ),
                                const Spacer(),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () async {
                                    await AppScope.of(context)
                                        .repository
                                        .deleteFlashcardDeck(d.id);
                                    _load();
                                  },
                                  icon: const Icon(Icons.delete_outline_rounded, size: 19),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(d.title, style: theme.textTheme.titleMedium),
                            const SizedBox(height: 4),
                            Text(
                              '${d.cardCount} kartu • ${d.masteredCount} dikuasai',
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(value: pct, minHeight: 6),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}

class DeckDetailScreen extends StatefulWidget {
  final FlashcardDeck deck;

  const DeckDetailScreen({super.key, required this.deck});

  @override
  State<DeckDetailScreen> createState() => _DeckDetailScreenState();
}

class _DeckDetailScreenState extends State<DeckDetailScreen> {
  List<Flashcard> _cards = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final app = AppScope.of(context);
    final cards = await app.repository.getFlashcards(widget.deck.id);
    if (!mounted) return;
    setState(() {
      _cards = cards;
      _loading = false;
    });
  }

  Future<void> _addOrEditCard([Flashcard? existing]) async {
    final qCtrl = TextEditingController(text: existing?.question ?? '');
    final aCtrl = TextEditingController(text: existing?.answer ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Kartu Baru' : 'Edit Kartu'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: qCtrl,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Pertanyaan / Sisi Depan'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: aCtrl,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Jawaban / Sisi Belakang'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Simpan')),
        ],
      ),
    );
    if (saved == true && qCtrl.text.trim().isNotEmpty && aCtrl.text.trim().isNotEmpty) {
      if (!mounted) {
        qCtrl.dispose();
        aCtrl.dispose();
        return;
      }
      final app = AppScope.of(context);
      await app.repository.upsertFlashcard(
        Flashcard(
          id: existing?.id ?? EduraSecurity.generateId('flc'),
          deckId: widget.deck.id,
          question: qCtrl.text.trim(),
          answer: aCtrl.text.trim(),
          status: existing?.status ?? 'new',
          repetitions: existing?.repetitions ?? 0,
          intervalDays: existing?.intervalDays ?? 0,
          easeFactor: existing?.easeFactor ?? 2.5,
          nextReviewAt: existing?.nextReviewAt ?? DateTime.now().toIso8601String(),
        ),
      );
      app.bumpDataRevision();
      await _load();
    }
    qCtrl.dispose();
    aCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final nowIso = DateTime.now().toIso8601String();
    final dueCards = _cards.where((c) => c.nextReviewAt.compareTo(nowIso) <= 0).toList();

    return Scaffold(
      appBar: AppBar(title: Text(widget.deck.title)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOrEditCard(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Kartu Baru'),
      ),
      body: _loading
          ? const LoadingStateView(message: 'Memuat kartu...')
          : Column(
              children: [
                if (_cards.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => FlashcardReviewScreen(
                              deckTitle: widget.deck.title,
                              cards: dueCards.isNotEmpty ? dueCards : _cards,
                            ),
                          ),
                        );
                        _load();
                      },
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(
                        dueCards.isNotEmpty
                            ? 'Mulai Review (${dueCards.length} kartu jatuh tempo)'
                            : 'Latihan Ulang Semua Kartu (${_cards.length})',
                      ),
                    ),
                  ),
                Expanded(
                  child: _cards.isEmpty
                      ? EmptyStateView(
                          icon: Icons.note_add_outlined,
                          title: 'Deck masih kosong',
                          message: 'Tambahkan kartu pertanyaan dan jawaban untuk mulai belajar aktif.',
                          actionLabel: 'Tambah Kartu',
                          onAction: () => _addOrEditCard(),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                          itemCount: _cards.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final c = _cards[index];
                            final badgeColor = switch (c.status) {
                              'mastered' => EduraColors.successSoft,
                              'learning' => EduraColors.warningSoft,
                              _ => theme.colorScheme.primaryContainer,
                            };
                            final textColor = switch (c.status) {
                              'mastered' => EduraColors.success,
                              'learning' => EduraColors.warning,
                              _ => theme.colorScheme.onPrimaryContainer,
                            };
                            final statusLabel = switch (c.status) {
                              'mastered' => 'Dikuasai',
                              'learning' => 'Diulang',
                              _ => 'Baru',
                            };
                            return EduraCard(
                              onTap: () => _addOrEditCard(c),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      EduraBadge(
                                        label: statusLabel,
                                        backgroundColor: badgeColor,
                                        textColor: textColor,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Interval: ${c.intervalDays} hr',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                      const Spacer(),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () async {
                                          final app = AppScope.of(context);
                                          await app.repository.deleteFlashcard(c.id);
                                          app.bumpDataRevision();
                                          _load();
                                        },
                                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(c.question, style: theme.textTheme.titleSmall),
                                  const SizedBox(height: 4),
                                  Text(c.answer, style: theme.textTheme.bodySmall),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

class FlashcardReviewScreen extends StatefulWidget {
  final String deckTitle;
  final List<Flashcard> cards;

  const FlashcardReviewScreen({
    super.key,
    required this.deckTitle,
    required this.cards,
  });

  @override
  State<FlashcardReviewScreen> createState() => _FlashcardReviewScreenState();
}

class _FlashcardReviewScreenState extends State<FlashcardReviewScreen>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  bool _showBack = false;
  bool _finished = false;
  int _reviewedCount = 0;

  late final AnimationController _flipCtrl;

  @override
  void initState() {
    super.initState();
    _flipCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
  }

  @override
  void dispose() {
    _flipCtrl.dispose();
    super.dispose();
  }

  void _flip() {
    if (_showBack) {
      _flipCtrl.reverse();
    } else {
      _flipCtrl.forward();
    }
    setState(() => _showBack = !_showBack);
  }

  Future<void> _rate(int rating) async {
    final app = AppScope.of(context);
    final user = app.currentUser;
    if (user == null) return;
    final card = widget.cards[_index];
    await app.repository.reviewFlashcard(userId: user.id, card: card, rating: rating);
    app.bumpDataRevision();

    if (!mounted) return;
    _flipCtrl.reset();
    if (_index + 1 >= widget.cards.length) {
      setState(() {
        _reviewedCount++;
        _finished = true;
      });
    } else {
      setState(() {
        _reviewedCount++;
        _index++;
        _showBack = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_finished) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.deckTitle)),
        body: EmptyStateView(
          icon: Icons.check_circle_outline_rounded,
          title: 'Sesi Review Selesai',
          message: 'Anda telah meninjau $_reviewedCount kartu. Jadwal pengulangan berikutnya sudah dihitung dengan Spaced Repetition.',
          actionLabel: 'Kembali',
          onAction: () => Navigator.of(context).pop(),
        ),
      );
    }

    final card = widget.cards[_index];

    return Scaffold(
      appBar: AppBar(title: Text('${widget.deckTitle} (${_index + 1}/${widget.cards.length})')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: (_index + 1) / widget.cards.length,
                minHeight: 7,
              ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: GestureDetector(
                onTap: _flip,
                child: AnimatedBuilder(
                  animation: _flipCtrl,
                  builder: (context, _) {
                    final angle = _flipCtrl.value * math.pi;
                    final isBackVisible = angle > math.pi / 2;
                    return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.001)
                        ..rotateY(angle),
                      child: EduraCard(
                        color: isBackVisible
                            ? theme.colorScheme.secondaryContainer
                            : EduraColors.navy,
                        padding: const EdgeInsets.all(28),
                        child: Transform(
                          alignment: Alignment.center,
                          transform: isBackVisible
                              ? (Matrix4.identity()..rotateY(math.pi))
                              : Matrix4.identity(),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                isBackVisible ? 'JAWABAN' : 'PERTANYAAN',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.5,
                                  color: isBackVisible
                                      ? theme.colorScheme.secondary
                                      : EduraColors.sky,
                                ),
                              ),
                              const SizedBox(height: 20),
                              Text(
                                isBackVisible ? card.answer : card.question,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 21,
                                  height: 1.45,
                                  fontWeight: FontWeight.w600,
                                  color: isBackVisible
                                      ? theme.colorScheme.onSurface
                                      : Colors.white,
                                ),
                              ),
                              const SizedBox(height: 28),
                              Text(
                                'Ketuk kartu untuk membalik',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isBackVisible
                                      ? theme.colorScheme.onSurfaceVariant
                                      : Colors.white60,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (!_showBack)
              FilledButton(
                onPressed: _flip,
                child: const Text('Tampilkan Jawaban'),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: EduraColors.danger,
                        side: const BorderSide(color: EduraColors.danger),
                      ),
                      onPressed: () => _rate(1),
                      child: const Text('Ulangi'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _rate(3),
                      child: const Text('Cukup'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: EduraColors.success),
                      onPressed: () => _rate(5),
                      child: const Text('Dikuasai'),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 6),
            Text(
              'Algoritma ${EduraConstants.appName} SM-2 menjadwalkan pengulangan otomatis berdasarkan penilaian Anda.',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
