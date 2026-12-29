import 'dart:convert';
import 'package:http/http.dart' as http;

class AiTutorConfig {
  final String provider; // 'openai_compatible' or 'gemini'
  final String endpoint;
  final String apiKey;
  final String model;

  const AiTutorConfig({
    this.provider = 'openai_compatible',
    this.endpoint = '',
    this.apiKey = '',
    this.model = '',
  });

  bool get isConfigured =>
      apiKey.trim().isNotEmpty &&
      (provider == 'gemini' || endpoint.trim().isNotEmpty) &&
      model.trim().isNotEmpty;
}

class AiTutorException implements Exception {
  final String message;
  const AiTutorException(this.message);
  @override
  String toString() => message;
}

/// Real HTTP client for EDURA AI Tutor.
/// Never generates fake fallback responses when API is not configured.
class AiTutorService {
  final http.Client _client;

  AiTutorService({http.Client? client}) : _client = client ?? http.Client();

  Future<String> sendMessage({
    required AiTutorConfig config,
    required String educationLevel,
    required List<({String role, String content})> history,
    required String userPrompt,
  }) async {
    if (!config.isConfigured) {
      throw const AiTutorException(
        'API AI Tutor belum dikonfigurasi. Tambahkan endpoint, model, dan API Key di menu Pengaturan AI.',
      );
    }

    final systemInstruction =
        'Kamu adalah EDURA AI Tutor untuk platform pendidikan gratis EDURA ("Belajar Tanpa Batas."). '
        'Jenjang pengguna saat ini: $educationLevel. '
        'Jawab dalam Bahasa Indonesia yang jelas, ramah, akurat, dan terstruktur sesuai tingkat pemahaman pengguna. '
        'Bantu jelaskan konsep dengan bahasa sederhana, berikan contoh relevan, atau buat rangkuman jika diminta.';

    if (config.provider == 'gemini') {
      return _callGemini(config, systemInstruction, history, userPrompt);
    }
    return _callOpenAiCompatible(config, systemInstruction, history, userPrompt);
  }

  Future<String> _callOpenAiCompatible(
    AiTutorConfig config,
    String systemInstruction,
    List<({String role, String content})> history,
    String userPrompt,
  ) async {
    final uri = Uri.parse(config.endpoint.trim());
    final messages = <Map<String, String>>[
      {'role': 'system', 'content': systemInstruction},
      ...history.take(12).map((m) => {'role': m.role, 'content': m.content}),
      {'role': 'user', 'content': userPrompt},
    ];

    final response = await _client
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${config.apiKey.trim()}',
          },
          body: jsonEncode({
            'model': config.model.trim(),
            'messages': messages,
            'temperature': 0.5,
          }),
        )
        .timeout(const Duration(seconds: 35));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AiTutorException(
        'Server AI mengembalikan status HTTP ${response.statusCode}. Periksa URL endpoint, model, dan API key.',
      );
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = data['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) {
      throw const AiTutorException('Respons AI tidak berisi jawaban.');
    }
    final content = (choices.first['message']?['content'] as String?)?.trim() ?? '';
    if (content.isEmpty) {
      throw const AiTutorException('Respons AI kosong.');
    }
    return content;
  }

  Future<String> _callGemini(
    AiTutorConfig config,
    String systemInstruction,
    List<({String role, String content})> history,
    String userPrompt,
  ) async {
    final model = config.model.trim();
    final base = config.endpoint.trim().isNotEmpty
        ? config.endpoint.trim()
        : 'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent';
    final uri = Uri.parse('$base?key=${Uri.encodeQueryComponent(config.apiKey.trim())}');

    final contents = <Map<String, dynamic>>[
      ...history.take(12).map((m) => {
            'role': m.role == 'assistant' ? 'model' : 'user',
            'parts': [
              {'text': m.content},
            ],
          }),
      {
        'role': 'user',
        'parts': [
          {'text': userPrompt},
        ],
      },
    ];

    final response = await _client
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'systemInstruction': {
              'parts': [
                {'text': systemInstruction},
              ],
            },
            'contents': contents,
          }),
        )
        .timeout(const Duration(seconds: 35));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AiTutorException(
        'Server Gemini mengembalikan status HTTP ${response.statusCode}. Periksa model dan API key.',
      );
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = data['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) {
      throw const AiTutorException('Respons Gemini tidak berisi kandidat jawaban.');
    }
    final parts = candidates.first['content']?['parts'] as List<dynamic>?;
    final text = parts?.map((p) => (p['text'] as String?) ?? '').join('\n').trim() ?? '';
    if (text.isEmpty) {
      throw const AiTutorException('Respons Gemini kosong.');
    }
    return text;
  }
}
