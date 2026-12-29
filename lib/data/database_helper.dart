import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../core/constants.dart';

/// Relational SQLite database for EDURA with foreign keys enabled.
/// Contains all 18 requested entities plus supporting feature tables.
class EduraDatabase {
  EduraDatabase._();

  static final EduraDatabase instance = EduraDatabase._();
  static const int _schemaVersion = 1;
  static const String _dbFileName = 'edura_app.db';

  Database? _db;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbFileName);
    _db = await openDatabase(
      fullPath,
      version: _schemaVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await createSchema(db);
        await seedReferenceCatalog(db);
      },
    );
    return _db!;
  }

  /// Exposed for unit testing with in-memory SQLite (sqflite_common_ffi).
  void setTestDatabase(Database db) {
    _db = db;
  }

  static Future<void> createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE users (
        id TEXT PRIMARY KEY,
        email TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        password_salt TEXT NOT NULL,
        recovery_hash TEXT NOT NULL,
        recovery_salt TEXT NOT NULL,
        role TEXT NOT NULL CHECK(role IN ('admin', 'user')),
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE user_profiles (
        user_id TEXT PRIMARY KEY,
        full_name TEXT NOT NULL,
        photo_url TEXT,
        education_level TEXT NOT NULL,
        interests TEXT NOT NULL DEFAULT '',
        daily_study_goal_minutes INTEGER NOT NULL DEFAULT 60,
        daily_focus_goal_sessions INTEGER NOT NULL DEFAULT 4,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE subjects (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL UNIQUE,
        category TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE learning_materials (
        id TEXT PRIMARY KEY,
        subject_id TEXT NOT NULL,
        education_level TEXT NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        difficulty TEXT NOT NULL,
        content TEXT NOT NULL DEFAULT '',
        summary TEXT NOT NULL DEFAULT '',
        illustration_url TEXT,
        video_url TEXT,
        practice_question TEXT,
        practice_explanation TEXT,
        estimated_minutes INTEGER NOT NULL DEFAULT 15,
        created_by TEXT,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (subject_id) REFERENCES subjects (id) ON DELETE CASCADE,
        FOREIGN KEY (created_by) REFERENCES users (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE lessons (
        id TEXT PRIMARY KEY,
        material_id TEXT NOT NULL,
        order_index INTEGER NOT NULL DEFAULT 0,
        title TEXT NOT NULL,
        body TEXT NOT NULL DEFAULT '',
        duration_minutes INTEGER NOT NULL DEFAULT 10,
        FOREIGN KEY (material_id) REFERENCES learning_materials (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE video_lessons (
        id TEXT PRIMARY KEY,
        subject_id TEXT NOT NULL,
        material_id TEXT,
        education_level TEXT NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        video_url TEXT NOT NULL,
        duration_seconds INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (subject_id) REFERENCES subjects (id) ON DELETE CASCADE,
        FOREIGN KEY (material_id) REFERENCES learning_materials (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE video_notes (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        video_id TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        watched_percent INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL,
        UNIQUE(user_id, video_id),
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
        FOREIGN KEY (video_id) REFERENCES video_lessons (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE quizzes (
        id TEXT PRIMARY KEY,
        subject_id TEXT NOT NULL,
        material_id TEXT,
        education_level TEXT NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        difficulty TEXT NOT NULL,
        time_limit_minutes INTEGER,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (subject_id) REFERENCES subjects (id) ON DELETE CASCADE,
        FOREIGN KEY (material_id) REFERENCES learning_materials (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE quiz_questions (
        id TEXT PRIMARY KEY,
        quiz_id TEXT NOT NULL,
        type TEXT NOT NULL CHECK(type IN ('multiple_choice', 'true_false')),
        prompt TEXT NOT NULL,
        options_json TEXT NOT NULL,
        correct_index INTEGER NOT NULL,
        explanation TEXT NOT NULL DEFAULT '',
        order_index INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (quiz_id) REFERENCES quizzes (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE quiz_attempts (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        quiz_id TEXT NOT NULL,
        score_percent INTEGER NOT NULL,
        correct_count INTEGER NOT NULL,
        total_questions INTEGER NOT NULL,
        duration_seconds INTEGER NOT NULL DEFAULT 0,
        wrong_question_ids TEXT NOT NULL DEFAULT '',
        completed_at TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
        FOREIGN KEY (quiz_id) REFERENCES quizzes (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE flashcard_decks (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        subject_id TEXT,
        title TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'Umum',
        created_at TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
        FOREIGN KEY (subject_id) REFERENCES subjects (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE flashcards (
        id TEXT PRIMARY KEY,
        deck_id TEXT NOT NULL,
        question TEXT NOT NULL,
        answer TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'new',
        repetitions INTEGER NOT NULL DEFAULT 0,
        interval_days INTEGER NOT NULL DEFAULT 0,
        ease_factor REAL NOT NULL DEFAULT 2.5,
        next_review_at TEXT NOT NULL,
        FOREIGN KEY (deck_id) REFERENCES flashcard_decks (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE flashcard_reviews (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        flashcard_id TEXT NOT NULL,
        rating INTEGER NOT NULL,
        reviewed_at TEXT NOT NULL,
        next_review_at TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
        FOREIGN KEY (flashcard_id) REFERENCES flashcards (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE focus_sessions (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        duration_minutes INTEGER NOT NULL,
        break_minutes INTEGER NOT NULL,
        ambient_sound TEXT NOT NULL DEFAULT 'none',
        completed INTEGER NOT NULL DEFAULT 1,
        started_at TEXT NOT NULL,
        completed_at TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE study_notes (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        subject_id TEXT,
        folder TEXT NOT NULL DEFAULT 'Umum',
        title TEXT NOT NULL,
        content TEXT NOT NULL DEFAULT '',
        updated_at TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
        FOREIGN KEY (subject_id) REFERENCES subjects (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE study_tasks (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        title TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'Umum',
        due_date TEXT,
        is_done INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE study_schedules (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        subject_name TEXT NOT NULL,
        day_of_week TEXT NOT NULL,
        start_time TEXT NOT NULL,
        duration_minutes INTEGER NOT NULL DEFAULT 45,
        note TEXT NOT NULL DEFAULT '',
        reminder_enabled INTEGER NOT NULL DEFAULT 1,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE bookmarks (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        item_type TEXT NOT NULL,
        item_id TEXT NOT NULL,
        title TEXT NOT NULL,
        created_at TEXT NOT NULL,
        UNIQUE(user_id, item_type, item_id),
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE achievements (
        code TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        metric TEXT NOT NULL,
        threshold INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE user_achievements (
        user_id TEXT NOT NULL,
        achievement_code TEXT NOT NULL,
        unlocked_at TEXT NOT NULL,
        PRIMARY KEY (user_id, achievement_code),
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
        FOREIGN KEY (achievement_code) REFERENCES achievements (code) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE user_progress (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        material_id TEXT NOT NULL,
        progress_percent INTEGER NOT NULL DEFAULT 0,
        time_spent_seconds INTEGER NOT NULL DEFAULT 0,
        completed INTEGER NOT NULL DEFAULT 0,
        last_opened_at TEXT NOT NULL,
        UNIQUE(user_id, material_id),
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
        FOREIGN KEY (material_id) REFERENCES learning_materials (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE memory_scores (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        game_type TEXT NOT NULL,
        difficulty_level INTEGER NOT NULL,
        score INTEGER NOT NULL,
        duration_seconds INTEGER NOT NULL,
        played_at TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE spotify_playlists (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        title TEXT NOT NULL,
        spotify_url TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'Favorit',
        created_at TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE ai_messages (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        role TEXT NOT NULL,
        content TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('CREATE INDEX idx_materials_subject ON learning_materials(subject_id)');
    await db.execute('CREATE INDEX idx_materials_level ON learning_materials(education_level)');
    await db.execute('CREATE INDEX idx_progress_user ON user_progress(user_id)');
    await db.execute('CREATE INDEX idx_focus_user ON focus_sessions(user_id)');
    await db.execute('CREATE INDEX idx_attempts_user ON quiz_attempts(user_id)');
    await db.execute('CREATE INDEX idx_flashcards_deck ON flashcards(deck_id)');
    await db.execute('CREATE INDEX idx_notes_user ON study_notes(user_id)');
  }

  /// Seeds only structural subject taxonomy and achievement rules.
  /// Never seeds fake users, fake stats, or fake official course content.
  static Future<void> seedReferenceCatalog(Database db) async {
    final now = DateTime.now().toIso8601String();
    final batch = db.batch();
    for (var i = 0; i < EduraConstants.defaultSubjects.length; i++) {
      final item = EduraConstants.defaultSubjects[i];
      batch.insert(
        'subjects',
        {
          'id': 'subj_${item['name']!.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}',
          'name': item['name'],
          'category': item['category'],
          'description': item['description'],
          'created_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    for (final a in EduraConstants.defaultAchievements) {
      batch.insert(
        'achievements',
        a,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }
}
