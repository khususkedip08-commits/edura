import 'package:material_ui/material_ui.dart';
import '../../core/constants.dart';
import '../../core/security.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';

/// Role-protected Admin Dashboard.
/// Regular users are strictly blocked at both UI and repository layers.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  AdminOverviewStats? _stats;
  List<Subject> _subjects = [];
  List<LearningMaterial> _materials = [];
  List<VideoLesson> _videos = [];
  List<Quiz> _quizzes = [];
  List<UserWithProfile> _users = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final app = AppScope.of(context);
    final actor = app.currentUser;
    if (actor == null || !actor.isAdmin) {
      setState(() {
        _loading = false;
        _error = 'Akses ditolak. Hanya Administrator yang dapat membuka halaman ini.';
      });
      return;
    }

    try {
      final stats = await app.repository.getAdminStats(actor.id);
      final subjects = await app.repository.getSubjects();
      final materials = await app.repository.getMaterials();
      final videos = await app.repository.getVideoLessons();
      final quizzes = await app.repository.getQuizzes();
      final users = await app.repository.listAllUsers(actor.id);
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _subjects = subjects;
        _materials = materials;
        _videos = videos;
        _quizzes = quizzes;
        _users = users;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _subjectDialog([Subject? existing]) async {
    final app = AppScope.of(context);
    final actor = app.currentUser!;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final catCtrl = TextEditingController(text: existing?.category ?? 'Akademik');
    final descCtrl = TextEditingController(text: existing?.description ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Tambah Kategori' : 'Edit Kategori'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nama Mata Pelajaran')),
            const SizedBox(height: 10),
            TextField(controller: catCtrl, decoration: const InputDecoration(labelText: 'Kelompok')),
            const SizedBox(height: 10),
            TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Deskripsi')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Simpan')),
        ],
      ),
    );
    if (saved == true && nameCtrl.text.trim().isNotEmpty) {
      await app.repository.upsertSubject(
        actorUserId: actor.id,
        subject: Subject(
          id: existing?.id ?? EduraSecurity.generateId('subj'),
          name: nameCtrl.text.trim(),
          category: catCtrl.text.trim().isEmpty ? 'Umum' : catCtrl.text.trim(),
          description: descCtrl.text.trim(),
          createdAt: existing?.createdAt ?? DateTime.now().toIso8601String(),
        ),
      );
      app.bumpDataRevision();
      await _load();
    }
    nameCtrl.dispose();
    catCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _materialDialog([LearningMaterial? existing]) async {
    if (_subjects.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tambahkan minimal 1 kategori mata pelajaran terlebih dahulu.')),
      );
      return;
    }
    final app = AppScope.of(context);
    final actor = app.currentUser!;

    String subjectId = existing?.subjectId ?? _subjects.first.id;
    String level = existing?.educationLevel ?? 'SMA';
    String difficulty = existing?.difficulty ?? 'Dasar';
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final contentCtrl = TextEditingController(text: existing?.content ?? '');
    final summaryCtrl = TextEditingController(text: existing?.summary ?? '');
    final videoCtrl = TextEditingController(text: existing?.videoUrl ?? '');
    final practiceQCtrl = TextEditingController(text: existing?.practiceQuestion ?? '');
    final practiceECtrl = TextEditingController(text: existing?.practiceExplanation ?? '');
    final minCtrl = TextEditingController(text: '${existing?.estimatedMinutes ?? 15}');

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
                Text(
                  existing == null ? 'Tambah Materi Pembelajaran' : 'Edit Materi',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Judul Materi')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: subjectId,
                  decoration: const InputDecoration(labelText: 'Mata Pelajaran'),
                  items: _subjects.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name))).toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => subjectId = v);
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: level,
                        decoration: const InputDecoration(labelText: 'Jenjang'),
                        items: EduraConstants.educationLevels
                            .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => level = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: difficulty,
                        decoration: const InputDecoration(labelText: 'Kesulitan'),
                        items: EduraConstants.difficultyLevels
                            .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => difficulty = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Deskripsi Singkat')),
                const SizedBox(height: 10),
                TextField(
                  controller: contentCtrl,
                  minLines: 4,
                  maxLines: 8,
                  decoration: const InputDecoration(labelText: 'Konten Pembelajaran'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: summaryCtrl,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Ringkasan Materi'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: videoCtrl,
                        decoration: const InputDecoration(labelText: 'URL Video (opsional)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 96,
                      child: TextField(
                        controller: minCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Menit'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: practiceQCtrl,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Latihan Soal (opsional)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: practiceECtrl,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Pembahasan Jawaban (opsional)'),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Simpan Materi'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved == true && titleCtrl.text.trim().isNotEmpty) {
      await app.repository.upsertMaterial(
        actorUserId: actor.id,
        material: LearningMaterial(
          id: existing?.id ?? EduraSecurity.generateId('mat'),
          subjectId: subjectId,
          educationLevel: level,
          title: titleCtrl.text.trim(),
          description: descCtrl.text.trim(),
          difficulty: difficulty,
          content: contentCtrl.text.trim(),
          summary: summaryCtrl.text.trim(),
          videoUrl: videoCtrl.text.trim().isEmpty ? null : videoCtrl.text.trim(),
          practiceQuestion: practiceQCtrl.text.trim().isEmpty ? null : practiceQCtrl.text.trim(),
          practiceExplanation: practiceECtrl.text.trim().isEmpty ? null : practiceECtrl.text.trim(),
          estimatedMinutes: int.tryParse(minCtrl.text) ?? 15,
          createdBy: actor.id,
          updatedAt: DateTime.now().toIso8601String(),
        ),
      );
      app.bumpDataRevision();
      await _load();
    }
    titleCtrl.dispose();
    descCtrl.dispose();
    contentCtrl.dispose();
    summaryCtrl.dispose();
    videoCtrl.dispose();
    practiceQCtrl.dispose();
    practiceECtrl.dispose();
    minCtrl.dispose();
  }

  Future<void> _videoDialog([VideoLesson? existing]) async {
    if (_subjects.isEmpty) return;
    final app = AppScope.of(context);
    final actor = app.currentUser!;
    String subjectId = existing?.subjectId ?? _subjects.first.id;
    String level = existing?.educationLevel ?? 'SMA';
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final urlCtrl = TextEditingController(text: existing?.videoUrl ?? '');
    final durCtrl = TextEditingController(text: '${(existing?.durationSeconds ?? 300) ~/ 60}');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(existing == null ? 'Tambah Video' : 'Edit Video'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Judul Video')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: subjectId,
                  decoration: const InputDecoration(labelText: 'Mata Pelajaran'),
                  items: _subjects.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name))).toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => subjectId = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: level,
                  decoration: const InputDecoration(labelText: 'Jenjang'),
                  items: EduraConstants.educationLevels
                      .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => level = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(controller: urlCtrl, decoration: const InputDecoration(labelText: 'URL Video')),
                const SizedBox(height: 10),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Deskripsi')),
                const SizedBox(height: 10),
                TextField(
                  controller: durCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Durasi (menit)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (saved == true && titleCtrl.text.trim().isNotEmpty && urlCtrl.text.trim().isNotEmpty) {
      await app.repository.upsertVideoLesson(
        actorUserId: actor.id,
        video: VideoLesson(
          id: existing?.id ?? EduraSecurity.generateId('vid'),
          subjectId: subjectId,
          educationLevel: level,
          title: titleCtrl.text.trim(),
          description: descCtrl.text.trim(),
          videoUrl: urlCtrl.text.trim(),
          durationSeconds: (int.tryParse(durCtrl.text) ?? 5) * 60,
          updatedAt: DateTime.now().toIso8601String(),
        ),
      );
      app.bumpDataRevision();
      await _load();
    }
    titleCtrl.dispose();
    descCtrl.dispose();
    urlCtrl.dispose();
    durCtrl.dispose();
  }

  Future<void> _quizDialog([Quiz? existing]) async {
    if (_subjects.isEmpty) return;
    final app = AppScope.of(context);
    final actor = app.currentUser!;
    String subjectId = existing?.subjectId ?? _subjects.first.id;
    String level = existing?.educationLevel ?? 'SMA';
    String difficulty = existing?.difficulty ?? 'Dasar';
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final timeCtrl = TextEditingController(text: existing?.timeLimitMinutes?.toString() ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(existing == null ? 'Buat Kuis Baru' : 'Edit Kuis'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Judul Kuis')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: subjectId,
                  decoration: const InputDecoration(labelText: 'Mata Pelajaran'),
                  items: _subjects.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name))).toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => subjectId = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: level,
                  decoration: const InputDecoration(labelText: 'Jenjang'),
                  items: EduraConstants.educationLevels
                      .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => level = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: difficulty,
                  decoration: const InputDecoration(labelText: 'Kesulitan'),
                  items: EduraConstants.difficultyLevels
                      .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => difficulty = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Deskripsi')),
                const SizedBox(height: 10),
                TextField(
                  controller: timeCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Batas Waktu (menit, opsional)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Simpan')),
          ],
        ),
      ),
    );
    if (saved == true && titleCtrl.text.trim().isNotEmpty) {
      await app.repository.upsertQuiz(
        actorUserId: actor.id,
        quiz: Quiz(
          id: existing?.id ?? EduraSecurity.generateId('qz'),
          subjectId: subjectId,
          educationLevel: level,
          title: titleCtrl.text.trim(),
          description: descCtrl.text.trim(),
          difficulty: difficulty,
          timeLimitMinutes: int.tryParse(timeCtrl.text.trim()),
          updatedAt: DateTime.now().toIso8601String(),
        ),
      );
      app.bumpDataRevision();
      await _load();
    }
    titleCtrl.dispose();
    descCtrl.dispose();
    timeCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final theme = Theme.of(context);

    if (_loading) {
      return const Scaffold(body: LoadingStateView(message: 'Memuat panel admin...'));
    }
    if (!app.isAdmin || _error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Panel Administrator')),
        body: ErrorStateView(message: _error ?? 'Akses ditolak.'),
      );
    }

    final stats = _stats!;

    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Panel Administrator'),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Ringkasan'),
              Tab(text: 'Materi'),
              Tab(text: 'Kuis'),
              Tab(text: 'Video'),
              Tab(text: 'Pengguna'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // TAB 1: Overview & Subjects
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        icon: Icons.people_outline_rounded,
                        label: 'Pengguna',
                        value: '${stats.totalUsers}',
                        subtitle: '${stats.totalAdminUsers} admin',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatTile(
                        icon: Icons.menu_book_outlined,
                        label: 'Materi',
                        value: '${stats.totalMaterials}',
                        subtitle: '${stats.totalVideos} video',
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
                        label: 'Kuis',
                        value: '${stats.totalQuizzes}',
                        subtitle: '${stats.totalQuizAttempts} percobaan',
                        accent: EduraColors.warning,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatTile(
                        icon: Icons.timer_outlined,
                        label: 'Sesi Fokus',
                        value: '${stats.totalFocusSessions}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SectionHeader(
                  title: 'Kategori Mata Pelajaran (${_subjects.length})',
                  actionLabel: 'Tambah',
                  onAction: () => _subjectDialog(),
                ),
                const SizedBox(height: 8),
                ..._subjects.map(
                  (s) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: EduraCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.name, style: theme.textTheme.titleSmall),
                                Text(s.category, style: theme.textTheme.bodySmall),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => _subjectDialog(s),
                            icon: const Icon(Icons.edit_outlined, size: 19),
                          ),
                          IconButton(
                            onPressed: () async {
                              await app.repository.deleteSubject(
                                actorUserId: app.currentUser!.id,
                                subjectId: s.id,
                              );
                              app.bumpDataRevision();
                              _load();
                            },
                            icon: const Icon(Icons.delete_outline_rounded, size: 19),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // TAB 2: Materials
            Scaffold(
              floatingActionButton: FloatingActionButton.extended(
                heroTag: 'adm_mat',
                onPressed: () => _materialDialog(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Materi Baru'),
              ),
              body: _materials.isEmpty
                  ? EmptyStateView(
                      icon: Icons.article_outlined,
                      title: 'Belum ada materi',
                      message: 'Tambahkan materi resmi Anda agar muncul di katalog Belajar.',
                      actionLabel: 'Tambah Materi',
                      onAction: () => _materialDialog(),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                      itemCount: _materials.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final m = _materials[index];
                        return EduraCard(
                          onTap: () => _materialDialog(m),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(m.title, style: theme.textTheme.titleSmall),
                                    Text(
                                      '${m.educationLevel} • ${m.difficulty} • ${m.estimatedMinutes} mnt',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () async {
                                  await app.repository.deleteMaterial(
                                    actorUserId: app.currentUser!.id,
                                    materialId: m.id,
                                  );
                                  app.bumpDataRevision();
                                  _load();
                                },
                                icon: const Icon(Icons.delete_outline_rounded, size: 19),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),

            // TAB 3: Quizzes
            Scaffold(
              floatingActionButton: FloatingActionButton.extended(
                heroTag: 'adm_qz',
                onPressed: () => _quizDialog(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Kuis Baru'),
              ),
              body: _quizzes.isEmpty
                  ? EmptyStateView(
                      icon: Icons.quiz_outlined,
                      title: 'Belum ada kuis',
                      message: 'Buat kuis baru lalu kelola daftar pertanyaan pilihan ganda atau benar/salah.',
                      actionLabel: 'Buat Kuis',
                      onAction: () => _quizDialog(),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                      itemCount: _quizzes.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final q = _quizzes[index];
                        return EduraCard(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => _AdminQuizQuestionsScreen(quiz: q),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(q.title, style: theme.textTheme.titleSmall),
                                    Text(
                                      '${q.educationLevel} • ${q.difficulty} (ketuk untuk kelola soal)',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () => _quizDialog(q),
                                icon: const Icon(Icons.edit_outlined, size: 19),
                              ),
                              IconButton(
                                onPressed: () async {
                                  await app.repository.deleteQuiz(
                                    actorUserId: app.currentUser!.id,
                                    quizId: q.id,
                                  );
                                  app.bumpDataRevision();
                                  _load();
                                },
                                icon: const Icon(Icons.delete_outline_rounded, size: 19),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),

            // TAB 4: Videos
            Scaffold(
              floatingActionButton: FloatingActionButton.extended(
                heroTag: 'adm_vid',
                onPressed: () => _videoDialog(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Video Baru'),
              ),
              body: _videos.isEmpty
                  ? EmptyStateView(
                      icon: Icons.ondemand_video_outlined,
                      title: 'Belum ada video',
                      message: 'Tambahkan tautan video pembelajaran resmi.',
                      actionLabel: 'Tambah Video',
                      onAction: () => _videoDialog(),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                      itemCount: _videos.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final v = _videos[index];
                        return EduraCard(
                          onTap: () => _videoDialog(v),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(v.title, style: theme.textTheme.titleSmall),
                                    Text(
                                      '${v.educationLevel} • ${v.videoUrl}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () async {
                                  await app.repository.deleteVideoLesson(
                                    actorUserId: app.currentUser!.id,
                                    videoId: v.id,
                                  );
                                  app.bumpDataRevision();
                                  _load();
                                },
                                icon: const Icon(Icons.delete_outline_rounded, size: 19),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),

            // TAB 5: Users
            ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _users.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final u = _users[index];
                final isSelf = u.user.id == app.currentUser!.id;
                return EduraCard(
                  child: Row(
                    children: [
                      EduraAvatar(name: u.profile.fullName, radius: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(u.profile.fullName, style: theme.textTheme.titleSmall),
                            Text('${u.user.email} • ${u.profile.educationLevel}', style: theme.textTheme.bodySmall),
                          ],
                        ),
                      ),
                      EduraBadge(label: u.user.isAdmin ? 'Admin' : 'User'),
                      if (!isSelf) ...[
                        PopupMenuButton<String>(
                          onSelected: (val) async {
                            if (val == 'toggle_role') {
                              await app.repository.setUserRole(
                                actorUserId: app.currentUser!.id,
                                targetUserId: u.user.id,
                                role: u.user.isAdmin ? 'user' : 'admin',
                              );
                            } else if (val == 'delete') {
                              await app.repository.deleteUser(
                                actorUserId: app.currentUser!.id,
                                targetUserId: u.user.id,
                              );
                            }
                            _load();
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'toggle_role',
                              child: Text(u.user.isAdmin ? 'Ubah ke Pelajar' : 'Jadikan Admin'),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Hapus Pengguna'),
                            ),
                          ],
                        ),
                      ],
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

class _AdminQuizQuestionsScreen extends StatefulWidget {
  final Quiz quiz;

  const _AdminQuizQuestionsScreen({required this.quiz});

  @override
  State<_AdminQuizQuestionsScreen> createState() => _AdminQuizQuestionsScreenState();
}

class _AdminQuizQuestionsScreenState extends State<_AdminQuizQuestionsScreen> {
  List<QuizQuestion> _questions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final app = AppScope.of(context);
    final list = await app.repository.getQuizQuestions(widget.quiz.id);
    if (!mounted) return;
    setState(() {
      _questions = list;
      _loading = false;
    });
  }

  Future<void> _questionDialog() async {
    final app = AppScope.of(context);
    final actor = app.currentUser!;
    String type = 'multiple_choice';
    final promptCtrl = TextEditingController();
    final optACtrl = TextEditingController();
    final optBCtrl = TextEditingController();
    final optCCtrl = TextEditingController();
    final optDCtrl = TextEditingController();
    final expCtrl = TextEditingController();
    int correctIndex = 0;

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
                Text('Tambah Soal Kuis', style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: 'Tipe Soal'),
                  items: const [
                    DropdownMenuItem(value: 'multiple_choice', child: Text('Pilihan Ganda')),
                    DropdownMenuItem(value: 'true_false', child: Text('Benar / Salah')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setModalState(() {
                        type = v;
                        correctIndex = 0;
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: promptCtrl,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Pertanyaan'),
                ),
                const SizedBox(height: 10),
                if (type == 'multiple_choice') ...[
                  TextField(controller: optACtrl, decoration: const InputDecoration(labelText: 'Opsi A')),
                  const SizedBox(height: 8),
                  TextField(controller: optBCtrl, decoration: const InputDecoration(labelText: 'Opsi B')),
                  const SizedBox(height: 8),
                  TextField(controller: optCCtrl, decoration: const InputDecoration(labelText: 'Opsi C')),
                  const SizedBox(height: 8),
                  TextField(controller: optDCtrl, decoration: const InputDecoration(labelText: 'Opsi D')),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    initialValue: correctIndex,
                    decoration: const InputDecoration(labelText: 'Jawaban Benar'),
                    items: const [
                      DropdownMenuItem(value: 0, child: Text('Opsi A')),
                      DropdownMenuItem(value: 1, child: Text('Opsi B')),
                      DropdownMenuItem(value: 2, child: Text('Opsi C')),
                      DropdownMenuItem(value: 3, child: Text('Opsi D')),
                    ],
                    onChanged: (v) {
                      if (v != null) setModalState(() => correctIndex = v);
                    },
                  ),
                ] else
                  DropdownButtonFormField<int>(
                    initialValue: correctIndex,
                    decoration: const InputDecoration(labelText: 'Jawaban Benar'),
                    items: const [
                      DropdownMenuItem(value: 0, child: Text('Benar')),
                      DropdownMenuItem(value: 1, child: Text('Salah')),
                    ],
                    onChanged: (v) {
                      if (v != null) setModalState(() => correctIndex = v);
                    },
                  ),
                const SizedBox(height: 10),
                TextField(
                  controller: expCtrl,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Pembahasan'),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Simpan Soal'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved == true && promptCtrl.text.trim().isNotEmpty) {
      final options = type == 'true_false'
          ? ['Benar', 'Salah']
          : [optACtrl.text.trim(), optBCtrl.text.trim(), optCCtrl.text.trim(), optDCtrl.text.trim()]
              .where((s) => s.isNotEmpty)
              .toList();
      if (options.length >= 2) {
        await app.repository.upsertQuizQuestion(
          actorUserId: actor.id,
          question: QuizQuestion(
            id: EduraSecurity.generateId('qq'),
            quizId: widget.quiz.id,
            type: type,
            prompt: promptCtrl.text.trim(),
            options: options,
            correctIndex: correctIndex.clamp(0, options.length - 1),
            explanation: expCtrl.text.trim(),
            orderIndex: _questions.length,
          ),
        );
        await _load();
      }
    }
    promptCtrl.dispose();
    optACtrl.dispose();
    optBCtrl.dispose();
    optCCtrl.dispose();
    optDCtrl.dispose();
    expCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('Soal: ${widget.quiz.title}')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _questionDialog,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Soal'),
      ),
      body: _loading
          ? const LoadingStateView()
          : _questions.isEmpty
              ? EmptyStateView(
                  icon: Icons.help_outline_rounded,
                  title: 'Belum ada soal',
                  message: 'Tambahkan soal pilihan ganda atau benar/salah beserta pembahasannya.',
                  actionLabel: 'Tambah Soal Pertama',
                  onAction: _questionDialog,
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                  itemCount: _questions.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final q = _questions[index];
                    return EduraCard(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                EduraBadge(
                                  label: q.type == 'true_false' ? 'Benar / Salah' : 'Pilihan Ganda',
                                ),
                                const SizedBox(height: 6),
                                Text('${index + 1}. ${q.prompt}', style: theme.textTheme.titleSmall),
                                const SizedBox(height: 4),
                                Text(
                                  'Kunci: ${q.correctIndex < q.options.length ? q.options[q.correctIndex] : '-'}',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () async {
                              final app = AppScope.of(context);
                              await app.repository.deleteQuizQuestion(
                                actorUserId: app.currentUser!.id,
                                questionId: q.id,
                              );
                              _load();
                            },
                            icon: const Icon(Icons.delete_outline_rounded, size: 19),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
