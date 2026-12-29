import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../core/security.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services/ambient_audio_service.dart';
import '../../state/app_controller.dart';
import 'focus_lockdown_screen.dart';
import 'music_screen.dart';

class FocusScreen extends StatefulWidget {
  const FocusScreen({super.key});

  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen> {
  final AmbientAudioService _audio = AmbientAudioService();
  Timer? _timer;

  int _focusMinutes = 25;
  int _breakMinutes = 5;
  bool _isBreak = false;
  bool _isRunning = false;
  bool _minimalMode = false;
  int _remainingSeconds = 25 * 60;
  DateTime? _sessionStartedAt;

  String _ambientSound = 'none';
  double _volume = 0.5;
  List<FocusSession> _history = [];
  int _todaySessions = 0;
  int _totalMinutes = 0;
  int _dailyGoal = 4;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _audio.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final app = AppScope.of(context);
    final user = app.currentUser;
    if (user == null) return;
    final sessions = await app.repository.getFocusSessions(user.id, limit: 15);
    final stats = await app.repository.getDashboardStats(user.id);
    if (!mounted) return;
    setState(() {
      _history = sessions;
      _todaySessions = stats.todayFocusSessions;
      _totalMinutes = stats.totalFocusMinutes;
      _dailyGoal = app.currentProfile?.dailyFocusGoalSessions ?? 4;
    });
  }

  int get _currentPhaseTotalSeconds => (_isBreak ? _breakMinutes : _focusMinutes) * 60;

  void _startOrResume() {
    if (_isRunning) return;
    _sessionStartedAt ??= DateTime.now();
    setState(() => _isRunning = true);
    if (_ambientSound != 'none') {
      _audio.play(_ambientSound);
    }
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        t.cancel();
        _handlePhaseComplete();
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  void _pause() {
    _timer?.cancel();
    _audio.stop();
    setState(() => _isRunning = false);
  }

  void _reset() {
    _timer?.cancel();
    _audio.stop();
    setState(() {
      _isRunning = false;
      _sessionStartedAt = null;
      _remainingSeconds = _currentPhaseTotalSeconds;
    });
  }

  Future<void> _handlePhaseComplete() async {
    _audio.stop();
    final app = AppScope.of(context);
    final user = app.currentUser;
    final now = DateTime.now();

    if (!_isBreak && user != null) {
      await app.repository.saveFocusSession(
        FocusSession(
          id: EduraSecurity.generateId('fcs'),
          userId: user.id,
          durationMinutes: _focusMinutes,
          breakMinutes: _breakMinutes,
          ambientSound: _ambientSound,
          completed: 1,
          startedAt: (_sessionStartedAt ?? now).toIso8601String(),
          completedAt: now.toIso8601String(),
        ),
      );
      app.bumpDataRevision();
      await _load();
    }

    if (!mounted) return;
    final wasBreak = _isBreak;
    setState(() {
      _isRunning = false;
      _isBreak = !wasBreak;
      _sessionStartedAt = null;
      _remainingSeconds = _currentPhaseTotalSeconds;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          wasBreak
              ? 'Waktu istirahat selesai. Siap mulai sesi fokus berikutnya?'
              : 'Sesi fokus $_focusMinutes menit selesai dan dicatat ke statistik!',
        ),
      ),
    );
  }

