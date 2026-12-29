// Typed data models mapped directly to EDURA SQLite tables.

class AppUser {
  final String id;
  final String email;
  final String passwordHash;
  final String passwordSalt;
  final String recoveryHash;
  final String recoverySalt;
  final String role; // 'admin' or 'user'
  final String createdAt;

  const AppUser({
    required this.id,
    required this.email,
    required this.passwordHash,
    required this.passwordSalt,
    required this.recoveryHash,
    required this.recoverySalt,
    required this.role,
    required this.createdAt,
  });

  bool get isAdmin => role == 'admin';

  factory AppUser.fromMap(Map<String, dynamic> map) => AppUser(
        id: map['id'] as String,
        email: map['email'] as String,
        passwordHash: map['password_hash'] as String,
        passwordSalt: map['password_salt'] as String,
        recoveryHash: map['recovery_hash'] as String,
        recoverySalt: map['recovery_salt'] as String,
        role: map['role'] as String,
        createdAt: map['created_at'] as String,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'email': email,
        'password_hash': passwordHash,
        'password_salt': passwordSalt,
        'recovery_hash': recoveryHash,
        'recovery_salt': recoverySalt,
        'role': role,
        'created_at': createdAt,
      };
}

class UserProfile {
  final String userId;
  final String fullName;
  final String? photoUrl;
  final String educationLevel;
  final String interests; // comma-separated subject names
  final int dailyStudyGoalMinutes;
  final int dailyFocusGoalSessions;
  final String updatedAt;

  const UserProfile({
    required this.userId,
    required this.fullName,
    this.photoUrl,
    required this.educationLevel,
    this.interests = '',
    this.dailyStudyGoalMinutes = 60,
    this.dailyFocusGoalSessions = 4,
    required this.updatedAt,
  });

  List<String> get interestList => interests
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  UserProfile copyWithName(String newName) => UserProfile(
        userId: userId,
        fullName: newName,
        photoUrl: photoUrl,
        educationLevel: educationLevel,
        interests: interests,
        dailyStudyGoalMinutes: dailyStudyGoalMinutes,
        dailyFocusGoalSessions: dailyFocusGoalSessions,
        updatedAt: DateTime.now().toIso8601String(),
      );

  factory UserProfile.fromMap(Map<String, dynamic> map) => UserProfile(
        userId: map['user_id'] as String,
        fullName: map['full_name'] as String,
        photoUrl: map['photo_url'] as String?,
        educationLevel: map['education_level'] as String,
        interests: (map['interests'] as String?) ?? '',
        dailyStudyGoalMinutes: (map['daily_study_goal_minutes'] as int?) ?? 60,
        dailyFocusGoalSessions: (map['daily_focus_goal_sessions'] as int?) ?? 4,
        updatedAt: map['updated_at'] as String,
      );

  Map<String, dynamic> toMap() => {
        'user_id': userId,
        'full_name': fullName,
        'photo_url': photoUrl,
        'education_level': educationLevel,
        'interests': interests,
        'daily_study_goal_minutes': dailyStudyGoalMinutes,
        'daily_focus_goal_sessions': dailyFocusGoalSessions,
        'updated_at': updatedAt,
      };
}

class UserWithProfile {
  final AppUser user;
  final UserProfile profile;

  const UserWithProfile({required this.user, required this.profile});
}

class Subject {
  final String id;
  final String name;
  final String category;
  final String description;
  final String createdAt;

  const Subject({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.createdAt,
  });

  factory Subject.fromMap(Map<String, dynamic> map) => Subject(
        id: map['id'] as String,
        name: map['name'] as String,
        category: map['category'] as String,
        description: (map['description'] as String?) ?? '',
        createdAt: map['created_at'] as String,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'category': category,
        'description': description,
        'created_at': createdAt,
      };
}

