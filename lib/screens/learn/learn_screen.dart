import 'package:material_ui/material_ui.dart';
import '../../core/constants.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../admin/admin_dashboard_screen.dart';
import 'material_detail_screen.dart';
import 'quiz_screen.dart';
import 'video_learning_screen.dart';

class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key});

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  final _searchCtrl = TextEditingController();
  String _selectedLevel = 'Semua';
  String? _selectedSubjectId;
  List<Subject> _subjects = [];
  List<LearningMaterial> _materials = [];
  List<Bookmark> _bookmarks = [];
  bool _loading = true;
  int _seenRevision = -1;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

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
    final subjects = await app.repository.getSubjects();
    final materials = await app.repository.getMaterials(
      subjectId: _selectedSubjectId,
      educationLevel: _selectedLevel,
      query: _searchCtrl.text,
    );
    final bookmarks =
        user == null ? <Bookmark>[] : await app.repository.getBookmarks(user.id);
    if (!mounted) return;
    setState(() {
      _subjects = subjects;
      _materials = materials;
      _bookmarks = bookmarks;
      _loading = false;
    });
  }

  String _subjectName(String id) {
    final found = _subjects.where((s) => s.id == id);
    return found.isEmpty ? 'Umum' : found.first.name;
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final theme = Theme.of(context);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Belajar'),
          actions: [
            IconButton(
              tooltip: 'Video Learning',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const VideoLearningScreen()),
              ),
              icon: const Icon(Icons.play_circle_outline_rounded),
            ),
            IconButton(
              tooltip: 'Smart Quiz',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const QuizHubScreen()),
              ),
              icon: const Icon(Icons.quiz_outlined),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Materi'),
              Tab(text: 'Kategori'),
              Tab(text: 'Bookmark'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // TAB 1: Materi
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => _load(),
                    decoration: InputDecoration(
                      hintText: 'Cari judul atau topik materi...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchCtrl.clear();
                                _load();
                              },
                              icon: const Icon(Icons.close_rounded, size: 18),
                            )
                          : null,
                    ),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Row(
                    children: ['Semua', ...EduraConstants.educationLevels].map((lvl) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(lvl),
                          selected: _selectedLevel == lvl,
                          onSelected: (_) {
                            setState(() => _selectedLevel = lvl);
                            _load();
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
                if (_selectedSubjectId != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: InputChip(
                        label: Text('Mapel: ${_subjectName(_selectedSubjectId!)}'),
                        onDeleted: () {
                          setState(() => _selectedSubjectId = null);
                          _load();
                        },
                      ),
                    ),
                  ),
                Expanded(
                  child: _loading
                      ? const LoadingStateView(message: 'Memuat materi...')
                      : _materials.isEmpty
                          ? EmptyStateView(
                              icon: Icons.menu_book_outlined,
                              title: 'Belum ada materi yang sesuai',
                              message: app.isAdmin
                                  ? 'Tambahkan materi resmi baru melalui Panel Admin agar tersedia untuk seluruh jenjang.'
                                  : 'Ubah filter pencarian atau tunggu Administrator menambahkan materi.',
                              actionLabel: app.isAdmin ? 'Buka Panel Admin' : null,
                              onAction: app.isAdmin
                                  ? () => Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => const AdminDashboardScreen(),
                                        ),
                                      )
                                  : null,
                            )
                          : RefreshIndicator(
                              onRefresh: _load,
                              child: ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                                itemCount: _materials.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final m = _materials[index];
                                  return EduraCard(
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
                                            EduraBadge(label: _subjectName(m.subjectId)),
                                            const SizedBox(width: 6),
                                            EduraBadge(
                                              label: m.educationLevel,
                                              backgroundColor:
                                                  theme.colorScheme.surfaceContainerHighest,
                                              textColor: theme.colorScheme.onSurfaceVariant,
                                            ),
                                            const Spacer(),
                                            Text(
                                              '${m.estimatedMinutes} mnt',
                                              style: theme.textTheme.bodySmall,
                                            ),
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
                                  );
                                },
                              ),
                            ),
                ),
              ],
            ),

            // TAB 2: Kategori (Subjects)
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: EduraCard(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const VideoLearningScreen()),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.ondemand_video_outlined, color: theme.colorScheme.secondary),
                            const SizedBox(height: 8),
                            Text('Video Learning', style: theme.textTheme.titleSmall),
                            Text('Materi berbasis video', style: theme.textTheme.bodySmall),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: EduraCard(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const QuizHubScreen()),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.fact_check_outlined, color: theme.colorScheme.secondary),
                            const SizedBox(height: 8),
                            Text('Smart Quiz', style: theme.textTheme.titleSmall),
                            Text('Uji pemahaman & pembahasan', style: theme.textTheme.bodySmall),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const SectionHeader(title: 'Kategori Materi'),
                const SizedBox(height: 8),
                ..._subjects.map(
                  (s) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: EduraCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () {
                        setState(() => _selectedSubjectId = s.id);
                        DefaultTabController.of(context).animateTo(0);
                        _load();
                      },
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.folder_outlined,
                              size: 20,
                              color: theme.colorScheme.onSecondaryContainer,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.name, style: theme.textTheme.titleSmall),
                                Text(
                                  s.description,
                                  style: theme.textTheme.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          EduraBadge(
                            label: s.category,
                            backgroundColor: theme.colorScheme.surfaceContainerHighest,
                            textColor: theme.colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // TAB 3: Bookmarks
            _bookmarks.isEmpty
                ? const EmptyStateView(
                    icon: Icons.bookmark_outline_rounded,
                    title: 'Belum ada bookmark',
                    message: 'Simpan materi atau video favorit untuk dibaca ulang lebih cepat.',
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _bookmarks.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final b = _bookmarks[index];
                        return EduraCard(
                          onTap: () {
                            if (b.itemType == 'material') {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => MaterialDetailScreen(materialId: b.itemId),
                                ),
                              );
                            } else {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const VideoLearningScreen(),
                                ),
                              );
                            }
                          },
                          child: Row(
                            children: [
                              Icon(
                                b.itemType == 'video'
                                    ? Icons.play_circle_outline_rounded
                                    : Icons.article_outlined,
                                color: theme.colorScheme.secondary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(b.title, style: theme.textTheme.titleSmall),
                                    Text(
                                      b.itemType == 'video' ? 'Video' : 'Materi',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () async {
                                  final user = app.currentUser;
                                  if (user == null) return;
                                  await app.repository.toggleBookmark(
                                    userId: user.id,
                                    itemType: b.itemType,
                                    itemId: b.itemId,
                                    title: b.title,
                                  );
                                  _load();
                                },
                                icon: const Icon(Icons.bookmark_remove_outlined, size: 20),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}
