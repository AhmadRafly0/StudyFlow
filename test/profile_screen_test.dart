import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/features/stats/models/stats_summary.dart';
import 'package:studyflow/features/stats/providers/stats_provider.dart';
import 'package:studyflow/features/stats/screens/profile_screen.dart';
import 'package:studyflow/models/session_model.dart';
import 'package:studyflow/models/task_model.dart';
import 'package:studyflow/services/auth_service.dart';

/// Data profil yang dikembalikan `profileLoader` tiruan.
final UserProfileData _remoteProfile = UserProfileData(
  name: 'Faziz',
  email: 'faziz@example.com',
  joinedAt: DateTime(2026, 5, 12),
);

/// User Firebase Auth tiruan.
///
/// Layar Profil hanya membaca [uid], [displayName], dan [email]; anggota lain
/// tidak pernah disentuh sehingga cukup ditangani `noSuchMethod`.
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

/// [AuthService] tiruan tanpa Firebase.
class _FakeAuthService implements AuthService {
  _FakeAuthService({this.currentUser});

  @override
  final User? currentUser;

  /// Bernilai `true` setelah [signOut] dipanggil.
  bool signOutCalled = false;

  /// Bila diisi, [signOut] menunggu completer ini agar indikator loading dapat
  /// diperiksa sebelum logout selesai.
  Completer<void>? signOutGate;