class LearningMaterial {
  final String id;
  final String subjectId;
  final String educationLevel;
  final String title;
  final String description;
  final String difficulty;
  final String content;
  final String summary;
  final String? illustrationUrl;
  final String? videoUrl;
  final String? practiceQuestion;
  final String? practiceExplanation;
  final int estimatedMinutes;
  final String? createdBy;
  final String updatedAt;

  const LearningMaterial({
    required this.id,
    required this.subjectId,
    required this.educationLevel,
    required this.title,
    required this.description,
    required this.difficulty,
    required this.content,
    required this.summary,
    this.illustrationUrl,
    this.videoUrl,
    this.practiceQuestion,
    this.practiceExplanation,
    this.estimatedMinutes = 15,
    this.createdBy,
    required this.updatedAt,
  });

  factory LearningMaterial.fromMap(Map<String, dynamic> map) => LearningMaterial(
        id: map['id'] as String,
        subjectId: map['subject_id'] as String,
        educationLevel: map['education_level'] as String,
        title: map['title'] as String,
        description: (map['description'] as String?) ?? '',
        difficulty: map['difficulty'] as String,
        content: (map['content'] as String?) ?? '',
        summary: (map['summary'] as String?) ?? '',
        illustrationUrl: map['illustration_url'] as String?,
        videoUrl: map['video_url'] as String?,
        practiceQuestion: map['practice_question'] as String?,
        practiceExplanation: map['practice_explanation'] as String?,
        estimatedMinutes: (map['estimated_minutes'] as int?) ?? 15,
        createdBy: map['created_by'] as String?,
        updatedAt: map['updated_at'] as String,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'subject_id': subjectId,
        'education_level': educationLevel,
        'title': title,
        'description': description,
        'difficulty': difficulty,
        'content': content,
        'summary': summary,
        'illustration_url': illustrationUrl,
        'video_url': videoUrl,
        'practice_question': practiceQuestion,
        'practice_explanation': practiceExplanation,
        'estimated_minutes': estimatedMinutes,
        'created_by': createdBy,
        'updated_at': updatedAt,
      };
}

class Lesson {
  final String id;
  final String materialId;
  final int orderIndex;
  final String title;
  final String body;
  final int durationMinutes;

  const Lesson({
    required this.id,
    required this.materialId,
    required this.orderIndex,
    required this.title,
    required this.body,
    this.durationMinutes = 10,
  });

  factory Lesson.fromMap(Map<String, dynamic> map) => Lesson(
        id: map['id'] as String,
        materialId: map['material_id'] as String,
        orderIndex: (map['order_index'] as int?) ?? 0,
        title: map['title'] as String,
        body: (map['body'] as String?) ?? '',
        durationMinutes: (map['duration_minutes'] as int?) ?? 10,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'material_id': materialId,
        'order_index': orderIndex,
        'title': title,
        'body': body,
        'duration_minutes': durationMinutes,
      };
}

class VideoLesson {
  final String id;
  final String subjectId;
  final String? materialId;
  final String educationLevel;
  final String title;
  final String description;
  final String videoUrl;
  final int durationSeconds;
  final String updatedAt;

  const VideoLesson({
    required this.id,
    required this.subjectId,
    this.materialId,
    required this.educationLevel,
    required this.title,
    required this.description,
    required this.videoUrl,
    this.durationSeconds = 0,
    required this.updatedAt,
  });

  factory VideoLesson.fromMap(Map<String, dynamic> map) => VideoLesson(
        id: map['id'] as String,
        subjectId: map['subject_id'] as String,
        materialId: map['material_id'] as String?,
        educationLevel: map['education_level'] as String,
        title: map['title'] as String,
        description: (map['description'] as String?) ?? '',
        videoUrl: map['video_url'] as String,
        durationSeconds: (map['duration_seconds'] as int?) ?? 0,
        updatedAt: map['updated_at'] as String,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'subject_id': subjectId,
        'material_id': materialId,
        'education_level': educationLevel,
        'title': title,
        'description': description,
        'video_url': videoUrl,
        'duration_seconds': durationSeconds,
        'updated_at': updatedAt,
      };
}

