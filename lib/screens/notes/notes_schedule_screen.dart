import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../core/constants.dart';
import '../../core/security.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../state/app_controller.dart';
import '../learn/material_detail_screen.dart';
import '../learn/video_learning_screen.dart';

class NotesScheduleScreen extends StatefulWidget {
  final int initialTab;

  const NotesScheduleScreen({super.key, this.initialTab = 0});

  @override
  State<NotesScheduleScreen> createState() => _NotesScheduleScreenState();
}

class _NotesScheduleScreenState extends State<NotesScheduleScreen> {
  List<StudyNote> _notes = [];
  List<StudyTask> _tasks = [];
  List<StudySchedule> _schedules = [];
  List<Bookmark> _bookmarks = [];
  String _selectedFolder = 'Semua';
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
    final notes = await app.repository.getNotes(user.id, folder: _selectedFolder);
    final tasks = await app.repository.getTasks(user.id);
    final schedules = await app.repository.getSchedules(user.id);
    final bookmarks = await app.repository.getBookmarks(user.id);
    if (!mounted) return;
    setState(() {
      _notes = notes;
      _tasks = tasks;
      _schedules = schedules;
      _bookmarks = bookmarks;
      _loading = false;
    });
  }

  Future<void> _editNote([StudyNote? existing]) async {
    final app = AppScope.of(context);
    final user = app.currentUser;
    if (user == null) return;

    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final contentCtrl = TextEditingController(text: existing?.content ?? '');
    final folders = ['Umum', ...EduraConstants.defaultSubjects.map((s) => s['name']!)];
    String folder = existing?.folder ?? 'Umum';
    if (!folders.contains(folder)) folders.add(folder);

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          20,
          16,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: StatefulBuilder(
          builder: (ctx, setModalState) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existing == null ? 'Catatan Baru' : 'Edit Catatan',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: folder,
                  decoration: const InputDecoration(labelText: 'Folder Mata Pelajaran'),
                  items: folders.map((f) => DropdownMenuItem(value: f, child: Text(f))).toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => folder = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Judul Catatan'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: contentCtrl,
                  minLines: 5,
                  maxLines: 10,
                  decoration: const InputDecoration(
                    labelText: 'Isi Catatan',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Simpan Catatan'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved == true && titleCtrl.text.trim().isNotEmpty) {
      await app.repository.upsertNote(
        StudyNote(
          id: existing?.id ?? EduraSecurity.generateId('nte'),
          userId: user.id,
          folder: folder,
          title: titleCtrl.text.trim(),
          content: contentCtrl.text.trim(),
          updatedAt: DateTime.now().toIso8601String(),
        ),
      );
      await _load();
    }
    titleCtrl.dispose();
    contentCtrl.dispose();
  }

  Future<void> _addTask() async {
    final app = AppScope.of(context);
    final user = app.currentUser;
    if (user == null) return;
    final ctrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tugas Baru'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nama tugas belajar'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Tambah')),
        ],
      ),
    );
    if (saved == true && ctrl.text.trim().isNotEmpty) {
      await app.repository.upsertTask(
        StudyTask(
          id: EduraSecurity.generateId('tsk'),
          userId: user.id,
          title: ctrl.text.trim(),
          createdAt: DateTime.now().toIso8601String(),
        ),
      );
      await _load();
    }
    ctrl.dispose();
  }

  Future<void> _addSchedule() async {
    final app = AppScope.of(context);
    final user = app.currentUser;
    if (user == null) return;

    String day = EduraConstants.daysOfWeek.first;
    final subjectCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    TimeOfDay time = const TimeOfDay(hour: 19, minute: 0);
    int duration = 45;
    bool reminder = true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Jadwal Belajar Baru'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: subjectCtrl,
                  decoration: const InputDecoration(labelText: 'Mata Pelajaran / Topik'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: day,
                  decoration: const InputDecoration(labelText: 'Hari'),
                  items: EduraConstants.daysOfWeek
                      .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => day = v);
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showTimePicker(context: ctx, initialTime: time);
                          if (picked != null) setModalState(() => time = picked);
                        },
                        icon: const Icon(Icons.access_time_rounded, size: 18),
                        label: Text(
                          '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<int>(
                      value: duration,
                      items: const [30, 45, 60, 90, 120]
                          .map((m) => DropdownMenuItem(value: m, child: Text('$m mnt')))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setModalState(() => duration = v);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tampilkan pengingat'),
                  value: reminder,
                  onChanged: (v) => setModalState(() => reminder = v),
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
    if (saved == true && subjectCtrl.text.trim().isNotEmpty) {
      await app.repository.upsertSchedule(
        StudySchedule(
          id: EduraSecurity.generateId('sch'),
          userId: user.id,
          subjectName: subjectCtrl.text.trim(),
          dayOfWeek: day,
          startTime: '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
          durationMinutes: duration,
          note: noteCtrl.text.trim(),
          reminderEnabled: reminder,
        ),
      );
      app.bumpDataRevision();
      await _load();
    }
    subjectCtrl.dispose();
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final folders = ['Semua', 'Umum', ...EduraConstants.defaultSubjects.map((s) => s['name']!)];

    return DefaultTabController(
      length: 4,
      initialIndex: widget.initialTab.clamp(0, 3),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Catatan & Jadwal'),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Catatan'),
              Tab(text: 'Tugas'),
              Tab(text: 'Jadwal'),
              Tab(text: 'Bookmark'),
            ],
          ),
        ),
        body: _loading
            ? const LoadingStateView(message: 'Memuat data...')
            : TabBarView(
                children: [
                  // Notes Tab
                  Scaffold(
                    floatingActionButton: FloatingActionButton(
                      heroTag: 'fab_note',
                      onPressed: () => _editNote(),
                      child: const Icon(Icons.add_rounded),
                    ),
                    body: Column(
                      children: [
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          child: Row(
                            children: folders.take(8).map((f) {
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(f),
                                  selected: _selectedFolder == f,
                                  onSelected: (_) {
                                    setState(() => _selectedFolder = f);
                                    _load();
                                  },
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        Expanded(
                          child: _notes.isEmpty
                              ? const EmptyStateView(
                                  icon: Icons.note_alt_outlined,
                                  title: 'Belum ada catatan',
                                  message: 'Buat catatan pribadi yang dikelompokkan berdasarkan mata pelajaran.',
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                                  itemCount: _notes.length,
                                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                                  itemBuilder: (context, index) {
                                    final n = _notes[index];
                                    final dt = DateTime.tryParse(n.updatedAt);
                                    final dateStr = dt == null
                                        ? ''
                                        : DateFormat('d MMM y', 'id_ID').format(dt);
                                    return EduraCard(
                                      onTap: () => _editNote(n),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              EduraBadge(label: n.folder),
                                              const Spacer(),
                                              Text(dateStr, style: theme.textTheme.bodySmall),
                                              IconButton(
                                                visualDensity: VisualDensity.compact,
                                                onPressed: () async {
                                                  await AppScope.of(context)
                                                      .repository
                                                      .deleteNote(n.id);
                                                  _load();
                                                },
                                                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(n.title, style: theme.textTheme.titleSmall),
                                          if (n.content.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              n.content,
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodySmall,
                                            ),
                                          ],
                                        ],
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),

                  // Tasks Tab
                  Scaffold(
                    floatingActionButton: FloatingActionButton(
                      heroTag: 'fab_task',
                      onPressed: _addTask,
                      child: const Icon(Icons.add_task_rounded),
                    ),
                    body: _tasks.isEmpty
                        ? const EmptyStateView(
                            icon: Icons.checklist_rounded,
                            title: 'Checklist tugas kosong',
                            message: 'Tambahkan daftar tugas harian atau target bab yang ingin diselesaikan.',
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                            itemCount: _tasks.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final t = _tasks[index];
                              return EduraCard(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                child: CheckboxListTile(
                                  value: t.isDone,
                                  title: Text(
                                    t.title,
                                    style: TextStyle(
                                      decoration: t.isDone ? TextDecoration.lineThrough : null,
                                    ),
                                  ),
                                  secondary: IconButton(
                                    onPressed: () async {
                                      await AppScope.of(context).repository.deleteTask(t.id);
                                      _load();
                                    },
                                    icon: const Icon(Icons.delete_outline_rounded, size: 19),
                                  ),
                                  onChanged: (v) async {
                                    await AppScope.of(context)
                                        .repository
                                        .toggleTask(t.id, v ?? false);
                                    _load();
                                  },
                                ),
                              );
                            },
                          ),
                  ),

                  // Schedules Tab
                  Scaffold(
                    floatingActionButton: FloatingActionButton(
                      heroTag: 'fab_sch',
                      onPressed: _addSchedule,
                      child: const Icon(Icons.event_available_rounded),
                    ),
                    body: _schedules.isEmpty
                        ? const EmptyStateView(
                            icon: Icons.calendar_month_outlined,
                            title: 'Belum ada jadwal belajar',
                            message: 'Susun jadwal mingguan agar ritme belajar tetap konsisten.',
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                            itemCount: _schedules.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final s = _schedules[index];
                              return EduraCard(
                                child: Row(
                                  children: [
                                    Container(
                                      width: 58,
                                      padding: const EdgeInsets.symmetric(vertical: 8),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primaryContainer,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        s.startTime,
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
                                          Text(s.subjectName, style: theme.textTheme.titleSmall),
                                          Text(
                                            '${s.dayOfWeek} • ${s.durationMinutes} mnt${s.note.isNotEmpty ? ' • ${s.note}' : ''}',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (s.reminderEnabled)
                                      Icon(
                                        Icons.notifications_active_outlined,
                                        size: 18,
                                        color: theme.colorScheme.secondary,
                                      ),
                                    IconButton(
                                      onPressed: () async {
                                        final app = AppScope.of(context);
                                        await app.repository.deleteSchedule(s.id);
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

                  // Bookmarks Tab
                  _bookmarks.isEmpty
                      ? const EmptyStateView(
                          icon: Icons.bookmark_outline_rounded,
                          title: 'Belum ada bookmark',
                          message: 'Materi dan video yang Anda tandai akan tampil di sini.',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _bookmarks.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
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
                                    child: Text(b.title, style: theme.textTheme.titleSmall),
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
