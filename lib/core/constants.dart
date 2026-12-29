/// Core constants for EDURA ("Belajar Tanpa Batas.").
class EduraConstants {
  static const String appName = 'EDURA';
  static const String tagline = 'Belajar Tanpa Batas.';
  static const String version = '1.0.0';

  static const List<String> educationLevels = [
    'SD',
    'SMP',
    'SMA',
    'SMK',
    'Perguruan Tinggi',
    'Pembelajaran Umum',
  ];

  static const List<String> difficultyLevels = [
    'Dasar',
    'Menengah',
    'Lanjutan',
  ];

  /// Default academic and general skill subject catalog.
  static const List<Map<String, String>> defaultSubjects = [
    {
      'name': 'Matematika',
      'category': 'Akademik',
      'description': 'Aritmetika, aljabar, geometri, statistika, dan kalkulus.',
    },
    {
      'name': 'Bahasa Indonesia',
      'category': 'Akademik',
      'description': 'Literasi membaca, tata bahasa, menulis efektif, dan sastra.',
    },
    {
      'name': 'Bahasa Inggris',
      'category': 'Akademik',
      'description': 'Grammar, kosakata, reading comprehension, dan komunikasi.',
    },
    {
      'name': 'IPA',
      'category': 'Sains',
      'description': 'Ilmu pengetahuan alam terpadu untuk fondasi sains.',
    },
    {
      'name': 'IPS',
      'category': 'Sosial',
      'description': 'Geografi, sosiologi dasar, dan dinamika masyarakat.',
    },
    {
      'name': 'Sejarah',
      'category': 'Sosial',
      'description': 'Peristiwa sejarah Indonesia dan peradaban dunia.',
    },
    {
      'name': 'Informatika',
      'category': 'Teknologi',
      'description': 'Logika pemrograman, algoritma, struktur data, dan komputer.',
    },
    {
      'name': 'Fisika',
      'category': 'Sains',
      'description': 'Mekanika, energi, gelombang, listrik, dan optik.',
    },
    {
      'name': 'Kimia',
      'category': 'Sains',
      'description': 'Struktur atom, stoikiometri, reaksi kimia, dan larutan.',
    },
    {
      'name': 'Biologi',
      'category': 'Sains',
      'description': 'Sel, genetika, anatomi, ekosistem, dan keanekaragaman hayati.',
    },
    {
      'name': 'Ekonomi',
      'category': 'Sosial',
      'description': 'Mikroekonomi, makroekonomi, akuntansi dasar, dan literasi finansial.',
    },
    {
      'name': 'Produktivitas',
      'category': 'Pengembangan',
      'description': 'Manajemen waktu, teknik belajar efektif, dan perencanaan target.',
    },
    {
      'name': 'Teknologi',
      'category': 'Teknologi',
      'description': 'Literasi digital, keamanan siber, dan perkembangan teknologi modern.',
    },
    {
      'name': 'Pengembangan Diri',
      'category': 'Pengembangan',
      'description': 'Komunikasi, berpikir kritis, kepemimpinan, dan kebiasaan baik.',
    },
    {
      'name': 'Keterampilan Umum',
      'category': 'Umum',
      'description': 'Pengetahuan praktis lintas bidang untuk kehidupan sehari-hari.',
    },
  ];

  /// Real milestone-based achievement definitions evaluated against DB metrics.
  static const List<Map<String, dynamic>> defaultAchievements = [
    {
      'code': 'first_material',
      'title': 'Langkah Pertama',
      'description': 'Menyelesaikan 1 materi pembelajaran.',
      'metric': 'materials_completed',
      'threshold': 1,
    },
    {
      'code': 'five_materials',
      'title': 'Pembelajar Konsisten',
      'description': 'Menyelesaikan 5 materi pembelajaran.',
      'metric': 'materials_completed',
      'threshold': 5,
    },
    {
      'code': 'first_focus',
      'title': 'Sesi Fokus Perdana',
      'description': 'Menyelesaikan 1 sesi Pomodoro di EDURA Focus.',
      'metric': 'focus_sessions',
      'threshold': 1,
    },
    {
      'code': 'focus_hour',
      'title': 'Disiplin Waktu',
      'description': 'Mengumpulkan total 60 menit waktu fokus.',
      'metric': 'focus_minutes',
      'threshold': 60,
    },
    {
      'code': 'first_quiz',
      'title': 'Penjelajah Kuis',
      'description': 'Menyelesaikan 1 sesi kuis evaluasi.',
      'metric': 'quiz_attempts',
      'threshold': 1,
    },
    {
      'code': 'quiz_mastery',
      'title': 'Akurasi Tinggi',
      'description': 'Meraih skor minimal 80% pada sebuah kuis.',
      'metric': 'best_quiz_score',
      'threshold': 80,
    },
    {
      'code': 'first_flashcard',
      'title': 'Pengingat Aktif',
      'description': 'Meninjau 10 kartu pada Smart Flashcard.',
      'metric': 'flashcard_reviews',
      'threshold': 10,
    },
    {
      'code': 'memory_player',
      'title': 'Latihan Kognitif',
      'description': 'Menyelesaikan 3 sesi permainan Memory Training.',
      'metric': 'memory_games',
      'threshold': 3,
    },
  ];

  static const List<String> daysOfWeek = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static const String spotifyRedirectUri = 'edura://callback';
}