  Future<void> _selectSound(String key) async {
    setState(() => _ambientSound = key);
    if (key == 'none') {
      await _audio.stop();
      return;
    }
    final ok = await _audio.play(key);
    if (!ok && mounted && _audio.lastError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_audio.lastError!)),
      );
    }
  }

  String _formatClock(int sec) {
    final m = sec ~/ 60;
    final r = sec % 60;
    return '${m.toString().padLeft(2, '0')}:${r.toString().padLeft(2, '0')}';
  }

  Future<void> _openDurationSheet() async {
    int tempFocus = _focusMinutes;
    int tempBreak = _breakMinutes;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Atur Durasi Pomodoro'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Durasi Fokus: $tempFocus menit'),
              Slider(
                value: tempFocus.toDouble(),
                min: 5,
                max: 90,
                divisions: 17,
                label: '$tempFocus mnt',
                onChanged: (v) => setModalState(() => tempFocus = v.round()),
              ),
              const SizedBox(height: 8),
              Text('Durasi Istirahat: $tempBreak menit'),
              Slider(
                value: tempBreak.toDouble(),
                min: 1,
                max: 30,
                divisions: 29,
                label: '$tempBreak mnt',
                onChanged: (v) => setModalState(() => tempBreak = v.round()),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Terapkan')),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      setState(() {
        _focusMinutes = tempFocus;
        _breakMinutes = tempBreak;
        _timer?.cancel();
        _isRunning = false;
        _sessionStartedAt = null;
        _remainingSeconds = _currentPhaseTotalSeconds;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = _currentPhaseTotalSeconds == 0 ? 1 : _currentPhaseTotalSeconds;
    final progress = (1 - (_remainingSeconds / total)).clamp(0.0, 1.0);

    if (_minimalMode) {
      return Scaffold(
        backgroundColor: EduraColors.navy,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    tooltip: 'Keluar Mode Fokus Penuh',
                    onPressed: () => setState(() => _minimalMode = false),
                    icon: const Icon(Icons.fullscreen_exit_rounded, color: Colors.white),
                  ),
                ),
                const Spacer(),
                Text(
                  _isBreak ? 'WAKTU ISTIRAHAT' : 'EDURA FOCUS',
                  style: TextStyle(
                    color: EduraColors.sky,
                    letterSpacing: 2.0,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: 240,
                  height: 240,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 10,
                          backgroundColor: Colors.white.withValues(alpha: 0.14),
                          valueColor: AlwaysStoppedAnimation(
                            _isBreak ? const Color(0xFF5EEAD4) : EduraColors.sky,
                          ),
                        ),
                      ),
                      Text(
                        _formatClock(_remainingSeconds),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 48,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 36),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton.outlined(
                      style: IconButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                        padding: const EdgeInsets.all(14),
                      ),
                      onPressed: _reset,
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                    const SizedBox(width: 16),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: EduraColors.blue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
                      ),
                      onPressed: _isRunning ? _pause : _startOrResume,
                      icon: Icon(_isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded),
                      label: Text(_isRunning
                          ? 'Jeda'
                          : (_remainingSeconds < _currentPhaseTotalSeconds ? 'Lanjut' : 'Mulai')),
                    ),
                  ],
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('EDURA Focus'),
        actions: [
          IconButton(
            tooltip: 'EDURA Music (Spotify)',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const MusicScreen()),
            ),
            icon: const Icon(Icons.headphones_outlined),
          ),
          IconButton(
            tooltip: 'Atur Durasi',
            onPressed: _openDurationSheet,
            icon: const Icon(Icons.tune_rounded),
          ),
          IconButton(
            tooltip: 'Tampilan Minim Distraksi',
            onPressed: () => setState(() => _minimalMode = true),
            icon: const Icon(Icons.fullscreen_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          // Timer Card
          EduraCard(
            color: EduraColors.navy,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Column(
              children: [
                SegmentedButton<bool>(
                  style: SegmentedButton.styleFrom(
                    foregroundColor: Colors.white70,
                    selectedForegroundColor: EduraColors.navy,
                    selectedBackgroundColor: Colors.white,
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                  ),
                  segments: [
                    ButtonSegment(value: false, label: Text('Fokus ${_focusMinutes}m')),
                    ButtonSegment(value: true, label: Text('Istirahat ${_breakMinutes}m')),
                  ],
                  selected: {_isBreak},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) {
                    if (_isRunning) _pause();
                    setState(() {
                      _isBreak = s.first;
                      _sessionStartedAt = null;
                      _remainingSeconds = _currentPhaseTotalSeconds;
                    });
                  },
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: 196,
                  height: 196,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 9,
                          backgroundColor: Colors.white.withValues(alpha: 0.14),
                          valueColor: AlwaysStoppedAnimation(
                            _isBreak ? const Color(0xFF5EEAD4) : EduraColors.sky,
                          ),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _formatClock(_remainingSeconds),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 40,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            _isRunning
                                ? (_isBreak ? 'Sedang istirahat' : 'Fokus berjalan')
                                : 'Siap dimulai',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.72), fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                      ),
                      onPressed: _reset,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Reset'),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: EduraColors.blue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      ),
                      onPressed: _isRunning ? _pause : _startOrResume,
                      icon: Icon(_isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 20),
                      label: Text(_isRunning
                          ? 'Jeda'
                          : (_remainingSeconds < _currentPhaseTotalSeconds ? 'Lanjut' : 'Mulai')),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Lockdown Focus Mode launcher
          EduraCard(
            onTap: () async {
              final ctrl = TextEditingController(text: 'Belajar & Latihan Soal');
              final go = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Masuk Mode Fokus Terkunci'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Anda tidak dapat keluar dari Mode Fokus sampai tugas atau timer selesai. Di dalamnya tersedia menu Musik, Card Memory, dan Soal.',
                        style: Theme.of(ctx).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: ctrl,
                        decoration: const InputDecoration(
                          labelText: 'Tugas Fokus Anda',
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
                    FilledButton.icon(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      icon: const Icon(Icons.lock_rounded, size: 16),
                      label: const Text('Mulai & Kunci'),
                    ),
                  ],
                ),
              );
              final task = ctrl.text.trim().isEmpty ? 'Sesi Fokus EDURA' : ctrl.text.trim();
              ctrl.dispose();
              if (go == true && mounted) {
                await _audio.stop();
                _timer?.cancel();
                setState(() => _isRunning = false);
                if (!context.mounted) return;
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => FocusLockdownScreen(
                      taskTitle: task,
                      focusMinutes: _focusMinutes,
                      breakMinutes: _breakMinutes,
                      initialSound: _ambientSound,
                    ),
                  ),
                );
                _load();
              }
            },
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: EduraColors.blue.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.lock_rounded, color: EduraColors.blue),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Mode Fokus Terkunci', style: theme.textTheme.titleSmall),
                      Text(
                        'Terkunci sampai tugas selesai • Musik, Card Memory & Soal di dalam',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios_rounded, size: 16),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Stats row
          Row(
            children: [
              Expanded(
                child: StatTile(
                  icon: Icons.today_outlined,
                  label: 'Sesi Hari Ini',
                  value: '$_todaySessions / $_dailyGoal',
                  subtitle: 'Target harian',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatTile(
                  icon: Icons.hourglass_bottom_rounded,
                  label: 'Total Fokus',
                  value: '$_totalMinutes mnt',
                  subtitle: '${_history.length} sesi tercatat',
                  accent: EduraColors.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Ambient sounds
          const SectionHeader(title: 'Suara Latar (Ambient)'),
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
                    final selected = _ambientSound == item.$1;
                    return ChoiceChip(
                      avatar: Icon(item.$3, size: 16),
                      label: Text(item.$2),
                      selected: selected,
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
          const SizedBox(height: 20),

          // Recent sessions
          const SectionHeader(title: 'Riwayat Sesi Fokus'),
          const SizedBox(height: 8),
          if (_history.isEmpty)
            EduraCard(
              child: Text(
                'Belum ada sesi fokus yang selesai. Selesaikan timer untuk mencatat statistik belajar Anda.',
                style: theme.textTheme.bodySmall,
              ),
            )
          else
            ..._history.take(8).map((s) {
              final dt = DateTime.tryParse(s.completedAt);
              final label = dt == null
                  ? s.completedAt
                  : DateFormat('d MMM y, HH:mm', 'id_ID').format(dt);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: EduraCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_outline_rounded, color: EduraColors.success, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Fokus ${s.durationMinutes} menit', style: theme.textTheme.titleSmall),
                            Text(
                              '$label • ${AmbientAudioService.labelMap[s.ambientSound] ?? 'Tanpa suara'}',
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
      ),
    );
  }
}
