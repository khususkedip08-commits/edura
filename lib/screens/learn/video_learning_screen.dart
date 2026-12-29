import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';
import 'material_detail_screen.dart';

class VideoLearningScreen extends StatefulWidget {
  const VideoLearningScreen({super.key});

  @override
  State<VideoLearningScreen> createState() => _VideoLearningScreenState();
}

class _VideoLearningScreenState extends State<VideoLearningScreen> {
  List<Subject> _subjects = [];
  List<VideoLesson> _videos = [];
  String _selectedLevel = 'Semua';
  String? _selectedSubjectId;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final app = AppScope.of(context);
    final subjects = await app.repository.getSubjects();
    final videos = await app.repository.getVideoLessons(
      subjectId: _selectedSubjectId,
      educationLevel: _selectedLevel,
    );
    if (!mounted) return;
    setState(() {
      _subjects = subjects;
      _videos = videos;
      _loading = false;
    });
  }

  String _formatDuration(int sec) {
    if (sec <= 0) return 'Video';
    final m = sec ~/ 60;
    final s = sec % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Video Learning')),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: ['Semua', ...EduraConstants.educationLevels].map((lvl) {
                final selected = _selectedLevel == lvl;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(lvl),
                    selected: selected,
                    onSelected: (_) {
                      setState(() => _selectedLevel = lvl);
                      _load();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          if (_subjects.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: DropdownButtonFormField<String?>(
                initialValue: _selectedSubjectId,
                decoration: const InputDecoration(
                  labelText: 'Kategori Mata Pelajaran',
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Semua Kategori')),
                  ..._subjects.map((s) => DropdownMenuItem<String?>(value: s.id, child: Text(s.name))),
                ],
                onChanged: (v) {
                  setState(() => _selectedSubjectId = v);
                  _load();
                },
              ),
            ),
          Expanded(
            child: _loading
                ? const LoadingStateView(message: 'Memuat daftar video...')
                : _videos.isEmpty
                    ? const EmptyStateView(
                        icon: Icons.ondemand_video_outlined,
                        title: 'Belum ada video pembelajaran',
                        message: 'Administrator dapat menambahkan tautan video resmi sesuai mata pelajaran dan jenjang.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: _videos.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final v = _videos[index];
                          return EduraCard(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => VideoDetailScreen(video: v),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 82,
                                  height: 58,
                                  decoration: BoxDecoration(
                                    color: EduraColors.navy,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 30,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        v.title,
                                        style: theme.textTheme.titleSmall,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          EduraBadge(label: v.educationLevel),
                                          const SizedBox(width: 8),
                                          Text(
                                            _formatDuration(v.durationSeconds),
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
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

class VideoDetailScreen extends StatefulWidget {
  final VideoLesson video;

  const VideoDetailScreen({super.key, required this.video});

  @override
  State<VideoDetailScreen> createState() => _VideoDetailScreenState();
}

class _VideoDetailScreenState extends State<VideoDetailScreen> {
  final _noteCtrl = TextEditingController();
  double _watchedPercent = 0;
  bool _bookmarked = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final app = AppScope.of(context);
    final user = app.currentUser;
    if (user == null) return;
    final info = await app.repository.getVideoNote(user.id, widget.video.id);
    final bm = await app.repository.isBookmarked(user.id, 'video', widget.video.id);
    if (!mounted) return;
    setState(() {
      _noteCtrl.text = info.note;
      _watchedPercent = info.watchedPercent.toDouble();
      _bookmarked = bm;
    });
  }

  Future<void> _save() async {
    final app = AppScope.of(context);
    final user = app.currentUser;
    if (user == null) return;
    setState(() => _saving = true);
    await app.repository.saveVideoNote(
      userId: user.id,
      videoId: widget.video.id,
      note: _noteCtrl.text,
      watchedPercent: _watchedPercent.round(),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Catatan dan progres video disimpan.')),
    );
  }

  Future<void> _openVideo() async {
    final uri = Uri.tryParse(widget.video.videoUrl.trim());
    if (uri == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('URL video tidak valid.')),
      );
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak dapat membuka pemutar video eksternal.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tonton Video'),
        actions: [
          IconButton(
            onPressed: () async {
              final app = AppScope.of(context);
              final user = app.currentUser;
              if (user == null) return;
              final state = await app.repository.toggleBookmark(
                userId: user.id,
                itemType: 'video',
                itemId: widget.video.id,
                title: widget.video.title,
              );
              if (!mounted) return;
              setState(() => _bookmarked = state);
            },
            icon: Icon(_bookmarked ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Responsive 16:9 video launcher panel
          AspectRatio(
            aspectRatio: 16 / 9,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _openVideo,
              child: Container(
                decoration: BoxDecoration(
                  color: EduraColors.navy,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: EduraColors.blue,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 36),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Putar Video Pembelajaran',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        widget.video.videoUrl,
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          EduraBadge(label: widget.video.educationLevel),
          const SizedBox(height: 8),
          Text(widget.video.title, style: theme.textTheme.headlineMedium),
          if (widget.video.description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(widget.video.description, style: theme.textTheme.bodyMedium),
          ],
          if (widget.video.materialId != null && widget.video.materialId!.isNotEmpty) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => MaterialDetailScreen(materialId: widget.video.materialId!),
                ),
              ),
              icon: const Icon(Icons.menu_book_outlined, size: 18),
              label: const Text('Buka Materi Terkait'),
            ),
          ],
          const SizedBox(height: 20),
          EduraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Progres Menonton', style: theme.textTheme.titleSmall),
                    const Spacer(),
                    Text('${_watchedPercent.round()}%', style: theme.textTheme.titleSmall),
                  ],
                ),
                Slider(
                  value: _watchedPercent,
                  min: 0,
                  max: 100,
                  divisions: 20,
                  onChanged: (v) => setState(() => _watchedPercent = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Catatan Pembelajaran Video', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _noteCtrl,
            minLines: 4,
            maxLines: 8,
            decoration: const InputDecoration(
              hintText: 'Tulis poin penting dari video ini...',
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save_outlined, size: 18),
            label: Text(_saving ? 'Menyimpan...' : 'Simpan Catatan & Progres'),
          ),
        ],
      ),
    );
  }
}
