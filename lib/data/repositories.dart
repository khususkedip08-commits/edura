import 'package:sqflite/sqflite.dart';
import '../core/constants.dart';
import '../core/security.dart';
import 'database_helper.dart';
import 'models.dart';

class EduraAuthException implements Exception {
  final String message;
  const EduraAuthException(this.message);
  @override
  String toString() => message;
}

class EduraPermissionException implements Exception {
  final String message;
  const EduraPermissionException(this.message);
  @override
  String toString() => message;
}

class EduraRepository {
  final EduraDatabase _dbHelper;

  EduraRepository({EduraDatabase? dbHelper})
      : _dbHelper = dbHelper ?? EduraDatabase.instance;

  Future<Database> get _db => _dbHelper.database;

  // ===================== AUTH & USERS =====================

  Future<int> getUserCount() async {
    final db = await _db;
    final res = await db.rawQuery('SELECT COUNT(*) AS c FROM users');
    return Sqflite.firstIntValue(res) ?? 0;
  }

  /// Registers a new user with salted iterative HMAC-SHA256 password hash.
  /// Returns the created user + profile and a one-time plain recovery code.
  Future<({UserWithProfile account, String recoveryCode})> register({
    required String fullName,
    required String email,
    required String password,
    required String educationLevel,
    String interests = '',
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (fullName.trim().length < 2) {
      throw const EduraAuthException('Nama lengkap minimal 2 karakter.');
    }
    if (!normalizedEmail.contains('@') || !normalizedEmail.contains('.')) {
      throw const EduraAuthException('Format email tidak valid.');
    }
    if (password.length < 6) {
      throw const EduraAuthException('Password minimal 6 karakter.');
    }

    final db = await _db;
    final existing = await db.query(
      'users',
      columns: ['id'],
      where: 'email = ?',
      whereArgs: [normalizedEmail],
    );
    if (existing.isNotEmpty) {
      throw const EduraAuthException('Email sudah terdaftar. Silakan login.');
    }

    // First account ever registered on this device receives admin role
    // so content, quizzes, and users can be managed without hardcoded backdoors.
    final count = await getUserCount();
    final role = count == 0 ? 'admin' : 'user';

    final now = DateTime.now().toIso8601String();
    final userId = EduraSecurity.generateId('usr');
    final pwSalt = EduraSecurity.generateSalt();
    final pwHash = EduraSecurity.hashSecret(password, pwSalt);
    final recoveryCode = EduraSecurity.generateRecoveryCode();
    final recSalt = EduraSecurity.generateSalt();
    final recHash = EduraSecurity.hashSecret(recoveryCode, recSalt);

    final user = AppUser(
      id: userId,
      email: normalizedEmail,
      passwordHash: pwHash,
      passwordSalt: pwSalt,
      recoveryHash: recHash,
      recoverySalt: recSalt,
      role: role,
      createdAt: now,
    );
    final profile = UserProfile(
      userId: userId,
      fullName: fullName.trim(),
      educationLevel: educationLevel,
      interests: interests,
      updatedAt: now,
    );

    await db.transaction((txn) async {
      await txn.insert('users', user.toMap());
      await txn.insert('user_profiles', profile.toMap());
    });

    return (account: UserWithProfile(user: user, profile: profile), recoveryCode: recoveryCode);
  }

  Future<UserWithProfile> login({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final db = await _db;
    final rows = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [normalizedEmail],
    );
    if (rows.isEmpty) {
      throw const EduraAuthException('Email atau password tidak sesuai.');
    }
    final user = AppUser.fromMap(rows.first);
    final ok = EduraSecurity.verifySecret(password, user.passwordSalt, user.passwordHash);
    if (!ok) {
      throw const EduraAuthException('Email atau password tidak sesuai.');
    }
    final profile = await getProfile(user.id);
    return UserWithProfile(user: user, profile: profile);
  }

  Future<void> resetPasswordWithRecoveryCode({
    required String email,
    required String recoveryCode,
    required String newPassword,
  }) async {
    if (newPassword.length < 6) {
      throw const EduraAuthException('Password baru minimal 6 karakter.');
    }
    final db = await _db;
    final normalizedEmail = email.trim().toLowerCase();
    final rows = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [normalizedEmail],
    );
    if (rows.isEmpty) {
      throw const EduraAuthException('Email atau kode pemulihan tidak cocok.');
    }
    final user = AppUser.fromMap(rows.first);
    final normalizedCode = recoveryCode.trim().toUpperCase();
    final ok = EduraSecurity.verifySecret(normalizedCode, user.recoverySalt, user.recoveryHash);
    if (!ok) {
      throw const EduraAuthException('Email atau kode pemulihan tidak cocok.');
    }
    final newSalt = EduraSecurity.generateSalt();
    final newHash = EduraSecurity.hashSecret(newPassword, newSalt);
    await db.update(
      'users',
      {'password_hash': newHash, 'password_salt': newSalt},
      where: 'id = ?',
      whereArgs: [user.id],
    );
  }

