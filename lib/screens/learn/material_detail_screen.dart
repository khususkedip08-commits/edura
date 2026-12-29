import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';

class MaterialDetailScreen extends StatefulWidget {
  final String materialId;

  const MaterialDetailScreen({super.key, required this.materialId});

  @override
  State<MaterialDetailScreen> createState() => _MaterialDetailScreenState();
}

class _MaterialDetailScreenState extends State<MaterialDetailScreen> {
  LearningMaterial? _material;
  List<Lesson> _lessons = [];
  UserProgressRecord? _progress;
  bool _bookmarked = false;
  bool _showExplanation = false;
  bool _loading = true;
  late DateTime _openedAt;

  @override
  void initState() {
    super.initState();
    _openedAt = DateTime.now();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final app = AppScope.of(context);
    final user = app.currentUser;
    if (user == null) return;

    final material = await app.repository.getMaterialById(widget.materialId);
    final lessons = await app.repository.getLessons(widget.materialId);
    final progress = await app.repository.getMaterialProgress(user.id, widget.materialId);
    final bookmarked = await app.repository.isBookmarked(user.id, 'material', widget.materialId);

    if (material != null) {
      await app.repository.upsertMaterialProgress(
        userId: user.id,
        materialId: material.id,
        progressPercent: progress?.progressPercent == 0 || progress == null ? 25 : progress.progressPercent,
        addSeconds: 0,
        completed: progress?.completed ?? false,
      );
      app.bumpDataRevision();
    }

    if (!mounted) return;
    setState(() {
      _material = material;
      _lessons = lessons;
      _progress = progress;
      _bookmarked = bookmarked;
      _loading = false;
    });
  }

  Future<void> _markCompleted() async {
    final app = AppScope.of(context);
    final user = app.currentUser;
    final mat = _material;
    if (user == null || mat == null) return;
    final elapsed = DateTime.now().difference(_openedAt).inSeconds.clamp(10, 7200);
    _openedAt = DateTime.now();
    await app.repository.upsertMaterialProgress(
      userId: user.id,
      materialId: mat.id,
      progressPercent: 100,
      addSeconds: elapsed,
      completed: true,
    );
    app.bumpDataRevision();
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Materi ditandai selesai dan progres disimpan.')),
    );
  }

  Future<void> _toggleBookmark() async {
    final app = AppScope.of(context);
    final user = app.currentUser;
    final mat = _material;
    if (user == null || mat == null) return;
    final state = await app.repository.toggleBookmark(
      userId: user.id,
      itemType: 'material',
      itemId: mat.id,
      title: mat.title,
    );
    if (!mounted) return;
    setState(() => _bookmarked = state);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(state ? 'Materi disimpan ke Bookmark.' : 'Bookmark dihapus.'),
      ),
    );
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_loading) {
      return const Scaffold(body: LoadingStateView(message: 'Memuat materi...'));
    }
    final mat = _material;
    if (mat == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detail Materi')),
        body: const EmptyStateView(
          icon: Icons.article_outlined,
          title: 'Materi tidak ditemukan',
          message: 'Materi ini mungkin telah dihapus oleh Administrator.',
        ),
      );
    }

    final isDone = _progress?.completed ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Materi'),
        actions: [
          IconButton(
            tooltip: _bookmarked ? 'Hapus Bookmark' : 'Simpan Bookmark',
            onPressed: _toggleBookmark,
            icon: Icon(_bookmarked ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(
            children: [
              EduraBadge(label: mat.educationLevel),
              const SizedBox(width: 6),
              EduraBadge(
                label: mat.difficulty,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                textColor: theme.colorScheme.onSurfaceVariant,
              ),
              const Spacer(),
              if (isDone)
                EduraBadge(
                  label: 'Selesai',
                  icon: Icons.check_circle_outline_rounded,
                  backgroundColor: EduraColors.successSoft,
                  textColor: EduraColors.success,
                )
              else
                Text('${mat.estimatedMinutes} menit', style: theme.textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 12),
          Text(mat.title, style: theme.textTheme.headlineMedium),
          if (mat.description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(mat.description, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
          if (mat.illustrationUrl != null && mat.illustrationUrl!.trim().startsWith('http')) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.network(
                mat.illustrationUrl!.trim(),
                height: 190,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ],
          if (mat.videoUrl != null && mat.videoUrl!.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            EduraCard(
              onTap: () => _openUrl(mat.videoUrl!),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: EduraColors.blue.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.play_arrow_rounded, color: EduraColors.blue, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Video Pembelajaran Tersedia', style: theme.textTheme.titleSmall),
                        Text('Ketuk untuk membuka video di pemutar eksternal', style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  const Icon(Icons.open_in_new_rounded, size: 18),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          const SectionHeader(title: 'Konten Pembelajaran'),
          const SizedBox(height: 8),
          EduraCard(
            child: SelectableText(
              mat.content.isNotEmpty
                  ? mat.content
                  : 'Konten utama belum diisi oleh Administrator.',
              style: theme.textTheme.bodyLarge,
            ),
          ),
          if (_lessons.isNotEmpty) ...[
            const SizedBox(height: 20),
            const SectionHeader(title: 'Sub-Bab Pelajaran'),
            const SizedBox(height: 8),
            ..._lessons.map(
              (l) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: EduraCard(
                  child: ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(top: 6),
                    shape: const Border(),
                    title: Text('${l.orderIndex + 1}. ${l.title}', style: theme.textTheme.titleSmall),
                    subtitle: Text('${l.durationMinutes} menit', style: theme.textTheme.bodySmall),
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(l.body, style: theme.textTheme.bodyMedium),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          if (mat.summary.trim().isNotEmpty) ...[
            const SizedBox(height: 20),
            const SectionHeader(title: 'Ringkasan Materi'),
            const SizedBox(height: 8),
            EduraCard(
              color: theme.colorScheme.secondaryContainer,
              child: Text(mat.summary, style: theme.textTheme.bodyMedium),
            ),
          ],
          if (mat.practiceQuestion != null && mat.practiceQuestion!.trim().isNotEmpty) ...[
            const SizedBox(height: 20),
            const SectionHeader(title: 'Latihan Soal'),
            const SizedBox(height: 8),
            EduraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(mat.practiceQuestion!, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _showExplanation = !_showExplanation),
                    icon: Icon(
                      _showExplanation ? Icons.visibility_off_outlined : Icons.lightbulb_outline_rounded,
                      size: 18,
                    ),
                    label: Text(_showExplanation ? 'Sembunyikan Pembahasan' : 'Lihat Pembahasan'),
                  ),
                  if (_showExplanation) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        mat.practiceExplanation?.trim().isNotEmpty == true
                            ? mat.practiceExplanation!
                            : 'Pembahasan belum ditambahkan oleh Administrator.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: isDone ? null : _markCompleted,
            icon: Icon(isDone ? Icons.check_circle_rounded : Icons.done_all_rounded, size: 18),
            label: Text(isDone ? 'Materi Sudah Selesai' : 'Tandai Selesai'),
          ),
        ],
      ),
    );
  }
}