class Quiz {
  final String id;
  final String subjectId;
  final String? materialId;
  final String educationLevel;
  final String title;
  final String description;
  final String difficulty;
  final int? timeLimitMinutes; // optional
  final String updatedAt;

  const Quiz({
    required this.id,
    required this.subjectId,
    this.materialId,
    required this.educationLevel,
    required this.title,
    required this.description,
    required this.difficulty,
    this.timeLimitMinutes,
    required this.updatedAt,
  });

  factory Quiz.fromMap(Map<String, dynamic> map) => Quiz(
        id: map['id'] as String,
        subjectId: map['subject_id'] as String,
        materialId: map['material_id'] as String?,
        educationLevel: map['education_level'] as String,
        title: map['title'] as String,
        description: (map['description'] as String?) ?? '',
        difficulty: map['difficulty'] as String,
        timeLimitMinutes: map['time_limit_minutes'] as int?,
        updatedAt: map['updated_at'] as String,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'subject_id': subjectId,
        'material_id': materialId,
        'education_level': educationLevel,
        'title': title,
        'description': description,
        'difficulty': difficulty,
        'time_limit_minutes': timeLimitMinutes,
        'updated_at': updatedAt,
      };
}

class QuizQuestion {
  final String id;
  final String quizId;
  final String type; // 'multiple_choice' or 'true_false'
  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final int orderIndex;

  const QuizQuestion({
    required this.id,
    required this.quizId,
    required this.type,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    this.orderIndex = 0,
  });

  factory QuizQuestion.fromMap(Map<String, dynamic> map) => QuizQuestion(
        id: map['id'] as String,
        quizId: map['quiz_id'] as String,
        type: map['type'] as String,
        prompt: map['prompt'] as String,
        options: (map['options_json'] as String)
            .split('||')
            .where((s) => s.isNotEmpty)
            .toList(),
        correctIndex: map['correct_index'] as int,
        explanation: (map['explanation'] as String?) ?? '',
        orderIndex: (map['order_index'] as int?) ?? 0,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'quiz_id': quizId,
        'type': type,
        'prompt': prompt,
        'options_json': options.join('||'),
        'correct_index': correctIndex,
        'explanation': explanation,
        'order_index': orderIndex,
      };
}

class QuizAttempt {
  final String id;
  final String userId;
  final String quizId;
  final String quizTitle;
  final int scorePercent;
  final int correctCount;
  final int totalQuestions;
  final int durationSeconds;
  final String wrongQuestionIds; // comma-separated
  final String completedAt;

  const QuizAttempt({
    required this.id,
    required this.userId,
    required this.quizId,
    required this.quizTitle,
    required this.scorePercent,
    required this.correctCount,
    required this.totalQuestions,
    required this.durationSeconds,
    this.wrongQuestionIds = '',
    required this.completedAt,
  });

  factory QuizAttempt.fromMap(Map<String, dynamic> map) => QuizAttempt(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        quizId: map['quiz_id'] as String,
        quizTitle: (map['quiz_title'] as String?) ?? 'Kuis',
        scorePercent: map['score_percent'] as int,
        correctCount: map['correct_count'] as int,
        totalQuestions: map['total_questions'] as int,
        durationSeconds: (map['duration_seconds'] as int?) ?? 0,
        wrongQuestionIds: (map['wrong_question_ids'] as String?) ?? '',
        completedAt: map['completed_at'] as String,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'quiz_id': quizId,
        'score_percent': scorePercent,
        'correct_count': correctCount,
        'total_questions': totalQuestions,
        'duration_seconds': durationSeconds,
        'wrong_question_ids': wrongQuestionIds,
        'completed_at': completedAt,
      };
}

class FlashcardDeck {
  final String id;
  final String userId;
  final String? subjectId;
  final String title;
  final String category;
  final String createdAt;
  final int cardCount;
  final int dueCount;
  final int masteredCount;

  const FlashcardDeck({
    required this.id,
    required this.userId,
    this.subjectId,
    required this.title,
    required this.category,
    required this.createdAt,
    this.cardCount = 0,
    this.dueCount = 0,
    this.masteredCount = 0,
  });