  Future<UserWithProfile?> getUserWithProfile(String userId) async {
    final db = await _db;
    final rows = await db.query('users', where: 'id = ?', whereArgs: [userId]);
    if (rows.isEmpty) return null;
    final user = AppUser.fromMap(rows.first);
    final profile = await getProfile(userId);
    return UserWithProfile(user: user, profile: profile);
  }

  Future<UserProfile> getProfile(String userId) async {
    final db = await _db;
    final rows = await db.query('user_profiles', where: 'user_id = ?', whereArgs: [userId]);
    if (rows.isEmpty) {
      return UserProfile(
        userId: userId,
        fullName: 'Pengguna EDURA',
        educationLevel: 'SMA',
        updatedAt: DateTime.now().toIso8601String(),
      );
    }
    return UserProfile.fromMap(rows.first);
  }

  Future<void> updateProfile(UserProfile profile) async {
    final db = await _db;
    await db.update(
      'user_profiles',
      {
        ...profile.toMap(),
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'user_id = ?',
      whereArgs: [profile.userId],
    );
  }

  Future<void> _requireAdmin(String actorUserId) async {
    final db = await _db;
    final rows = await db.query(
      'users',
      columns: ['role'],
      where: 'id = ?',
      whereArgs: [actorUserId],
    );
    if (rows.isEmpty || rows.first['role'] != 'admin') {
      throw const EduraPermissionException(
        'Akses ditolak. Fitur ini hanya tersedia untuk Administrator.',
      );
    }
  }

  // ===================== ADMIN: USERS & OVERVIEW =====================

  Future<AdminOverviewStats> getAdminStats(String actorUserId) async {
    await _requireAdmin(actorUserId);
    final db = await _db;
    Future<int> count(String table, [String? where]) async {
      final sql = where == null
          ? 'SELECT COUNT(*) FROM $table'
          : 'SELECT COUNT(*) FROM $table WHERE $where';
      return Sqflite.firstIntValue(await db.rawQuery(sql)) ?? 0;
    }

    return AdminOverviewStats(
      totalUsers: await count('users'),
      totalAdminUsers: await count('users', "role = 'admin'"),
      totalSubjects: await count('subjects'),
      totalMaterials: await count('learning_materials'),
      totalVideos: await count('video_lessons'),
      totalQuizzes: await count('quizzes'),
      totalQuizAttempts: await count('quiz_attempts'),
      totalFocusSessions: await count('focus_sessions'),
    );
  }

  Future<List<UserWithProfile>> listAllUsers(String actorUserId) async {
    await _requireAdmin(actorUserId);
    final db = await _db;
    final users = await db.query('users', orderBy: 'created_at DESC');
    final result = <UserWithProfile>[];
    for (final row in users) {
      final user = AppUser.fromMap(row);
      final profile = await getProfile(user.id);
      result.add(UserWithProfile(user: user, profile: profile));
    }
    return result;
  }

  Future<void> setUserRole({
    required String actorUserId,
    required String targetUserId,
    required String role,
  }) async {
    await _requireAdmin(actorUserId);
    if (role != 'admin' && role != 'user') return;
    final db = await _db;
    await db.update('users', {'role': role}, where: 'id = ?', whereArgs: [targetUserId]);
  }

  Future<void> deleteUser({
    required String actorUserId,
    required String targetUserId,
  }) async {
    await _requireAdmin(actorUserId);
    if (actorUserId == targetUserId) {
      throw const EduraPermissionException('Tidak dapat menghapus akun yang sedang aktif.');
    }
    final db = await _db;
    await db.delete('users', where: 'id = ?', whereArgs: [targetUserId]);
  }

  /// Promotes a user via the hidden admin portal gesture.
  Future<void> grantHiddenAdminRole(String userId) async {
    final db = await _db;
    await db.update('users', {'role': 'admin'}, where: 'id = ?', whereArgs: [userId]);
  }

  /// Imports subjects, quizzes, questions, and materials pushed by the EDURA MCP server.
  Future<({int subjects, int materials, int quizzes, int questions})> importMcpBundle(
    Map<String, dynamic> bundle,
  ) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    int subjCount = 0;
    int matCount = 0;
    int quizCount = 0;
    int qCount = 0;

    final subjects = (bundle['subjects'] as List<dynamic>?) ?? [];
    for (final raw in subjects) {
      final m = raw as Map<String, dynamic>;
      final name = (m['name'] as String?)?.trim() ?? '';
      if (name.isEmpty) continue;
      final id = (m['id'] as String?)?.trim() ??
          'subj_${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}';
      await db.insert(
        'subjects',
        {
          'id': id,
          'name': name,
          'category': (m['category'] as String?) ?? 'Umum',
          'description': (m['description'] as String?) ?? '',
          'created_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      subjCount++;
    }

    final materials = (bundle['materials'] as List<dynamic>?) ?? [];
    for (final raw in materials) {
      final m = raw as Map<String, dynamic>;
      final title = (m['title'] as String?)?.trim() ?? '';
      final subjectId = (m['subject_id'] as String?)?.trim() ?? '';
      if (title.isEmpty || subjectId.isEmpty) continue;
      await db.insert(
        'learning_materials',
        {
          'id': (m['id'] as String?) ?? EduraSecurity.generateId('mat'),
          'subject_id': subjectId,
          'education_level': (m['education_level'] as String?) ?? 'SMA',
          'title': title,
          'description': (m['description'] as String?) ?? '',
          'difficulty': (m['difficulty'] as String?) ?? 'Menengah',
          'content': (m['content'] as String?) ?? '',
          'summary': (m['summary'] as String?) ?? '',
          'video_url': m['video_url'] as String?,
          'practice_question': m['practice_question'] as String?,
          'practice_explanation': m['practice_explanation'] as String?,
          'estimated_minutes': (m['estimated_minutes'] as int?) ?? 15,
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      matCount++;
    }

    final quizzes = (bundle['quizzes'] as List<dynamic>?) ?? [];
    for (final raw in quizzes) {
      final q = raw as Map<String, dynamic>;
      final title = (q['title'] as String?)?.trim() ?? '';
      final subjectId = (q['subject_id'] as String?)?.trim() ?? 'subj_matematika';
      if (title.isEmpty) continue;
      final quizId = (q['id'] as String?) ?? EduraSecurity.generateId('qz');
      await db.insert(
        'quizzes',
        {
          'id': quizId,
          'subject_id': subjectId,
          'material_id': q['material_id'] as String?,
          'education_level': (q['education_level'] as String?) ?? 'SMA',
          'title': title,
          'description': (q['description'] as String?) ?? '',
          'difficulty': (q['difficulty'] as String?) ?? 'Menengah',
          'time_limit_minutes': q['time_limit_minutes'] as int?,
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      quizCount++;

      final questions = (q['questions'] as List<dynamic>?) ?? [];
      for (var i = 0; i < questions.length; i++) {
        final qq = questions[i] as Map<String, dynamic>;
        final prompt = (qq['prompt'] as String?)?.trim() ?? '';
        final options = ((qq['options'] as List<dynamic>?) ?? [])
            .map((e) => e.toString())
            .where((s) => s.isNotEmpty)
            .toList();
        if (prompt.isEmpty || options.length < 2) continue;
        await db.insert(
          'quiz_questions',
          {
            'id': (qq['id'] as String?) ?? EduraSecurity.generateId('qq'),
            'quiz_id': quizId,
            'type': (qq['type'] as String?) ?? 'multiple_choice',
            'prompt': prompt,
            'options_json': options.join('||'),
            'correct_index': ((qq['correct_index'] as int?) ?? 0).clamp(0, options.length - 1),
            'explanation': (qq['explanation'] as String?) ?? '',
            'order_index': i,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        qCount++;
      }
    }

    return (
      subjects: subjCount,
      materials: matCount,
      quizzes: quizCount,
      questions: qCount,
    );
  }

  // ===================== SUBJECTS =====================

  Future<List<Subject>> getSubjects() async {
    final db = await _db;
    final rows = await db.query('subjects', orderBy: 'name ASC');
    return rows.map(Subject.fromMap).toList();
  }

  Future<void> upsertSubject({
    required String actorUserId,
    required Subject subject,
  }) async {
    await _requireAdmin(actorUserId);
    final db = await _db;
    await db.insert(
      'subjects',
      subject.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteSubject({
    required String actorUserId,
    required String subjectId,
  }) async {
    await _requireAdmin(actorUserId);
    final db = await _db;
    await db.delete('subjects', where: 'id = ?', whereArgs: [subjectId]);
  }

  // ===================== MATERIALS & LESSONS =====================

  Future<List<LearningMaterial>> getMaterials({
    String? subjectId,
    String? educationLevel,
    String? query,
  }) async {
    final db = await _db;
    final clauses = <String>[];
    final args = <Object?>[];

    if (subjectId != null && subjectId.isNotEmpty) {
      clauses.add('subject_id = ?');
      args.add(subjectId);
    }
    if (educationLevel != null && educationLevel.isNotEmpty && educationLevel != 'Semua') {
      clauses.add('education_level = ?');
      args.add(educationLevel);
    }
    if (query != null && query.trim().isNotEmpty) {
      clauses.add('(title LIKE ? OR description LIKE ?)');
      args.add('%${query.trim()}%');
      args.add('%${query.trim()}%');
    }

    final rows = await db.query(
      'learning_materials',
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: clauses.isEmpty ? null : args,
      orderBy: 'updated_at DESC',
    );
    return rows.map(LearningMaterial.fromMap).toList();
  }

  Future<LearningMaterial?> getMaterialById(String id) async {
    final db = await _db;
    final rows = await db.query('learning_materials', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return LearningMaterial.fromMap(rows.first);
  }

  Future<void> upsertMaterial({
    required String actorUserId,
    required LearningMaterial material,
  }) async {
    await _requireAdmin(actorUserId);
    final db = await _db;
    await db.insert(
      'learning_materials',
      material.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteMaterial({
    required String actorUserId,
    required String materialId,
  }) async {
    await _requireAdmin(actorUserId);
    final db = await _db;
    await db.delete('learning_materials', where: 'id = ?', whereArgs: [materialId]);
  }

  Future<List<Lesson>> getLessons(String materialId) async {
    final db = await _db;
    final rows = await db.query(
      'lessons',
      where: 'material_id = ?',
      whereArgs: [materialId],
      orderBy: 'order_index ASC',
    );
    return rows.map(Lesson.fromMap).toList();
  }

  Future<void> upsertLesson({
    required String actorUserId,
    required Lesson lesson,
  }) async {
    await _requireAdmin(actorUserId);
    final db = await _db;
    await db.insert('lessons', lesson.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteLesson({
    required String actorUserId,
    required String lessonId,
  }) async {
    await _requireAdmin(actorUserId);
    final db = await _db;
    await db.delete('lessons', where: 'id = ?', whereArgs: [lessonId]);
  }

  // ===================== VIDEO LESSONS =====================

  Future<List<VideoLesson>> getVideoLessons({
    String? subjectId,
    String? educationLevel,
  }) async {
    final db = await _db;
    final clauses = <String>[];
    final args = <Object?>[];
    if (subjectId != null && subjectId.isNotEmpty) {
      clauses.add('subject_id = ?');
      args.add(subjectId);
    }
    if (educationLevel != null && educationLevel.isNotEmpty && educationLevel != 'Semua') {
      clauses.add('education_level = ?');
      args.add(educationLevel);
    }
    final rows = await db.query(
      'video_lessons',
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: clauses.isEmpty ? null : args,
      orderBy: 'updated_at DESC',
    );
    return rows.map(VideoLesson.fromMap).toList();
  }

  Future<void> upsertVideoLesson({
    required String actorUserId,
    required VideoLesson video,
  }) async {
    await _requireAdmin(actorUserId);
    final db = await _db;
    await db.insert(
      'video_lessons',
      video.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteVideoLesson({
    required String actorUserId,
    required String videoId,
  }) async {
    await _requireAdmin(actorUserId);
    final db = await _db;
    await db.delete('video_lessons', where: 'id = ?', whereArgs: [videoId]);
  }

  Future<({String note, int watchedPercent})> getVideoNote(
    String userId,
    String videoId,
  ) async {
    final db = await _db;
    final rows = await db.query(
      'video_notes',
      where: 'user_id = ? AND video_id = ?',
      whereArgs: [userId, videoId],
    );
    if (rows.isEmpty) return (note: '', watchedPercent: 0);
    return (
      note: (rows.first['note'] as String?) ?? '',
      watchedPercent: (rows.first['watched_percent'] as int?) ?? 0,
    );
  }

  Future<void> saveVideoNote({
    required String userId,
    required String videoId,
    required String note,
    required int watchedPercent,
  }) async {
    final db = await _db;
    await db.insert(
      'video_notes',
      {
        'id': 'vn_${userId}_$videoId',
        'user_id': userId,
        'video_id': videoId,
        'note': note,
        'watched_percent': watchedPercent.clamp(0, 100),
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ===================== QUIZZES =====================

  Future<List<Quiz>> getQuizzes({String? subjectId, String? educationLevel}) async {
    final db = await _db;
    final clauses = <String>[];
    final args = <Object?>[];
    if (subjectId != null && subjectId.isNotEmpty) {
      clauses.add('subject_id = ?');
      args.add(subjectId);
    }
    if (educationLevel != null && educationLevel.isNotEmpty && educationLevel != 'Semua') {
      clauses.add('education_level = ?');
      args.add(educationLevel);
    }
    final rows = await db.query(
      'quizzes',
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: clauses.isEmpty ? null : args,
      orderBy: 'updated_at DESC',
    );
    return rows.map(Quiz.fromMap).toList();
  }

  Future<void> upsertQuiz({
    required String actorUserId,
    required Quiz quiz,
  }) async {
    await _requireAdmin(actorUserId);
    final db = await _db;
    await db.insert('quizzes', quiz.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteQuiz({
    required String actorUserId,
    required String quizId,
  }) async {
    await _requireAdmin(actorUserId);
    final db = await _db;
    await db.delete('quizzes', where: 'id = ?', whereArgs: [quizId]);
  }

  Future<List<QuizQuestion>> getQuizQuestions(String quizId) async {
    final db = await _db;
    final rows = await db.query(
      'quiz_questions',
      where: 'quiz_id = ?',
      whereArgs: [quizId],
      orderBy: 'order_index ASC',
    );
    return rows.map(QuizQuestion.fromMap).toList();
  }

  Future<void> upsertQuizQuestion({
    required String actorUserId,
    required QuizQuestion question,
  }) async {
    await _requireAdmin(actorUserId);
    final db = await _db;
    await db.insert(
      'quiz_questions',
      question.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteQuizQuestion({
    required String actorUserId,
    required String questionId,
  }) async {
    await _requireAdmin(actorUserId);
    final db = await _db;
    await db.delete('quiz_questions', where: 'id = ?', whereArgs: [questionId]);
  }

  Future<void> saveQuizAttempt(QuizAttempt attempt) async {
    final db = await _db;
    await db.insert('quiz_attempts', attempt.toMap());
    await _syncAchievements(attempt.userId);
  }

  Future<List<QuizAttempt>> getQuizAttempts(String userId) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT a.*, q.title AS quiz_title
      FROM quiz_attempts a
      LEFT JOIN quizzes q ON q.id = a.quiz_id
      WHERE a.user_id = ?
      ORDER BY a.completed_at DESC
    ''', [userId]);
    return rows.map(QuizAttempt.fromMap).toList();
  }

  // ===================== USER PROGRESS & BOOKMARKS =====================

  Future<UserProgressRecord?> getMaterialProgress(String userId, String materialId) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT p.*, m.title AS material_title, m.education_level AS education_level
      FROM user_progress p
      JOIN learning_materials m ON m.id = p.material_id
      WHERE p.user_id = ? AND p.material_id = ?
    ''', [userId, materialId]);
    if (rows.isEmpty) return null;
    return UserProgressRecord.fromMap(rows.first);
  }

  Future<void> upsertMaterialProgress({
    required String userId,
    required String materialId,
    required int progressPercent,
    required int addSeconds,
    required bool completed,
  }) async {
    final db = await _db;
    final existing = await db.query(
      'user_progress',
      where: 'user_id = ? AND material_id = ?',
      whereArgs: [userId, materialId],
    );
    final now = DateTime.now().toIso8601String();
    if (existing.isEmpty) {
      await db.insert('user_progress', {
        'id': EduraSecurity.generateId('prg'),
        'user_id': userId,
        'material_id': materialId,
        'progress_percent': completed ? 100 : progressPercent.clamp(0, 100),
        'time_spent_seconds': addSeconds,
        'completed': completed ? 1 : 0,
        'last_opened_at': now,
      });
    } else {
      final row = existing.first;
      final prevSec = (row['time_spent_seconds'] as int?) ?? 0;
      final prevDone = (row['completed'] as int?) == 1;
      final prevPct = (row['progress_percent'] as int?) ?? 0;
      final nextDone = prevDone || completed;
      await db.update(
        'user_progress',
        {
          'progress_percent': nextDone ? 100 : (progressPercent > prevPct ? progressPercent : prevPct),
          'time_spent_seconds': prevSec + addSeconds,
          'completed': nextDone ? 1 : 0,
          'last_opened_at': now,
        },
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }
    await _syncAchievements(userId);
  }

  Future<List<UserProgressRecord>> getLearningHistory(String userId) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT p.*, m.title AS material_title, m.education_level AS education_level
      FROM user_progress p
      JOIN learning_materials m ON m.id = p.material_id
      WHERE p.user_id = ?
      ORDER BY p.last_opened_at DESC
    ''', [userId]);
    return rows.map(UserProgressRecord.fromMap).toList();
  }

  Future<bool> isBookmarked(String userId, String itemType, String itemId) async {
    final db = await _db;
    final rows = await db.query(
      'bookmarks',
      columns: ['id'],
      where: 'user_id = ? AND item_type = ? AND item_id = ?',
      whereArgs: [userId, itemType, itemId],
    );
    return rows.isNotEmpty;
  }

  Future<bool> toggleBookmark({
    required String userId,
    required String itemType,
    required String itemId,
    required String title,
  }) async {
    final db = await _db;
    final exists = await isBookmarked(userId, itemType, itemId);
    if (exists) {
      await db.delete(
        'bookmarks',
        where: 'user_id = ? AND item_type = ? AND item_id = ?',
        whereArgs: [userId, itemType, itemId],
      );
      return false;
    }
    await db.insert('bookmarks', {
      'id': EduraSecurity.generateId('bmk'),
      'user_id': userId,
      'item_type': itemType,
      'item_id': itemId,
      'title': title,
      'created_at': DateTime.now().toIso8601String(),
    });
    return true;
  }

  Future<List<Bookmark>> getBookmarks(String userId) async {
    final db = await _db;
    final rows = await db.query(
      'bookmarks',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    return rows.map(Bookmark.fromMap).toList();
  }

  // ===================== FLASHCARDS (SM-2 SPACED REPETITION) =====================

  Future<List<FlashcardDeck>> getFlashcardDecks(String userId) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final rows = await db.rawQuery('''
      SELECT d.*,
        (SELECT COUNT(*) FROM flashcards f WHERE f.deck_id = d.id) AS card_count,
        (SELECT COUNT(*) FROM flashcards f WHERE f.deck_id = d.id AND f.next_review_at <= ?) AS due_count,
        (SELECT COUNT(*) FROM flashcards f WHERE f.deck_id = d.id AND f.status = 'mastered') AS mastered_count
      FROM flashcard_decks d
      WHERE d.user_id = ?
      ORDER BY d.created_at DESC
    ''', [now, userId]);
    return rows.map(FlashcardDeck.fromMap).toList();
  }

  Future<void> createFlashcardDeck(FlashcardDeck deck) async {
    final db = await _db;
    await db.insert('flashcard_decks', deck.toMap());
  }

  Future<void> deleteFlashcardDeck(String deckId) async {
    final db = await _db;
    await db.delete('flashcard_decks', where: 'id = ?', whereArgs: [deckId]);
  }

  Future<List<Flashcard>> getFlashcards(String deckId) async {
    final db = await _db;
    final rows = await db.query(
      'flashcards',
      where: 'deck_id = ?',
      whereArgs: [deckId],
      orderBy: 'next_review_at ASC',
    );
    return rows.map(Flashcard.fromMap).toList();
  }

  Future<void> upsertFlashcard(Flashcard card) async {
    final db = await _db;
    await db.insert('flashcards', card.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteFlashcard(String cardId) async {
    final db = await _db;
    await db.delete('flashcards', where: 'id = ?', whereArgs: [cardId]);
  }

  /// Applies SM-2 spaced repetition algorithm.
  /// rating: 1 = Perlu diulang, 3 = Cukup, 5 = Dikuasai
  Future<Flashcard> reviewFlashcard({
    required String userId,
    required Flashcard card,
    required int rating,
  }) async {
    int reps = card.repetitions;
    int interval = card.intervalDays;
    double ease = card.easeFactor;
    String status = 'learning';

    if (rating < 3) {
      reps = 0;
      interval = 1;
      status = 'learning';
    } else {
      if (reps == 0) {
        interval = 1;
      } else if (reps == 1) {
        interval = 6;
      } else {
        interval = (interval * ease).round().clamp(1, 365);
      }
      reps += 1;
      status = rating >= 5 ? 'mastered' : 'learning';
    }

    ease = ease + (0.1 - (5 - rating) * (0.08 + (5 - rating) * 0.02));
    if (ease < 1.3) ease = 1.3;

    final now = DateTime.now();
    final nextReview = now.add(Duration(days: interval)).toIso8601String();

    final updated = Flashcard(
      id: card.id,
      deckId: card.deckId,
      question: card.question,
      answer: card.answer,
      status: status,
      repetitions: reps,
      intervalDays: interval,
      easeFactor: ease,
      nextReviewAt: nextReview,
    );

    final db = await _db;
    await db.transaction((txn) async {
      await txn.update('flashcards', updated.toMap(), where: 'id = ?', whereArgs: [card.id]);
      await txn.insert('flashcard_reviews', {
        'id': EduraSecurity.generateId('fcr'),
        'user_id': userId,
        'flashcard_id': card.id,
        'rating': rating,
        'reviewed_at': now.toIso8601String(),
        'next_review_at': nextReview,
      });
    });
    await _syncAchievements(userId);
    return updated;
  }

  // ===================== FOCUS SESSIONS =====================

  Future<void> saveFocusSession(FocusSession session) async {
    final db = await _db;
    await db.insert('focus_sessions', session.toMap());
    await _syncAchievements(session.userId);
  }

  Future<List<FocusSession>> getFocusSessions(String userId, {int limit = 20}) async {
    final db = await _db;
    final rows = await db.query(
      'focus_sessions',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'completed_at DESC',
      limit: limit,
    );
    return rows.map(FocusSession.fromMap).toList();
  }

  // ===================== NOTES, TASKS & SCHEDULES =====================

  Future<List<StudyNote>> getNotes(String userId, {String? folder}) async {
    final db = await _db;
    final rows = await db.query(
      'study_notes',
      where: folder == null || folder == 'Semua' ? 'user_id = ?' : 'user_id = ? AND folder = ?',
      whereArgs: folder == null || folder == 'Semua' ? [userId] : [userId, folder],
      orderBy: 'updated_at DESC',
    );
    return rows.map(StudyNote.fromMap).toList();
  }

  Future<void> upsertNote(StudyNote note) async {
    final db = await _db;
    await db.insert('study_notes', note.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteNote(String noteId) async {
    final db = await _db;
    await db.delete('study_notes', where: 'id = ?', whereArgs: [noteId]);
  }

  Future<List<StudyTask>> getTasks(String userId) async {
    final db = await _db;
    final rows = await db.query(
      'study_tasks',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'is_done ASC, created_at DESC',
    );
    return rows.map(StudyTask.fromMap).toList();
  }

  Future<void> upsertTask(StudyTask task) async {
    final db = await _db;
    await db.insert('study_tasks', task.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> toggleTask(String taskId, bool done) async {
    final db = await _db;
    await db.update('study_tasks', {'is_done': done ? 1 : 0}, where: 'id = ?', whereArgs: [taskId]);
  }

  Future<void> deleteTask(String taskId) async {
    final db = await _db;
    await db.delete('study_tasks', where: 'id = ?', whereArgs: [taskId]);
  }

  Future<List<StudySchedule>> getSchedules(String userId) async {
    final db = await _db;
    final rows = await db.query(
      'study_schedules',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'day_of_week ASC, start_time ASC',
    );
    return rows.map(StudySchedule.fromMap).toList();
  }

  Future<void> upsertSchedule(StudySchedule schedule) async {
    final db = await _db;
    await db.insert(
      'study_schedules',
      schedule.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteSchedule(String scheduleId) async {
    final db = await _db;
    await db.delete('study_schedules', where: 'id = ?', whereArgs: [scheduleId]);
  }

  // ===================== MEMORY TRAINING =====================

  Future<void> saveMemoryScore(MemoryScore score) async {
    final db = await _db;
    await db.insert('memory_scores', score.toMap());
    await _syncAchievements(score.userId);
  }

  Future<List<MemoryScore>> getMemoryScores(String userId, {int limit = 20}) async {
    final db = await _db;
    final rows = await db.query(
      'memory_scores',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'played_at DESC',
      limit: limit,
    );
    return rows.map(MemoryScore.fromMap).toList();
  }

  // ===================== SPOTIFY PLAYLISTS =====================

  Future<List<SavedSpotifyPlaylist>> getSpotifyPlaylists(String userId) async {
    final db = await _db;
    final rows = await db.query(
      'spotify_playlists',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    return rows.map(SavedSpotifyPlaylist.fromMap).toList();
  }

  Future<void> saveSpotifyPlaylist(SavedSpotifyPlaylist playlist) async {
    final db = await _db;
    await db.insert(
      'spotify_playlists',
      playlist.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteSpotifyPlaylist(String playlistId) async {
    final db = await _db;
    await db.delete('spotify_playlists', where: 'id = ?', whereArgs: [playlistId]);
  }

  // ===================== AI MESSAGES =====================

  Future<List<AiMessage>> getAiMessages(String userId) async {
    final db = await _db;
    final rows = await db.query(
      'ai_messages',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at ASC',
    );
    return rows.map(AiMessage.fromMap).toList();
  }

  Future<void> saveAiMessage(AiMessage msg) async {
    final db = await _db;
    await db.insert('ai_messages', msg.toMap());
  }

  Future<void> clearAiMessages(String userId) async {
    final db = await _db;
    await db.delete('ai_messages', where: 'user_id = ?', whereArgs: [userId]);
  }

  // ===================== DASHBOARD & ACHIEVEMENTS =====================

  Future<Map<String, int>> _computeUserMetrics(String userId) async {
    final db = await _db;
    final now = DateTime.now();
    final todayPrefix = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final progressAgg = await db.rawQuery('''
      SELECT
        COALESCE(SUM(time_spent_seconds), 0) AS total_sec,
        COALESCE(SUM(CASE WHEN completed = 1 THEN 1 ELSE 0 END), 0) AS completed_cnt,
        COALESCE(SUM(CASE WHEN last_opened_at LIKE ? THEN time_spent_seconds ELSE 0 END), 0) AS today_sec
      FROM user_progress
      WHERE user_id = ?
    ''', ['$todayPrefix%', userId]);

    final focusAgg = await db.rawQuery('''
      SELECT
        COUNT(*) AS total_sessions,
        COALESCE(SUM(duration_minutes), 0) AS total_min,
        COALESCE(SUM(CASE WHEN completed_at LIKE ? THEN 1 ELSE 0 END), 0) AS today_sessions,
        COALESCE(SUM(CASE WHEN completed_at LIKE ? THEN duration_minutes ELSE 0 END), 0) AS today_min
      FROM focus_sessions
      WHERE user_id = ? AND completed = 1
    ''', ['$todayPrefix%', '$todayPrefix%', userId]);

    final quizAgg = await db.rawQuery('''
      SELECT
        COUNT(*) AS attempts,
        COALESCE(AVG(score_percent), 0) AS avg_score,
        COALESCE(MAX(score_percent), 0) AS best_score
      FROM quiz_attempts
      WHERE user_id = ?
    ''', [userId]);

    final reviewCount = Sqflite.firstIntValue(await db.rawQuery(
          'SELECT COUNT(*) FROM flashcard_reviews WHERE user_id = ?',
          [userId],
        )) ??
        0;

    final memoryCount = Sqflite.firstIntValue(await db.rawQuery(
          'SELECT COUNT(*) FROM memory_scores WHERE user_id = ?',
          [userId],
        )) ??
        0;

    final dueFlashcards = Sqflite.firstIntValue(await db.rawQuery('''
          SELECT COUNT(*) FROM flashcards f
          JOIN flashcard_decks d ON d.id = f.deck_id
          WHERE d.user_id = ? AND f.next_review_at <= ?
        ''', [userId, now.toIso8601String()])) ??
        0;

    final totalMaterials = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM learning_materials'),
        ) ??
        0;

    final pRow = progressAgg.first;
    final fRow = focusAgg.first;
    final qRow = quizAgg.first;

    final totalFocusMin = (fRow['total_min'] as num?)?.toInt() ?? 0;
    final todayFocusMin = (fRow['today_min'] as num?)?.toInt() ?? 0;
    final totalStudySec = (pRow['total_sec'] as num?)?.toInt() ?? 0;
    final todayStudySec = (pRow['today_sec'] as num?)?.toInt() ?? 0;

    return {
      'total_study_minutes': (totalStudySec / 60).round() + totalFocusMin,
      'today_study_minutes': (todayStudySec / 60).round() + todayFocusMin,
      'materials_completed': (pRow['completed_cnt'] as num?)?.toInt() ?? 0,
      'total_materials': totalMaterials,
      'focus_sessions': (fRow['total_sessions'] as num?)?.toInt() ?? 0,
      'today_focus_sessions': (fRow['today_sessions'] as num?)?.toInt() ?? 0,
      'focus_minutes': totalFocusMin,
      'quiz_attempts': (qRow['attempts'] as num?)?.toInt() ?? 0,
      'avg_quiz_score': (qRow['avg_score'] as num?)?.round() ?? 0,
      'best_quiz_score': (qRow['best_score'] as num?)?.toInt() ?? 0,
      'flashcard_reviews': reviewCount,
      'memory_games': memoryCount,
      'due_flashcards': dueFlashcards,
    };
  }

  Future<void> _syncAchievements(String userId) async {
    final db = await _db;
    final metrics = await _computeUserMetrics(userId);
    final rules = await db.query('achievements');
    final now = DateTime.now().toIso8601String();
    for (final rule in rules) {
      final metric = rule['metric'] as String;
      final threshold = rule['threshold'] as int;
      final current = metrics[metric] ?? 0;
      if (current >= threshold) {
        await db.insert(
          'user_achievements',
          {
            'user_id': userId,
            'achievement_code': rule['code'] as String,
            'unlocked_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }
  }

  Future<DashboardStats> getDashboardStats(String userId) async {
    final db = await _db;
    final metrics = await _computeUserMetrics(userId);
    final history = await getLearningHistory(userId);
    final lastOpened = history.isEmpty ? null : history.first;

    final weekdayIndex = DateTime.now().weekday - 1; // 0 = Senin
    final todayName = EduraConstants.daysOfWeek[weekdayIndex.clamp(0, 6)];
    final scheduleRows = await db.query(
      'study_schedules',
      where: 'user_id = ? AND day_of_week = ?',
      whereArgs: [userId, todayName],
      orderBy: 'start_time ASC',
    );
    final todaySchedules = scheduleRows.map(StudySchedule.fromMap).toList();

    final ruleRows = await db.query('achievements');
    final unlockedRows = await db.query(
      'user_achievements',
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    final unlockedCodes = unlockedRows.map((r) => r['achievement_code'] as String).toSet();

    final achievements = ruleRows.map((r) {
      final code = r['code'] as String;
      final metric = r['metric'] as String;
      final threshold = r['threshold'] as int;
      final current = metrics[metric] ?? 0;
      return AchievementStatus(
        code: code,
        title: r['title'] as String,
        description: r['description'] as String,
        metric: metric,
        threshold: threshold,
        currentValue: current,
        unlocked: unlockedCodes.contains(code) || current >= threshold,
      );
    }).toList();

    return DashboardStats(
      totalStudyMinutes: metrics['total_study_minutes'] ?? 0,
      todayStudyMinutes: metrics['today_study_minutes'] ?? 0,
      materialsCompleted: metrics['materials_completed'] ?? 0,
      totalMaterials: metrics['total_materials'] ?? 0,
      todayFocusSessions: metrics['today_focus_sessions'] ?? 0,
      totalFocusSessions: metrics['focus_sessions'] ?? 0,
      totalFocusMinutes: metrics['focus_minutes'] ?? 0,
      quizAttemptsCount: metrics['quiz_attempts'] ?? 0,
      averageQuizScore: metrics['avg_quiz_score'] ?? 0,
      bestQuizScore: metrics['best_quiz_score'] ?? 0,
      flashcardReviewsCount: metrics['flashcard_reviews'] ?? 0,
      memoryGamesCount: metrics['memory_games'] ?? 0,
      dueFlashcardsCount: metrics['due_flashcards'] ?? 0,
      lastOpened: lastOpened,
      todaySchedules: todaySchedules,
      achievements: achievements,
    );
  }
}
