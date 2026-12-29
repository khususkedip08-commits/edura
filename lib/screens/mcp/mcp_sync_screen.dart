import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../state/app_controller.dart';

/// Pulls content bundles (subjects/mapel, materials, quizzes, SNBT/TKA questions)
/// pushed by the EDURA MCP Server via HTTP URL or direct JSON paste.
class McpSyncScreen extends StatefulWidget {
  const McpSyncScreen({super.key});

  @override
  State<McpSyncScreen> createState() => _McpSyncScreenState();
}

class _McpSyncScreenState extends State<McpSyncScreen> {
  static const _kMcpUrl = 'edura_mcp_sync_url';
  final _urlCtrl = TextEditingController();
  final _jsonCtrl = TextEditingController();
  bool _loading = false;
  String? _status;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _loadSavedUrl();
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _jsonCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSavedUrl() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _urlCtrl.text = prefs.getString(_kMcpUrl) ?? '';
    });
  }

  Future<void> _syncFromUrl() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) {
      setState(() {
        _isError = true;
        _status = 'Masukkan URL endpoint MCP terlebih dahulu (mis. http://192.168.1.10:8765/bundle.json).';
      });
      return;
    }
    setState(() {
      _loading = true;
      _status = null;
      _isError = false;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kMcpUrl, url);

      final resp = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw Exception('HTTP ${resp.statusCode}');
      }
      final map = jsonDecode(resp.body) as Map<String, dynamic>;
      await _applyBundle(map);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _status = 'Gagal sinkronisasi dari URL MCP: $e';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _importFromJsonText() async {
    final raw = _jsonCtrl.text.trim();
    if (raw.isEmpty) {
      setState(() {
        _isError = true;
        _status = 'Tempel JSON bundle hasil export MCP terlebih dahulu.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _status = null;
      _isError = false;
    });
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      await _applyBundle(map);
      _jsonCtrl.clear();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _status = 'Format JSON tidak valid: $e';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _applyBundle(Map<String, dynamic> map) async {
    final app = AppScope.of(context);
    final res = await app.repository.importMcpBundle(map);
    app.bumpDataRevision();
    if (!mounted) return;
    setState(() {
      _isError = false;
      _status =
          'Berhasil sinkronisasi: ${res.subjects} mapel, ${res.materials} materi, ${res.quizzes} paket kuis, ${res.questions} soal.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return EduraGlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Sinkronisasi MCP')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
          children: [
            EduraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.hub_outlined, color: EduraColors.blue),
                      const SizedBox(width: 10),
                      Text('EDURA MCP Server Bridge', style: theme.textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Push soal SNBT, Prediksi SNBT, Simulasi TKA, materi, dan mata pelajaran dari MCP Server Anda lalu tarik langsung ke aplikasi ini.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (_status != null) ...[
              const SizedBox(height: 12),
              EduraCard(
                color: _isError ? EduraColors.dangerSoft : EduraColors.successSoft,
                child: Text(
                  _status!,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _isError ? EduraColors.danger : EduraColors.success,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            const SectionHeader(title: '1. Tarik dari URL HTTP MCP'),
            const SizedBox(height: 8),
            EduraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _urlCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Endpoint URL Bundle',
                      hintText: 'http://192.168.1.10:8765/bundle.json',
                      prefixIcon: Icon(Icons.link_rounded, size: 20),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _loading ? null : _syncFromUrl,
                    icon: const Icon(Icons.sync_rounded, size: 18),
                    label: Text(_loading ? 'Menyinkronkan...' : 'Tarik Pembaruan'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const SectionHeader(title: '2. Import JSON Bundle Langsung'),
            const SizedBox(height: 8),
            EduraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _jsonCtrl,
                    minLines: 4,
                    maxLines: 10,
                    decoration: const InputDecoration(
                      hintText: '{"subjects": [...], "quizzes": [...], "materials": [...]}',
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _loading ? null : _importFromJsonText,
                    icon: const Icon(Icons.file_download_outlined, size: 18),
                    label: const Text('Import JSON ke Aplikasi'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