  factory FlashcardDeck.fromMap(Map<String, dynamic> map) => FlashcardDeck(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        subjectId: map['subject_id'] as String?,
        title: map['title'] as String,
        category: (map['category'] as String?) ?? 'Umum',
        createdAt: map['created_at'] as String,
        cardCount: (map['card_count'] as int?) ?? 0,
        dueCount: (map['due_count'] as int?) ?? 0,
        masteredCount: (map['mastered_count'] as int?) ?? 0,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'subject_id': subjectId,
        'title': title,
        'category': category,
        'created_at': createdAt,
      };
}

class Flashcard {
  final String id;
  final String deckId;
  final String question;
  final String answer;
  final String status; // 'new', 'learning', 'mastered'
  final int repetitions;
  final int intervalDays;
  final double easeFactor;
  final String nextReviewAt;

  const Flashcard({
    required this.id,
    required this.deckId,
    required this.question,
    required this.answer,
    this.status = 'new',
    this.repetitions = 0,
    this.intervalDays = 0,
    this.easeFactor = 2.5,
    required this.nextReviewAt,
  });

  factory Flashcard.fromMap(Map<String, dynamic> map) => Flashcard(
        id: map['id'] as String,
        deckId: map['deck_id'] as String,
        question: map['question'] as String,
        answer: map['answer'] as String,
        status: (map['status'] as String?) ?? 'new',
        repetitions: (map['repetitions'] as int?) ?? 0,
        intervalDays: (map['interval_days'] as int?) ?? 0,
        easeFactor: (map['ease_factor'] as num?)?.toDouble() ?? 2.5,
        nextReviewAt: map['next_review_at'] as String,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'deck_id': deckId,
        'question': question,
        'answer': answer,
        'status': status,
        'repetitions': repetitions,
        'interval_days': intervalDays,
        'ease_factor': easeFactor,
        'next_review_at': nextReviewAt,
      };
}

class FocusSession {
  final String id;
  final String userId;
  final int durationMinutes;
  final int breakMinutes;
  final String ambientSound;
  final int completed; // 1 = completed, 0 = stopped early
  final String startedAt;
  final String completedAt;

  const FocusSession({
    required this.id,
    required this.userId,
    required this.durationMinutes,
    required this.breakMinutes,
    this.ambientSound = 'none',
    this.completed = 1,
    required this.startedAt,
    required this.completedAt,
  });

  factory FocusSession.fromMap(Map<String, dynamic> map) => FocusSession(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        durationMinutes: map['duration_minutes'] as int,
        breakMinutes: map['break_minutes'] as int,
        ambientSound: (map['ambient_sound'] as String?) ?? 'none',
        completed: (map['completed'] as int?) ?? 1,
        startedAt: map['started_at'] as String,
        completedAt: map['completed_at'] as String,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'duration_minutes': durationMinutes,
        'break_minutes': breakMinutes,
        'ambient_sound': ambientSound,
        'completed': completed,
        'started_at': startedAt,
        'completed_at': completedAt,
      };
}

class StudyNote {
  final String id;
  final String userId;
  final String? subjectId;
  final String folder;
  final String title;
  final String content;
  final String updatedAt;

  const StudyNote({
    required this.id,
    required this.userId,
    this.subjectId,
    required this.folder,
    required this.title,
    required this.content,
    required this.updatedAt,
  });

  factory StudyNote.fromMap(Map<String, dynamic> map) => StudyNote(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        subjectId: map['subject_id'] as String?,
        folder: (map['folder'] as String?) ?? 'Umum',
        title: map['title'] as String,
        content: (map['content'] as String?) ?? '',
        updatedAt: map['updated_at'] as String,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'subject_id': subjectId,
        'folder': folder,
        'title': title,
        'content': content,
        'updated_at': updatedAt,
      };
}

