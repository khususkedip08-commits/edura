import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:edura/core/security.dart';
import 'package:edura/data/database_helper.dart';
import 'package:edura/data/models.dart';
import 'package:edura/data/repositories.dart';
import 'package:edura/main.dart';
import 'package:edura/state/app_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  sqfliteFfiInit();

  group('EduraSecurity', () {
    test('hashes and verifies password with random salt', () {
      final salt = EduraSecurity.generateSalt();
      final hash = EduraSecurity.hashSecret('rahasia123', salt);
      expect(EduraSecurity.verifySecret('rahasia123', salt, hash), isTrue);
      expect(EduraSecurity.verifySecret('salah', salt, hash), isFalse);
    });

    test('generates PKCE S256 challenge', () {
      final v = EduraSecurity.generateCodeVerifier();
      final c = EduraSecurity.codeChallengeS256(v);
      expect(v.length, greaterThanOrEqualTo(43));
      expect(c, isNotEmpty);
      expect(c.contains('='), isFalse);
    });
  });

  group('EduraRepository (Real SQLite)', () {
    late Database db;
    late EduraRepository repo;

    setUp(() async {
      db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onConfigure: (d) async => d.execute('PRAGMA foreign_keys = ON'),
          onCreate: (d, _) async {
            await EduraDatabase.createSchema(d);
            await EduraDatabase.seedReferenceCatalog(d);
          },
        ),
      );
      EduraDatabase.instance.setTestDatabase(db);
      repo = EduraRepository();
    });

    tearDown(() async {
      await db.close();
    });

    test('first user is admin, second user is regular and blocked from admin ops', () async {
      final first = await repo.register(
        fullName: 'Admin Utama',
        email: 'admin@edura.id',
        password: 'password123',
        educationLevel: 'Perguruan Tinggi',
      );
      expect(first.account.user.isAdmin, isTrue);

      final second = await repo.register(
        fullName: 'Budi Pelajar',
        email: 'budi@edura.id',
        password: 'password123',
        educationLevel: 'SMA',
      );
      expect(second.account.user.isAdmin, isFalse);

      // Regular user cannot call admin methods
      await expectLater(
        () => repo.getAdminStats(second.account.user.id),
        throwsA(isA<EduraPermissionException>()),
      );

      // Password recovery works with valid recovery code
      await repo.resetPasswordWithRecoveryCode(
        email: 'budi@edura.id',
        recoveryCode: second.recoveryCode,
        newPassword: 'passwordBaru456',
      );
      final loggedIn = await repo.login(
        email: 'budi@edura.id',
        password: 'passwordBaru456',
      );
      expect(loggedIn.user.id, second.account.user.id);

      // Admin creates material & student completes it
      final subjects = await repo.getSubjects();
      expect(subjects.length, 15);
      await repo.upsertMaterial(
        actorUserId: first.account.user.id,
        material: LearningMaterial(
          id: 'mat_test_1',
          subjectId: subjects.first.id,
          educationLevel: 'SMA',
          title: 'Aljabar Dasar',
          description: 'Pengantar persamaan linear',
          difficulty: 'Dasar',
          content: 'Persamaan linear memiliki variabel berpangkat satu.',
          summary: 'ax + b = c',
          updatedAt: DateTime.now().toIso8601String(),
        ),
      );

      await repo.upsertMaterialProgress(
        userId: second.account.user.id,
        materialId: 'mat_test_1',
        progressPercent: 100,
        addSeconds: 600,
        completed: true,
      );

      final stats = await repo.getDashboardStats(second.account.user.id);
      expect(stats.materialsCompleted, 1);
      expect(stats.totalStudyMinutes, 10);
      expect(
        stats.achievements.firstWhere((a) => a.code == 'first_material').unlocked,
        isTrue,
      );

      // SM-2 flashcard review updates interval and status
      final deck = FlashcardDeck(
        id: 'dck_1',
        userId: second.account.user.id,
        subjectId: subjects.first.id,
        title: 'Rumus Matematika',
        category: 'Konsep',
        createdAt: DateTime.now().toIso8601String(),
      );
      await repo.createFlashcardDeck(deck);
      final card = Flashcard(
        id: 'flc_1',
        deckId: deck.id,
        question: '2x = 10, x = ?',
        answer: '5',
        nextReviewAt: DateTime.now().toIso8601String(),
      );
      await repo.upsertFlashcard(card);
      final reviewed = await repo.reviewFlashcard(
        userId: second.account.user.id,
        card: card,
        rating: 5,
      );
      expect(reviewed.status, 'mastered');
      expect(reviewed.intervalDays, 1);
    });
  });

  testWidgets('EduraApp renders auth screen with EDURA branding', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    late Database db;
    late AppController controller;
    await tester.runAsync(() async {
      db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onConfigure: (d) async => d.execute('PRAGMA foreign_keys = ON'),
          onCreate: (d, _) async {
            await EduraDatabase.createSchema(d);
            await EduraDatabase.seedReferenceCatalog(d);
          },
        ),
      );
      EduraDatabase.instance.setTestDatabase(db);
      controller = AppController();
      await controller.initialize();
    });

    await tester.pumpWidget(EduraApp(controller: controller));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();

    expect(find.text('EDURA'), findsOneWidget);
    expect(find.text('Belajar Tanpa Batas.'), findsOneWidget);
    await tester.runAsync(() => db.close());
  });
}