  @override
  Future<void> signOut() {
    signOutCalled = true;
    final gate = signOutGate;
    if (gate != null) return gate.future;
    return Future<void>.value();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Sumber data statistik tiruan agar kartu metrik profil bisa diuji tanpa
/// Firebase.
class _FakeStatsDataSource implements StatsDataSource {
  final List<StreamController<List<SessionModel>>> sessionControllers =
      <StreamController<List<SessionModel>>>[];
  final List<StreamController<List<TaskModel>>> taskControllers =
      <StreamController<List<TaskModel>>>[];

  @override
  Stream<List<SessionModel>> watchSessions() {
    final controller = StreamController<List<SessionModel>>.broadcast();
    sessionControllers.add(controller);
    return controller.stream;
  }

  @override
  Stream<List<TaskModel>> watchTasks() {
    final controller = StreamController<List<TaskModel>>.broadcast();
    taskControllers.add(controller);
    return controller.stream;
  }

  Future<void> dispose() async {
    for (final controller in sessionControllers) {
      await controller.close();
    }
    for (final controller in taskControllers) {
      await controller.close();
    }
  }
}

/// Sumber data statistik kosong agar layar profil tidak menyentuh Firebase.
class _EmptyStatsDataSource implements StatsDataSource {
  const _EmptyStatsDataSource();

  @override
  Stream<List<SessionModel>> watchSessions() =>
      Stream<List<SessionModel>>.value(const <SessionModel>[]);

  @override
  Stream<List<TaskModel>> watchTasks() =>
      Stream<List<TaskModel>>.value(const <TaskModel>[]);
}

/// Memasang halaman pertama lalu mendorong [ProfileScreen] sebagai route baru.
///
/// Cara ini memungkinkan verifikasi bahwa logout kembali ke halaman pertama
/// (`popUntil` pertama).
Future<void> _pushProfile(
  WidgetTester tester, {
  required _FakeAuthService auth,
  required ProfileLoader profileLoader,
  StatsProvider? statsProvider,
}) async {
  final stats =
      statsProvider ?? StatsProvider(dataSource: const _EmptyStatsDataSource());
  addTearDown(stats.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('Beranda Uji')),
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () {
                Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => ProfileScreen(
                      authService: auth,
                      profileLoader: profileLoader,
                      statsProvider: stats,
                    ),
                  ),
                );
              },
              child: const Text('Buka Profil'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Buka Profil'));
  await tester.pumpAndSettle();
}

/// Membuka dialog konfirmasi logout dari tombol di halaman profil.
Future<void> _openLogoutDialog(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('profile-logout-button')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'menampilkan nama, email, avatar inisial, dan tanggal bergabung',
    (tester) async {
      final auth = _FakeAuthService(currentUser: _FakeUser(uid: 'uid-uji'));
      String? loaderUid;

      await _pushProfile(
        tester,
        auth: auth,
        profileLoader: (uid) async {
          loaderUid = uid;
          return _remoteProfile;
        },
      );

      // Loader hanya dipanggil bila Firebase Auth punya uid.
      expect(loaderUid, 'uid-uji');
      expect(find.text('Profil & Akun'), findsOneWidget);
      expect(find.byKey(const Key('profile-avatar')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('profile-avatar')),
          matching: find.text('F'),
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('profile-name'))).data,
        'Faziz',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('profile-email'))).data,
        'faziz@example.com',
      );
      expect(find.text('Bergabung sejak 12 Mei 2026'), findsOneWidget);
      // Baris informasi akun menampilkan tanggal yang sama.
      expect(find.text('12 Mei 2026'), findsOneWidget);
      expect(find.text('Informasi Akun'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('nilai dari Auth diprioritaskan di atas data loader', (
    tester,
  ) async {
    final auth = _FakeAuthService(
      currentUser: _FakeUser(
        uid: 'uid-uji',
        displayName: 'Budi',
        email: 'budi@example.com',
      ),
    );

    await _pushProfile(
      tester,
      auth: auth,
      profileLoader: (_) async => _remoteProfile,
    );

    expect(
      tester.widget<Text>(find.byKey(const Key('profile-name'))).data,
      'Budi',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('profile-email'))).data,
      'budi@example.com',
    );
    // Tanggal bergabung tetap diambil dari loader.
    expect(find.text('Bergabung sejak 12 Mei 2026'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tanpa user Auth memakai fallback Pengguna dan tanpa loader', (
    tester,
  ) async {
    final auth = _FakeAuthService();
    var loaderCalled = false;

    await _pushProfile(
      tester,
      auth: auth,
      profileLoader: (_) async {
        loaderCalled = true;
        return _remoteProfile;
      },
    );

    // Tanpa uid, loader tidak dipanggil: nama jatuh ke 'Pengguna'.
    expect(loaderCalled, isFalse);
    expect(
      tester.widget<Text>(find.byKey(const Key('profile-name'))).data,
      'Pengguna',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('profile-email'))).data,
      '',
    );
    expect(find.text('Bergabung sejak 12 Mei 2026'), findsNothing);
    // Baris Email menampilkan '-' bila kosong.
    expect(find.text('-'), findsOneWidget);
    expect(find.byKey(const Key('profile-logout-button')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('dialog logout muncul dengan pilihan Batal dan Logout', (
    tester,
  ) async {
    final auth = _FakeAuthService(currentUser: _FakeUser(uid: 'uid-uji'));

    await _pushProfile(
      tester,
      auth: auth,
      profileLoader: (_) async => _remoteProfile,
    );
    await _openLogoutDialog(tester);

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Keluar dari akun?'), findsOneWidget);
    expect(find.text('Batal'), findsOneWidget);
    expect(find.byKey(const Key('profile-logout-cancel')), findsOneWidget);
    expect(find.byKey(const Key('profile-logout-confirm')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Logout'),
      ),
      findsOneWidget,
    );
    expect(auth.signOutCalled, isFalse);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tombol Batal menutup dialog tanpa memanggil signOut', (
    tester,
  ) async {
    final auth = _FakeAuthService(currentUser: _FakeUser(uid: 'uid-uji'));

    await _pushProfile(
      tester,
      auth: auth,
      profileLoader: (_) async => _remoteProfile,
    );
    await _openLogoutDialog(tester);

    await tester.tap(find.byKey(const Key('profile-logout-cancel')));
    await tester.pumpAndSettle();

    expect(find.text('Keluar dari akun?'), findsNothing);
    expect(auth.signOutCalled, isFalse);
    // Tetap di halaman profil, bukan kembali ke halaman pertama.
    expect(find.text('Profil & Akun'), findsOneWidget);
    expect(find.text('Beranda Uji'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'konfirmasi logout memanggil signOut dan kembali ke halaman awal',
    (tester) async {
      final auth = _FakeAuthService(currentUser: _FakeUser(uid: 'uid-uji'));

      await _pushProfile(
        tester,
        auth: auth,
        profileLoader: (_) async => _remoteProfile,
      );
      await _openLogoutDialog(tester);

      await tester.tap(find.byKey(const Key('profile-logout-confirm')));
      await tester.pumpAndSettle();

      expect(auth.signOutCalled, isTrue);
      expect(find.text('Beranda Uji'), findsOneWidget);
      expect(find.text('Profil & Akun'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('indikator loading tampil selama signOut berjalan', (
    tester,
  ) async {
    final auth = _FakeAuthService(currentUser: _FakeUser(uid: 'uid-uji'));
    auth.signOutGate = Completer<void>();

    await _pushProfile(
      tester,
      auth: auth,
      profileLoader: (_) async => _remoteProfile,
    );
    await _openLogoutDialog(tester);

    await tester.tap(find.byKey(const Key('profile-logout-confirm')));
    // Jangan pumpAndSettle: spinner berputar terus selama signOut tertahan.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('profile-logout-loading')), findsOneWidget);
    expect(auth.signOutCalled, isTrue);
    // Layar profil belum ditutup sebelum signOut selesai.
    expect(find.text('Beranda Uji'), findsNothing);

    auth.signOutGate!.complete();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('profile-logout-loading')), findsNothing);
    expect(find.text('Beranda Uji'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'menampilkan metrik total jam belajar, tugas, sesi, dan minggu ini',
    (tester) async {
      final auth = _FakeAuthService(currentUser: _FakeUser(uid: 'uid-uji'));
      final fake = _FakeStatsDataSource();
      final stats = StatsProvider(
        dataSource: fake,
        nowProvider: () => DateTime(2026, 11, 29, 12),
      );

      await _pushProfile(
        tester,
        auth: auth,
        profileLoader: (_) async => _remoteProfile,
        statsProvider: stats,
      );

      fake.sessionControllers.last.add(<SessionModel>[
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
        SessionModel(
          id: 's3',
          date: DateTime(2026, 10, 1, 9),
          durationMinutes: 60,
        ),
      ]);
      fake.taskControllers.last.add(<TaskModel>[
        TaskModel(
          id: 't1',
          title: 'A',
          subject: 'X',
          deadline: DateTime(2026, 12, 1),
          isDone: true,
          createdAt: DateTime(2026, 11, 1),
        ),
        TaskModel(
          id: 't2',
          title: 'B',
          subject: 'X',
          deadline: DateTime(2026, 12, 2),
          isDone: true,
          createdAt: DateTime(2026, 11, 2),
        ),
        TaskModel(
          id: 't3',
          title: 'C',
          subject: 'X',
          deadline: DateTime(2026, 12, 3),
          isDone: false,
          createdAt: DateTime(2026, 11, 3),
        ),
      ]);
      await tester.pump();
      await tester.pump();

      // Total sepanjang waktu 115 menit -> "1 Jam"; 7 hari terakhir 55 menit.
      expect(
        find.descendant(
          of: find.byKey(const Key('profile-metric-total-hours')),
          matching: find.text('1 Jam'),
        ),
        findsOneWidget,
      );
      expect(find.text('Total Jam'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('profile-metric-tasks')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('profile-metric-sessions')),
          matching: find.text('3'),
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
      expect(find.text('Tugas Selesai'), findsOneWidget);
      expect(find.text('Sesi Belajar'), findsOneWidget);
      expect(find.text('Minggu Ini'), findsOneWidget);

      await fake.dispose();
      await tester.pumpWidget(const SizedBox());
    },
  );
}
