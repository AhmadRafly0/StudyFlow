import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/services/auth_service.dart';

class _FakeUser implements User {
  _FakeUser(this.uid);

  @override
  final String uid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFirebaseAuth implements FirebaseAuth {
  _FakeFirebaseAuth({this.currentUser});

  @override
  User? currentUser;

  Completer<void>? signOutGate;
  Object? nextSignOutError;
  int signOutCalls = 0;

  @override
  Future<void> signOut() async {
    signOutCalls++;
    final gate = signOutGate;
    if (gate != null) {
      await gate.future;
    }
    final error = nextSignOutError;
    if (error != null) {
      nextSignOutError = null;
      throw error;
    }
    currentUser = null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('AuthService.messageFromCode', () {
    test('kredensial salah dipetakan ke pesan yang sama', () {
      const expected = 'Email atau password salah.';
      expect(AuthService.messageFromCode('user-not-found'), expected);
      expect(AuthService.messageFromCode('wrong-password'), expected);
      expect(AuthService.messageFromCode('invalid-credential'), expected);
    });

    test('kode umum', () {
      expect(AuthService.messageFromCode('invalid-email'),
          'Format email tidak valid.');
      expect(AuthService.messageFromCode('user-disabled'),
          'Akun ini dinonaktifkan.');
      expect(AuthService.messageFromCode('email-already-in-use'),
          'Email sudah terdaftar. Silakan login.');
      expect(AuthService.messageFromCode('weak-password'),
          'Password terlalu lemah (minimal 6 karakter).');
      expect(AuthService.messageFromCode('network-request-failed'),
          'Tidak ada koneksi internet.');
      expect(AuthService.messageFromCode('too-many-requests'),
          'Terlalu banyak percobaan. Coba lagi nanti.');
    });

    test('kode tak dikenal memakai pesan umum', () {
      expect(AuthService.messageFromCode('apa-saja'),
          'Terjadi kesalahan. Coba lagi.');
    });
  });

  group('AuthService.signOut', () {
    test(
      'menyembunyikan currentUser selama proses signOut berlangsung dan memanggil onSignOut sebelum & sesudah _auth.signOut',
      () async {
        final fakeUser = _FakeUser('u1');
        final fakeAuth = _FakeFirebaseAuth(currentUser: fakeUser);
        final signOutGate = Completer<void>();
        fakeAuth.signOutGate = signOutGate;

        var clearCalls = 0;
        final observedUserDuringClear = <User?>[];
        late final AuthService authService;
        authService = AuthService(
          auth: fakeAuth,
          onSignOut: [
            () {
              clearCalls++;
              observedUserDuringClear.add(authService.currentUser);
            },
          ],
        );

        expect(authService.currentUser, same(fakeUser));

        final signOutFuture = authService.signOut();
        await Future<void>.delayed(Duration.zero);

        // Selama _auth.signOut masih berjalan, onSignOut pertama sudah
        // dipanggil dan AuthService.currentUser sudah bernilai null.
        expect(clearCalls, 1);
        expect(observedUserDuringClear, [null]);
        expect(fakeAuth.currentUser, same(fakeUser));
        expect(authService.currentUser, isNull);

        signOutGate.complete();
        await signOutFuture;

        expect(fakeAuth.signOutCalls, 1);
        expect(clearCalls, 2);
        expect(observedUserDuringClear, [null, null]);
        expect(authService.currentUser, isNull);
      },
    );

    test(
      'mengembalikan _isSigningOut ke false di blok finally bila _auth.signOut gagal',
      () async {
        final fakeUser = _FakeUser('u1');
        final fakeAuth = _FakeFirebaseAuth(currentUser: fakeUser)
          ..nextSignOutError = StateError('gagal logout');
        final authService = AuthService(auth: fakeAuth);

        await expectLater(authService.signOut, throwsStateError);
        expect(authService.currentUser, same(fakeUser));
      },
    );
  });
}
