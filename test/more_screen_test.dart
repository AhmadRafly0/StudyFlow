import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:studyflow/core/constants/app_constants.dart';
import 'package:studyflow/features/auth/auth_gate.dart';
import 'package:studyflow/features/home/main_navigation.dart';
import 'package:studyflow/features/stats/providers/stats_provider.dart';
import 'package:studyflow/features/timer/providers/session_provider.dart';
import 'package:studyflow/models/session_model.dart';
import 'package:studyflow/models/task_model.dart';
import 'package:studyflow/services/auth_service.dart';

final DateTime _fixedNow = DateTime(2026, 11, 29, 12);

class _FakeUser implements User {
  _FakeUser({required this.uid, this.displayName, this.email});

  @override
  final String uid;

  @override
  final String? displayName;

  @override
  final String? email;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthService implements AuthService {
  _FakeAuthService({User? initialUser}) : _currentUser = initialUser {
    if (initialUser != null) {
      _authStateController.add(initialUser);
    }
  }

  final StreamController<User?> _authStateController =
      StreamController<User?>.broadcast();
  User? _currentUser;
  bool signOutCalled = false;

  @override
  User? get currentUser => _currentUser;

  @override
  Stream<User?> get authStateChanges => _authStateController.stream;

  void emitUser(User? user) {
    _currentUser = user;
    _authStateController.add(user);
  }

  @override
  Future<void> signOut() async {
    signOutCalled = true;
    emitUser(null);
  }

  Future<void> dispose() => _authStateController.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSessionProvider extends ChangeNotifier implements SessionProvider {
  @override
  List<SessionModel> get sessions => const <SessionModel>[];

  @override
  void startListening() {}

  @override
  Future<String?> recordCompletedFocus({
    required DateTime startedAt,
    required DateTime completedAt,
    required int durationMinutes,
    int? durationSeconds,
    String taskId = '',
    String title = AppConstants.defaultSessionTitle,
  }) async => null;

  @override
  Future<void> renameSession(String sessionId, String title) async {}

  @override
  Future<void> deleteSession(String sessionId) async {}

  @override
  void clear() {
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeStatsDataSource implements StatsDataSource {
  _FakeStatsDataSource({required this.sessions, required this.tasks});

  final List<SessionModel> sessions;
  final List<TaskModel> tasks;

  @override
  Stream<List<SessionModel>> watchSessions() =>
      Stream<List<SessionModel>>.value(sessions);

  @override
  Stream<List<TaskModel>> watchTasks() => Stream<List<TaskModel>>.value(tasks);
}

StatsProvider _createFakeStatsProvider() {
  final source = _FakeStatsDataSource(
    sessions: <SessionModel>[
      SessionModel(
        id: 's1',
        date: DateTime(2026, 11, 29, 9),
        durationMinutes: 25,
      ),
      SessionModel(
        id: 's2',
        date: DateTime(2026, 11, 28, 9),
        durationMinutes: 30,
      ),
    ],
    tasks: <TaskModel>[
      TaskModel(
        id: 't1',
        title: 'Tugas 1',
        subject: 'PKB',
        deadline: DateTime(2026, 11, 30),
        isDone: true,
        createdAt: DateTime(2026, 11, 1),
      ),
      TaskModel(
        id: 't2',
        title: 'Tugas 2',
        subject: 'PKB',
        deadline: DateTime(2026, 12, 1),
        isDone: true,
        createdAt: DateTime(2026, 11, 2),
      ),
      TaskModel(
        id: 't3',
        title: 'Tugas 3',
        subject: 'PKB',
        deadline: DateTime(2026, 12, 2),
        isDone: false,
        createdAt: DateTime(2026, 11, 3),
      ),
    ],
  );
  return StatsProvider(dataSource: source, nowProvider: () => _fixedNow);
}

Future<void> _pumpAppWithProviders(
  WidgetTester tester, {
  required Widget home,
  required _FakeAuthService auth,
  required _FakeSessionProvider sessionProvider,
  required StatsProvider statsProvider,
}) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SessionProvider>.value(value: sessionProvider),
        Provider<AuthService>.value(value: auth),
        ChangeNotifierProvider<StatsProvider>.value(value: statsProvider),
      ],
      child: MaterialApp(home: home),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets(
    'tab Lainnya membuka StatsScreen dan kembali ke MoreScreen tanpa dispose provider eksternal',
    (tester) async {
      final auth = _FakeAuthService(
        initialUser: _FakeUser(
          uid: 'uid-uji',
          displayName: 'Faziz',
          email: 'faziz@example.com',
        ),
      );
      final sessionProvider = _FakeSessionProvider();
      final statsProvider = _createFakeStatsProvider();
      addTearDown(() async {
        statsProvider.dispose();
        sessionProvider.dispose();
        await auth.dispose();
      });

      await _pumpAppWithProviders(
        tester,
        home: const MainNavigation(),
        auth: auth,
        sessionProvider: sessionProvider,
        statsProvider: statsProvider,
      );

      await tester.tap(find.text('Lainnya'));
      await tester.pump();

      expect(find.text('Catatan Belajar').hitTestable(), findsOneWidget);
      expect(find.text('Statistik').hitTestable(), findsOneWidget);
      expect(find.text('Profil').hitTestable(), findsOneWidget);

      await tester.tap(find.text('Statistik').hitTestable());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Layar Statistik sedang dikerjakan'), findsNothing);
      expect(find.byKey(const Key('stats-content')), findsOneWidget);
      expect(find.text('Total Jam Belajar Minggu Ini'), findsOneWidget);
      expect(find.text('55 mnt'), findsOneWidget);
      expect(find.text('67%'), findsOneWidget);
      expect(find.byKey(const Key('weekly-study-chart')), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Statistik').hitTestable(), findsOneWidget);
      expect(find.text('Profil').hitTestable(), findsOneWidget);
      expect(find.byKey(const Key('stats-content')), findsNothing);

      // Pastikan StatsProvider eksternal tetap sehat setelah layar ditutup.
      await tester.tap(find.text('Profil').hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Profil & Akun'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'tab Lainnya membuka ProfileScreen dengan data user dan metrik lalu kembali ke MoreScreen',
    (tester) async {
      final auth = _FakeAuthService(
        initialUser: _FakeUser(
          uid: 'uid-uji',
          displayName: 'Faziz',
          email: 'faziz@example.com',
        ),
      );
      final sessionProvider = _FakeSessionProvider();
      final statsProvider = _createFakeStatsProvider();
      addTearDown(() async {
        statsProvider.dispose();
        sessionProvider.dispose();
        await auth.dispose();
      });

      await _pumpAppWithProviders(
        tester,
        home: const MainNavigation(),
        auth: auth,
        sessionProvider: sessionProvider,
        statsProvider: statsProvider,
      );

      await tester.tap(find.text('Lainnya'));
      await tester.pump();

      await tester.tap(find.text('Profil').hitTestable());
      await tester.pumpAndSettle();

      expect(find.text('Layar Profil sedang dikerjakan'), findsNothing);
      expect(find.text('Profil & Akun'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('profile-name'))).data,
        'Faziz',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('profile-email'))).data,
        'faziz@example.com',
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('profile-metric-tasks')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('profile-metric-week')),
          matching: find.text('55 Mnt'),
        ),
        findsOneWidget,
      );

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Profil & Akun'), findsNothing);
      expect(find.text('Profil').hitTestable(), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'logout dari ProfileScreen lewat MoreScreen memanggil signOut dan mengembalikan AuthGate ke LoginScreen',
    (tester) async {
      final user = _FakeUser(
        uid: 'uid-uji',
        displayName: 'Faziz',
        email: 'faziz@example.com',
      );
      final auth = _FakeAuthService();
      final sessionProvider = _FakeSessionProvider();
      final statsProvider = _createFakeStatsProvider();
      addTearDown(() async {
        statsProvider.dispose();
        sessionProvider.dispose();
        await auth.dispose();
      });

      await _pumpAppWithProviders(
        tester,
        home: const AuthGate(),
        auth: auth,
        sessionProvider: sessionProvider,
        statsProvider: statsProvider,
      );

      auth.emitUser(user);
      await tester.pump();

      await tester.tap(find.text('Lainnya'));
      await tester.pump();

      await tester.tap(find.text('Profil').hitTestable());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('profile-logout-button')));
      await tester.pumpAndSettle();

      expect(find.text('Keluar dari akun?'), findsOneWidget);

      await tester.tap(find.byKey(const Key('profile-logout-confirm')));
      await tester.pumpAndSettle();

      expect(auth.signOutCalled, isTrue);
      expect(find.text('Profil & Akun'), findsNothing);
      expect(find.text('Masuk untuk melanjutkan'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'menu Catatan Belajar tetap membuka halaman placeholder tanpa regresi',
    (tester) async {
      final auth = _FakeAuthService();
      final sessionProvider = _FakeSessionProvider();
      final statsProvider = _createFakeStatsProvider();
      addTearDown(() async {
        statsProvider.dispose();
        sessionProvider.dispose();
        await auth.dispose();
      });

      await _pumpAppWithProviders(
        tester,
        home: const MainNavigation(),
        auth: auth,
        sessionProvider: sessionProvider,
        statsProvider: statsProvider,
      );

      await tester.tap(find.text('Lainnya'));
      await tester.pump();

      await tester.tap(find.text('Catatan Belajar').hitTestable());
      await tester.pumpAndSettle();

      expect(find.text('Layar Catatan sedang dikerjakan'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Catatan Belajar').hitTestable(), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );
}