class StudyTask {
  final String id;
  final String userId;
  final String title;
  final String category;
  final String? dueDate;
  final bool isDone;
  final String createdAt;

  const StudyTask({
    required this.id,
    required this.userId,
    required this.title,
    this.category = 'Umum',
    this.dueDate,
    this.isDone = false,
    required this.createdAt,
  });

  factory StudyTask.fromMap(Map<String, dynamic> map) => StudyTask(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        title: map['title'] as String,
        category: (map['category'] as String?) ?? 'Umum',
        dueDate: map['due_date'] as String?,
        isDone: (map['is_done'] as int?) == 1,
        createdAt: map['created_at'] as String,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'title': title,
        'category': category,
        'due_date': dueDate,
        'is_done': isDone ? 1 : 0,
        'created_at': createdAt,
      };
}

class StudySchedule {
  final String id;
  final String userId;
  final String subjectName;
  final String dayOfWeek;
  final String startTime; // HH:mm
  final int durationMinutes;
  final String note;
  final bool reminderEnabled;

  const StudySchedule({
    required this.id,
    required this.userId,
    required this.subjectName,
    required this.dayOfWeek,
    required this.startTime,
    required this.durationMinutes,
    this.note = '',
    this.reminderEnabled = true,
  });

  factory StudySchedule.fromMap(Map<String, dynamic> map) => StudySchedule(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        subjectName: map['subject_name'] as String,
        dayOfWeek: map['day_of_week'] as String,
        startTime: map['start_time'] as String,
        durationMinutes: (map['duration_minutes'] as int?) ?? 45,
        note: (map['note'] as String?) ?? '',
        reminderEnabled: (map['reminder_enabled'] as int?) == 1,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'subject_name': subjectName,
        'day_of_week': dayOfWeek,
        'start_time': startTime,
        'duration_minutes': durationMinutes,
        'note': note,
        'reminder_enabled': reminderEnabled ? 1 : 0,
      };
}

class Bookmark {
  final String id;
  final String userId;
  final String itemType; // 'material' or 'video'
  final String itemId;
  final String title;
  final String createdAt;

  const Bookmark({
    required this.id,
    required this.userId,
    required this.itemType,
    required this.itemId,
    required this.title,
    required this.createdAt,
  });

  factory Bookmark.fromMap(Map<String, dynamic> map) => Bookmark(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        itemType: map['item_type'] as String,
        itemId: map['item_id'] as String,
        title: map['title'] as String,
        createdAt: map['created_at'] as String,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'item_type': itemType,
        'item_id': itemId,
        'title': title,
        'created_at': createdAt,
      };
}

class AchievementStatus {
  final String code;
  final String title;
  final String description;
  final String metric;
  final int threshold;
  final int currentValue;
  final bool unlocked;

  const AchievementStatus({
    required this.code,
    required this.title,
    required this.description,
    required this.metric,
    required this.threshold,
    required this.currentValue,
    required this.unlocked,
  });
}

class UserProgressRecord {
  final String id;
  final String userId;
  final String materialId;
  final String materialTitle;
  final String educationLevel;
  final int progressPercent;
  final int timeSpentSeconds;
  final bool completed;
  final String lastOpenedAt;

  const UserProgressRecord({
    required this.id,
    required this.userId,
    required this.materialId,
    required this.materialTitle,
    required this.educationLevel,
    required this.progressPercent,
    required this.timeSpentSeconds,
    required this.completed,
    required this.lastOpenedAt,
  });

  factory UserProgressRecord.fromMap(Map<String, dynamic> map) => UserProgressRecord(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        materialId: map['material_id'] as String,
        materialTitle: (map['material_title'] as String?) ?? 'Materi',
        educationLevel: (map['education_level'] as String?) ?? '',
        progressPercent: (map['progress_percent'] as int?) ?? 0,
        timeSpentSeconds: (map['time_spent_seconds'] as int?) ?? 0,
        completed: (map['completed'] as int?) == 1,
        lastOpenedAt: map['last_opened_at'] as String,
      );
}

