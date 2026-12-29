import 'package:material_ui/material_ui.dart';
import '../../core/security.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services/ai_tutor_service.dart';
import '../../state/app_controller.dart';

class AiTutorScreen extends StatefulWidget {
  const AiTutorScreen({super.key});

  @override
  State<AiTutorScreen> createState() => _AiTutorScreenState();
}

class _AiTutorScreenState extends State<AiTutorScreen> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  List<AiMessage> _messages = [];
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMessages());
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMessages() async {
    final app = AppScope.of(context);
    final user = app.currentUser;
    if (user == null) return;
    final list = await app.repository.getAiMessages(user.id);
    if (!mounted) return;
    setState(() => _messages = list);
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _openConfigDialog() async {
    final app = AppScope.of(context);
    String provider = app.aiConfig.provider;
    final endpointCtrl = TextEditingController(
      text: app.aiConfig.endpoint.isNotEmpty
          ? app.aiConfig.endpoint
          : 'https://api.openai.com/v1/chat/completions',
    );
    final modelCtrl = TextEditingController(
      text: app.aiConfig.model.isNotEmpty ? app.aiConfig.model : 'gpt-4o-mini',
    );
    final keyCtrl = TextEditingController(text: app.aiConfig.apiKey);

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Konfigurasi AI Tutor'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Masukkan kredensial API resmi Anda. Kunci disimpan lokal di perangkat dan digunakan langsung untuk permintaan AI.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: provider,
                  decoration: const InputDecoration(labelText: 'Penyedia API'),
                  items: const [
                    DropdownMenuItem(
                      value: 'openai_compatible',
                      child: Text('OpenAI-Compatible'),
                    ),
                    DropdownMenuItem(value: 'gemini', child: Text('Google Gemini')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setModalState(() {
                        provider = v;
                        if (v == 'gemini' && modelCtrl.text == 'gpt-4o-mini') {
                          modelCtrl.text = 'gemini-2.0-flash';
                          endpointCtrl.text = '';
                        } else if (v == 'openai_compatible' &&
                            endpointCtrl.text.isEmpty) {
                          endpointCtrl.text =
                              'https://api.openai.com/v1/chat/completions';
                          modelCtrl.text = 'gpt-4o-mini';
                        }
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
                if (provider == 'openai_compatible') ...[
                  TextField(
                    controller: endpointCtrl,
                    decoration: const InputDecoration(labelText: 'URL Endpoint'),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: modelCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Model'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: keyCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'API Key'),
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

    if (saved == true) {
      await app.saveAiConfig(
        AiTutorConfig(
          provider: provider,
          endpoint: endpointCtrl.text.trim(),
          model: modelCtrl.text.trim(),
          apiKey: keyCtrl.text.trim(),
        ),
      );
      if (mounted) {
        setState(() => _error = null);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pengaturan AI Tutor diperbarui.')),
        );
      }
    }
    endpointCtrl.dispose();
    modelCtrl.dispose();
    keyCtrl.dispose();
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _inputCtrl.text).trim();
    if (text.isEmpty || _sending) return;

    final app = AppScope.of(context);
    final user = app.currentUser;
    final profile = app.currentProfile;
    if (user == null || profile == null) return;

    if (!app.aiConfig.isConfigured) {
      setState(() {
        _error =
            'API AI Tutor belum dikonfigurasi. EDURA tidak menampilkan jawaban AI palsu. Ketuk ikon Pengaturan untuk menghubungkan API resmi.';
      });
      return;
    }

    _inputCtrl.clear();
    final userMsg = AiMessage(
      id: EduraSecurity.generateId('aim'),
      userId: user.id,
      role: 'user',
      content: text,
      createdAt: DateTime.now().toIso8601String(),
    );
    await app.repository.saveAiMessage(userMsg);
    setState(() {
      _messages.add(userMsg);
      _sending = true;
      _error = null;
    });
    _scrollToBottom();

    try {
      final reply = await app.aiService.sendMessage(
        config: app.aiConfig,
        educationLevel: profile.educationLevel,
        history: _messages
            .take(_messages.length - 1)
            .map((m) => (role: m.role, content: m.content))
            .toList(),
        userPrompt: text,
      );
      final aiMsg = AiMessage(
        id: EduraSecurity.generateId('aim'),
        userId: user.id,
        role: 'assistant',
        content: reply,
        createdAt: DateTime.now().toIso8601String(),
      );
      await app.repository.saveAiMessage(aiMsg);
      if (!mounted) return;
      setState(() => _messages.add(aiMsg));
      _scrollToBottom();
    } on AiTutorException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Gagal menghubungi layanan AI: $e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final configured = app.aiConfig.isConfigured;
    final theme = Theme.of(context);
    final level = app.currentProfile?.educationLevel ?? 'Umum';

    return Scaffold(
      appBar: AppBar(
        title: const Text('EDURA AI Tutor'),
        actions: [
          if (_messages.isNotEmpty)
            IconButton(
              tooltip: 'Hapus Riwayat Chat',
              onPressed: () async {
                final user = app.currentUser;
                if (user == null) return;
                await app.repository.clearAiMessages(user.id);
                setState(() => _messages = []);
              },
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
          IconButton(
            tooltip: 'Pengaturan API AI',
            onPressed: _openConfigDialog,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: EduraCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(
                    configured ? Icons.check_circle_outline_rounded : Icons.info_outline_rounded,
                    size: 20,
                    color: configured ? EduraColors.success : EduraColors.warning,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          configured
                              ? 'Terhubung (${app.aiConfig.model})'
                              : 'API AI belum dikonfigurasi',
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          configured
                              ? 'Disesuaikan untuk jenjang $level.'
                              : 'Hubungkan API OpenAI-compatible atau Gemini untuk menggunakan tutor AI nyata.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: _openConfigDialog,
                    child: Text(configured ? 'Ubah' : 'Atur'),
                  ),
                ],
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: EduraColors.dangerSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(color: EduraColors.danger, fontSize: 12.5),
                ),
              ),
            ),
          Expanded(
            child: _messages.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const SizedBox(height: 12),
                      Text(
                        'Bantuan belajar yang disesuaikan untuk jenjang $level',
                        style: theme.textTheme.titleMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          'Jelaskan konsep fotosintesis dengan sederhana',
                          'Beri contoh soal persamaan linear beserta langkah',
                          'Buat rangkuman cara belajar efektif',
                        ].map((prompt) {
                          return ActionChip(
                            label: Text(prompt, style: const TextStyle(fontSize: 12)),
                            onPressed: () => _send(prompt),
                          );
                        }).toList(),
                      ),
                    ],
                  )
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.all(16),
                    itemCount: _messages.length + (_sending ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _messages.length) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: EduraBadge(label: 'Menyusun jawaban...'),
                          ),
                        );
                      }
                      final m = _messages[index];
                      final isUser = m.role == 'user';
                      return Align(
                        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.82,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                          decoration: BoxDecoration(
                            color: isUser
                                ? EduraColors.navy
                                : theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: isUser
                                ? null
                                : Border.all(color: theme.colorScheme.outline),
                          ),
                          child: SelectableText(
                            m.content,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.45,
                              color: isUser ? Colors.white : theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: 'Tanyakan materi atau soal...',
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: EduraColors.blue,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: _sending ? null : () => _send(),
                    icon: const Icon(Icons.send_rounded, size: 20),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