class MemoryScore {
  final String id;
  final String userId;
  final String gameType; // 'pairs', 'sequence', 'concentration'
  final int difficultyLevel;
  final int score;
  final int durationSeconds;
  final String playedAt;

  const MemoryScore({
    required this.id,
    required this.userId,
    required this.gameType,
    required this.difficultyLevel,
    required this.score,
    required this.durationSeconds,
    required this.playedAt,
  });

  factory MemoryScore.fromMap(Map<String, dynamic> map) => MemoryScore(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        gameType: map['game_type'] as String,
        difficultyLevel: map['difficulty_level'] as int,
        score: map['score'] as int,
        durationSeconds: map['duration_seconds'] as int,
        playedAt: map['played_at'] as String,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'game_type': gameType,
        'difficulty_level': difficultyLevel,
        'score': score,
        'duration_seconds': durationSeconds,
        'played_at': playedAt,
      };
}

class SavedSpotifyPlaylist {
  final String id;
  final String userId;
  final String title;
  final String spotifyUrl;
  final String category; // 'Fokus' or 'Favorit'
  final String createdAt;

  const SavedSpotifyPlaylist({
    required this.id,
    required this.userId,
    required this.title,
    required this.spotifyUrl,
    required this.category,
    required this.createdAt,
  });

  factory SavedSpotifyPlaylist.fromMap(Map<String, dynamic> map) =>
      SavedSpotifyPlaylist(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        title: map['title'] as String,
        spotifyUrl: map['spotify_url'] as String,
        category: (map['category'] as String?) ?? 'Favorit',
        createdAt: map['created_at'] as String,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'title': title,
        'spotify_url': spotifyUrl,
        'category': category,
        'created_at': createdAt,
      };
}

class AiMessage {
  final String id;
  final String userId;
  final String role; // 'user' or 'assistant'
  final String content;
  final String createdAt;

  const AiMessage({
    required this.id,
    required this.userId,
    required this.role,
    required this.content,
    required this.createdAt,
  });

  factory AiMessage.fromMap(Map<String, dynamic> map) => AiMessage(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        role: map['role'] as String,
        content: map['content'] as String,
        createdAt: map['created_at'] as String,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'role': role,
        'content': content,
        'created_at': createdAt,
      };
}

class DashboardStats {
  final int totalStudyMinutes;
  final int todayStudyMinutes;
  final int materialsCompleted;
  final int totalMaterials;
  final int todayFocusSessions;
  final int totalFocusSessions;
  final int totalFocusMinutes;
  final int quizAttemptsCount;
  final int averageQuizScore;
  final int bestQuizScore;
  final int flashcardReviewsCount;
  final int memoryGamesCount;
  final int dueFlashcardsCount;
  final UserProgressRecord? lastOpened;
  final List<StudySchedule> todaySchedules;
  final List<AchievementStatus> achievements;

  const DashboardStats({
    required this.totalStudyMinutes,
    required this.todayStudyMinutes,
    required this.materialsCompleted,
    required this.totalMaterials,
    required this.todayFocusSessions,
    required this.totalFocusSessions,
    required this.totalFocusMinutes,
    required this.quizAttemptsCount,
    required this.averageQuizScore,
    required this.bestQuizScore,
    required this.flashcardReviewsCount,
    required this.memoryGamesCount,
    required this.dueFlashcardsCount,
    required this.lastOpened,
    required this.todaySchedules,
    required this.achievements,
  });
}

class AdminOverviewStats {
  final int totalUsers;
  final int totalAdminUsers;
  final int totalSubjects;
  final int totalMaterials;
  final int totalVideos;
  final int totalQuizzes;
  final int totalQuizAttempts;
  final int totalFocusSessions;

  const AdminOverviewStats({
    required this.totalUsers,
    required this.totalAdminUsers,
    required this.totalSubjects,
    required this.totalMaterials,
    required this.totalVideos,
    required this.totalQuizzes,
    required this.totalQuizAttempts,
    required this.totalFocusSessions,
  });
}
